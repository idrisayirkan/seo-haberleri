import SwiftUI

enum Bolum: String, CaseIterable, Identifiable {
    case ozet, gunluk, hafta, bulten, kisiler, arsiv
    var id: Self { self }
    var ad: String { switch self { case .ozet: "Günün özeti"; case .gunluk: "Günlük akış"; case .hafta: "Haftanın önemlileri"; case .bulten: "Bültenler"; case .kisiler: "SEO'cular"; case .arsiv: "Arşiv" } }
    var simge: String { switch self { case .ozet: "text.alignleft"; case .gunluk: "newspaper"; case .hafta: "star"; case .bulten: "envelope.open"; case .kisiler: "person.2"; case .arsiv: "archivebox" } }
}

enum TarihAraligi: String, CaseIterable, Identifiable {
    case tumu = "Bütün tarihler", gun7 = "Son 7 gün", gun30 = "Son 30 gün", gun90 = "Son 90 gün", ozel = "Tarih seç"
    var id: Self { self }
}

@MainActor @Observable
final class AkisModeli {
    var bolum: Bolum = .gunluk { didSet { if bolum != oldValue { seciliID = nil; arsiviKur(); bulteniKur() } } }
    var seciliID: Int64? { didSet { if let s = seciliID, s != oldValue { okundu(s) } } }

    private(set) var gunluk: [(gun: Date, gruplar: [HaberGrubu])] = []
    private(set) var onemliler: [OnemliHaber] = []
    private(set) var kisiler: [(gun: Date, haberler: [Haber])] = []
    private(set) var arsiv: [Haber] = []
    private(set) var toplam = 0
    private var gruplar: [HaberGrubu] = []

    /// 0 = son 7 gün, 1 = ondan önceki 7 gün…
    var haftaGeri = 0 { didSet { seciliID = nil; haftayiKur() } }

    var arama = "" { didSet { arsiviKur() } }
    var arsivKaynak: String? { didSet { arsiviKur() } }
    var aralik: TarihAraligi = .tumu { didSet { arsiviKur() } }
    var ilkGun = Calendar.current.date(byAdding: .month, value: -1, to: Date())! { didSet { arsiviKur() } }
    var sonGun = Date() { didSet { arsiviKur() } }

    private(set) var yenileniyor = false
    private(set) var cevrilenKalan = 0
    private(set) var sonYenileme = UserDefaults.standard.object(forKey: "sonYenileme") as? Date
    private(set) var hatalar: [String: String] = [:]
    private(set) var internetYok = false
    private(set) var ceviriYok = false
    private(set) var acilisHatasi: String?

    private var vt: Veritabani?

    init() {
        do { vt = try Veritabani() } catch { acilisHatasi = "Kayıtlar açılamadı: \(error.localizedDescription)" }
        yukle()
    }

    // MARK: Günün özeti

    private(set) var gunOzetleri: [Date: GunOzeti] = [:]
    var ozetGunu: Date?
    private(set) var ozetleniyor: Date?

    /// Listede gösterilecek günler: haber olan son günler ve özeti kayıtlı bütün eski günler.
    var ozetGunleri: [Date] { Set(gunluk.map(\.gun)).union(gunOzetleri.keys).sorted(by: >) }
    var seciliOzetGunu: Date? { ozetGunu ?? ozetGunleri.first { gunOzetleri[$0] != nil } ?? ozetGunleri.first }

    func ozetCikar(_ gun: Date) {
        guard ozetleniyor == nil, let vt else { return }
        ozetleniyor = gun
        Task { await Ozetleyici(vt: vt).cikar(gun); ozetleniyor = nil; yukle() }
    }
    func haber(_ id: Int64) -> Haber? { try? vt?.haber(id) }

    // MARK: Yenileme

    /// indir: false yalnız yarım kalmış çeviriyi tamamlar.
    func yenile(indir: Bool = true) {
        guard !yenileniyor, let vt else { return }
        yenileniyor = true
        Task {
            let y = Yenileyici(vt: vt)
            if indir {
                let s = await y.indir()
                hatalar = s.hatalar; internetYok = s.internetYok
            }
            sonYenileme = UserDefaults.standard.object(forKey: "sonYenileme") as? Date
            yukle()
            let tamam = await y.cevir { @MainActor kalan in
                self.cevrilenKalan = kalan; self.yukle()
            }
            ceviriYok = !tamam
            cevrilenKalan = 0
            yukle()
            y.widgetiGuncelle()
            yenileniyor = false
            if ozetleniyor == nil {
                ozetleniyor = Calendar.current.startOfDay(for: Date())
                await Ozetleyici(vt: vt).gerekenleriCikar()
                ozetleniyor = nil
                yukle()
            }
            if indir, indirilen == nil {
                let b = await y.bultenler { @MainActor ad in
                    if ad != self.indirilen { self.yukle() }
                    self.indirilen = ad
                }
                hatalar.merge(b) { $1 }
                indirilen = nil
                yukle()
                _ = await y.cevir { @MainActor kalan in self.cevrilenKalan = kalan; if kalan % 100 == 0 { self.yukle() } }
                cevrilenKalan = 0
                yukle()
            }
        }
    }

    /// Uygulama öne gelince: son yenilemenin üstünden yarım saat geçtiyse kendiliğinden getirir.
    func acildi() {
        yukle()
        if sonYenileme.map({ Date().timeIntervalSince($0) > 1800 }) ?? true { yenile() }
        else if let k = try? vt?.cevrilecekler(arsivDahil: Guc.prizde), !k.isEmpty { yenile(indir: false) }
    }

    func kaynaklarDegisti() {
        yukle()
        if let vt { Yenileyici(vt: vt).widgetiGuncelle() }
    }

    // MARK: Listeler

    func yukle() {
        guard let vt else { return }
        let acik = Set(Kaynak.acikOlanlar.map(\.id))
        let hepsi = ((try? vt.ara(baslangic: Date().addingTimeInterval(-120 * 86_400))) ?? []).filter { acik.contains($0.kaynakID) }
        gruplar = Gruplama.grupla(hepsi.filter (\.kaynak.akista))
        toplam = (try? vt.sayi()) ?? 0
        gunOzetleri = Dictionary(((try? vt.gunOzetleri()) ?? []).map { ($0.gun, $0) }) { a, _ in a }
        let takvim = Calendar.current
        let sinir = takvim.date(byAdding: .day, value: -13, to: takvim.startOfDay(for: Date()))!
        gunluk = Dictionary(grouping: gruplar.filter { $0.ana.tarih >= sinir }) { takvim.startOfDay(for: $0.ana.tarih) }
            .map { ($0.key, $0.value) }.sorted { $0.0 > $1.0 }
        let kisiSiniri = takvim.date(byAdding: .day, value: -29, to: takvim.startOfDay(for: Date()))!
        kisiler = Dictionary(grouping: hepsi.filter { $0.kaynak.sosyal && $0.tarih >= kisiSiniri }) { takvim.startOfDay(for: $0.tarih) }
            .map { ($0.key, $0.value) }.sorted { $0.0 > $1.0 }
        mansetler = Dictionary(uniqueKeysWithValues: gunluk.compactMap { g in Onem.sec(g.gruplar, enFazla: 1).first.map { (g.gun, $0.id) } })
        haftayiKur()
        arsiviKur()
        bulteniKur()
    }

    var haftaAraligi: (bas: Date, son: Date) {
        let t = Calendar.current
        let bas = t.date(byAdding: .day, value: -7 * haftaGeri, to: Yenileyici.haftaBasi(Date()))!
        return (bas, t.date(byAdding: .day, value: 7, to: bas)!)
    }
    private func haftayiKur() {
        let h = haftaAraligi
        onemliler = Onem.sec(gruplar.filter { $0.ana.tarih >= h.bas && $0.ana.tarih < h.son })
    }

    // MARK: Bültenler

    static let bultenKaynaklari = Kaynak.hepsi.filter { $0.arsiv != nil || $0.bicim == .seofomo }.sorted { $0.bicim == .seofomo && $1.bicim != .seofomo }
    var bultenKaynagi = Seofomo.kaynakID { didSet { seciliID = nil; seciliSayi = nil; bulteniKur() } }
    var seciliSayi: String?
    private(set) var sayilar: [BultenSayisi] = []
    private(set) var bultenYazilari: [Haber] = []
    private(set) var indirilen: String?

    private func bulteniKur() {
        guard bolum == .bulten, let vt else { return }
        if bultenKaynagi == Seofomo.kaynakID {
            sayilar = (try? vt.bultenler()) ?? []
            if seciliSayi == nil { seciliSayi = sayilar.first?.id }
        } else { bultenYazilari = (try? vt.ara(kaynak: bultenKaynagi)) ?? [] }
    }
    func sayiMaddeleri(_ id: String) -> [Haber] { (try? vt?.bultenMaddeleri(id)) ?? [] }

    private func arsiviKur() {
        guard bolum == .arsiv else { return }
        let t = Calendar.current, bugun = t.startOfDay(for: Date())
        var bas: Date?, son: Date?
        switch aralik {
        case .tumu: break
        case .gun7: bas = t.date(byAdding: .day, value: -6, to: bugun)
        case .gun30: bas = t.date(byAdding: .day, value: -29, to: bugun)
        case .gun90: bas = t.date(byAdding: .day, value: -89, to: bugun)
        case .ozel:
            bas = t.startOfDay(for: min(ilkGun, sonGun))
            son = t.date(byAdding: .day, value: 1, to: t.startOfDay(for: max(ilkGun, sonGun)))
        }
        arsiv = (try? vt?.ara(kelime: arama, kaynak: arsivKaynak, baslangic: bas, bitis: son)) ?? []
    }

    /// Günün en önemli haberi akışta büyük gösterilir; öne çıkan yoksa hiçbiri büyümez.
    private(set) var mansetler: [Date: Int64] = [:]
    func manset(_ gun: Date) -> Int64? { mansetler[gun] }

    // MARK: Seçim

    var secili: Haber? { seciliID.flatMap { id in try? vt?.haber(id) } }
    var seciliGrup: HaberGrubu? { gruplar.first { g in g.hepsi.contains { $0.id == seciliID } } }

    private func okundu(_ id: Int64) {
        try? vt?.okunduYap(id)
        // Seçim değişirken listeyi hemen kurmak kaydırmayı bozar; bir sonraki turda.
        Task { yukle() }
    }

    func tarayicidaAc(_ h: Haber) {
        if let u = h.adres { NSWorkspace.shared.open(u) }
    }

    /// Widget'tan gelen seohaberleri://haber/12 ya da seohaberleri://hafta
    func ac(_ url: URL) {
        guard url.scheme == "seohaberleri" else { return }
        yukle()
        switch url.host() {
        case "hafta": bolum = .hafta; haftaGeri = 0
        case "ozet": bolum = .ozet; ozetGunu = nil
        case "bulten":   // seohaberleri://bulten ya da seohaberleri://bulten/dinersclub
            bolum = .bulten
            bultenKaynagi = Self.bultenKaynaklari.first { $0.id == url.lastPathComponent }?.id ?? Seofomo.kaynakID
        case "kisiler": bolum = .kisiler
        case "arsiv":   // seohaberleri://arsiv?ara=kelime — Kestirmeler'den de kullanılabilir
            arama = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "ara" }?.value ?? ""
            arsivKaynak = nil; aralik = .tumu; bolum = .arsiv
        case "haber":
            guard let id = Int64(url.lastPathComponent), let h = try? vt?.haber(id) else { return }
            let lider = gruplar.first { g in g.hepsi.contains { $0.id == id } }?.id ?? id
            if gunluk.contains(where: { $0.gruplar.contains { $0.id == lider } }) { bolum = .gunluk; seciliID = lider }
            else { arama = ""; arsivKaynak = nil; aralik = .tumu; bolum = .arsiv; seciliID = h.id }
        default: bolum = .gunluk
        }
    }
}
