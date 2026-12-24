import Foundation
import WidgetKit

/// Beslemeleri indirir, kaydeder, çevirir ve widget'a haber verir. Hem uygulama hem günlük görev kullanır.
struct Yenileyici {
    struct Sonuc: Sendable {
        var yeni = 0
        var hatalar: [String: String] = [:]   // kaynak kimliği → açıklama
        var internetYok = false
        var ceviriYok = false
    }
    let vt: Veritabani

    func indir() async -> Sonuc {
        var s = Sonuc()
        let kaynaklar = Kaynak.acikOlanlar.filter { $0.bicim != .seofomo }
        var baglantiHatasi = 0
        await withTaskGroup(of: (Kaynak, Result<[HamHaber], Error>).self) { g in
            for k in kaynaklar {
                g.addTask {
                    do { return (k, .success(try await BeslemeOkuyucu.getir(k))) } catch { return (k, .failure(error)) }
                }
            }
            for await (k, r) in g {
                do {
                    let sinir = Date().addingTimeInterval(-365 * 86_400)
                    s.yeni += try vt.ekle(try r.get().filter { $0.tarih > sinir }, kaynak: k.id)
                } catch {
                    // Sitenin kendi hatası (404, bozuk besleme) değilse bağlantı kurulamamıştır.
                    let baglanti = !(error is BeslemeHatasi || error is DecodingError)
                    if baglanti { baglantiHatasi += 1 }
                    s.hatalar[k.id] = baglanti ? "Bağlanılamadı" : error.localizedDescription
                }
            }
        }
        s.internetYok = !kaynaklar.isEmpty && baglantiHatasi == kaynaklar.count
        if s.hatalar.count < kaynaklar.count { UserDefaults.standard.set(Date(), forKey: "sonYenileme") }
        return s
    }

    /// Bültenlerin yeni sayılarını, ilk seferde bütün eski sayılarını indirir. Siteleri yormamak için yavaş gider.
    func bultenler(ilerleme: (@Sendable (String) async -> Void)? = nil) async -> [String: String] {
        var hatalar: [String: String] = [:]
        if Kaynak.acikOlanlar.contains(where: { $0.bicim == .seofomo }) {
            await ilerleme?("SEOFOMO")
            do { try await Seofomo.guncelle(vt) { _ in await ilerleme?("SEOFOMO") } } catch { hatalar[Seofomo.kaynakID] = error is URLError ? "Bağlanılamadı" : error.localizedDescription }
        }
        for k in Gecmis.eksikler() {
            await ilerleme?(k.ad)
            do { try await Gecmis.indir(k, vt) } catch { hatalar[k.id] = "Eski sayılar alınamadı: \(error is URLError ? "bağlanılamadı" : error.localizedDescription)" }
        }
        return hatalar
    }

    /// Yeniden eskiye çevirir. Dil paketi yoksa false döner, özgün başlıklar kalır.
    /// 45 günden eski arşiv yalnız Mac prizdeyken çevrilir; yarıda kalan sonraki seferde sürer.
    func cevir(arsivZorla: Bool = false, ilerleme: (@Sendable (_ kalan: Int) async -> Void)? = nil) async -> Bool {
        guard let liste = try? vt.cevrilecekler(arsivDahil: arsivZorla || Guc.prizde), !liste.isEmpty else { return true }
        // Uygulama ve günlük görev aynı anda aynı kayıtları çevirmesin.
        let kilit = open(Veritabani.klasor.appendingPathComponent("ceviri.kilit").path, O_CREAT | O_RDWR, 0o600)
        defer { close(kilit) }
        guard flock(kilit, LOCK_EX | LOCK_NB) == 0 else { return true }
        guard let c = await Cevirmen() else { return false }
        for (i, h) in liste.enumerated() {
            if Task.isCancelled { return true }
            let b = h.baslikTR == nil ? await c.baslik(h.baslik, googleBelgesi: h.kaynakID == "google-belge") : nil
            let o = h.ozetTR == nil && !h.ozet.isEmpty ? await c.ozet(h.ozet) : nil
            if b != nil || o != nil { try? vt.ceviriYaz(h, baslikTR: b, ozetTR: o) }
            if i % 20 == 19 { await ilerleme?(liste.count - i - 1) }
        }
        await ilerleme?(0)
        return true
    }

    /// Widget uygulamanın veritabanına dokunmaz; yalnız bu küçük özeti okur.
    func widgetiGuncelle() {
        let simdi = Date()
        let acik = Set(Kaynak.acikOlanlar.map(\.id))
        guard let son = try? vt.ara(baslangic: simdi.addingTimeInterval(-11 * 86_400)).filter({ acik.contains($0.kaynakID) && $0.kaynak.akista }) else { return }
        let gruplar = Gruplama.grupla(son)
        let hafta = Onem.sec(gruplar.filter { $0.ana.tarih >= Self.haftaBasi(simdi) }, enFazla: 6)
        let basi = Calendar.current.startOfDay(for: simdi)
        let gunOzeti = (try? vt.gunOzetleri().first { !$0.genel.isEmpty }) ?? nil
        func satir(_ g: HaberGrubu, _ alt: String) -> WidgetOzeti.Satir { .init(id: g.id, baslik: g.ana.gorunenBaslik, alt: alt, tarih: g.ana.tarih, ozet: g.ana.gorunenOzet) }
        let ozet = WidgetOzeti(
            uretim: simdi,
            gunluk: gruplar.prefix(40).map { satir($0, $0.ana.kaynak.ad) },
            hafta: hafta.map { satir($0.grup, $0.neden) },
            manset: Onem.sec(gruplar.filter { $0.ana.tarih >= basi }, enFazla: 1).first?.id,
            ozetGunu: gunOzeti?.gun, ozetMetni: gunOzeti?.genel)
        try? ozet.yaz()
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Son 7 gün: bugün ve önceki 6 gün.
    static func haftaBasi(_ d: Date) -> Date {
        Calendar.current.date(byAdding: .day, value: -6, to: Calendar.current.startOfDay(for: d))!
    }
}
