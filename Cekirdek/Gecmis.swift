import Foundation
import IOKit.ps

/// Bültenlerin eski sayılarını bir kez indirir. Yalnız başlık, kısa açıklama, tarih ve link alınır.
/// Yarıda kalırsa sonraki yenilemede kaldığı yerden sürer.
enum Gecmis {
    private static func anahtar(_ k: Kaynak) -> String { "arsivTamam.\(k.id)" }

    static func eksikler() -> [Kaynak] {
        Kaynak.acikOlanlar.filter { $0.arsiv != nil && !UserDefaults.standard.bool(forKey: anahtar($0)) }
    }

    static func indir(_ k: Kaynak, _ vt: Veritabani) async throws {
        switch k.arsiv {
        case .substack: try await substack(k, vt)
        case .beehiiv: try await beehiiv(k, vt)
        case nil: return
        }
        UserDefaults.standard.set(true, forKey: anahtar(k))
    }

    static func getir(_ u: URL) async throws -> Data {
        var i = URLRequest(url: u, timeoutInterval: 30)
        i.setValue("SEOHaberleri/1.0 (macOS RSS reader)", forHTTPHeaderField: "User-Agent")
        let (v, y) = try await URLSession.shared.data(for: i)
        guard (y as? HTTPURLResponse)?.statusCode == 200 else { throw BeslemeHatasi.durum((y as? HTTPURLResponse)?.statusCode ?? 0) }
        return v
    }

    private struct SubstackSayfasi: Decodable {
        struct Yazi: Decodable { let title: String; let subtitle: String?; let post_date: String; let canonical_url: String }
        let posts: [Yazi]; let nextCursor: String?
    }

    private static func substack(_ k: Kaynak, _ vt: Veritabani) async throws {
        guard let kok = k.adres.host() else { return }
        var imlec: String?, sayfa = 0
        repeat {
            var c = URLComponents(string: "https://\(kok)/api/v1/archive")!
            c.queryItems = [.init(name: "sort", value: "new"), .init(name: "limit", value: "12")] + (imlec.map { [.init(name: "cursor", value: $0)] } ?? [])
            let s = try JSONDecoder().decode(SubstackSayfasi.self, from: try await getir(c.url!))
            let h = s.posts.compactMap { p -> HamHaber? in
                guard let t = Tarih.oku(p.post_date), t.timeIntervalSince1970 > 0 else { return nil }
                return ham(p.title, p.subtitle ?? "", p.canonical_url, t, k)
            }
            _ = try vt.ekle(h, kaynak: k.id)
            sayfa += 1
            guard s.nextCursor != imlec, !s.posts.isEmpty else { break }
            imlec = s.nextCursor
            try await Task.sleep(for: .seconds(1))
        } while imlec != nil && sayfa < 120
    }

    private static func beehiiv(_ k: Kaynak, _ vt: Veritabani) async throws {
        guard let kok = k.adres.host() else { return }
        let harita = String(decoding: try await getir(URL(string: "https://\(kok)/sitemap.xml")!), as: UTF8.self)
        for m in harita.matches(of: #/<loc>(https://[^<]+/p/[^<]+)</loc>\s*<lastmod>(\d{4}-\d{2}-\d{2})/#) {
            let link = Adres.temizle(Metin.varliklariCoz(String(m.output.1)))
            guard let u = URL(string: link), try !vt.var_(kaynak: k.id, anahtar: link) else { continue }
            try Task.checkCancellation()
            try await Task.sleep(for: .seconds(1))
            guard let veri = try? await getir(u) else { continue }
            let html = String(decoding: veri.prefix(400_000), as: UTF8.self)
            func meta(_ ad: String) -> String? {
                html.range(of: "<meta property=\"\(ad)\" content=\"[^\"]*\"", options: .regularExpression)
                    .map { Metin.duz(html[$0].components(separatedBy: "content=\"")[1].dropLast().description) }
            }
            guard let baslik = meta("og:title"), let t = (meta("article:published_time") ?? "\(m.output.2)T00:00:00Z").nilseBos.flatMap(Tarih.oku) else { continue }
            _ = try vt.ekle([ham(baslik, meta("og:description") ?? "", link, t, k)], kaynak: k.id)
        }
    }

    private static func ham(_ b: String, _ o: String, _ l: String, _ t: Date, _ k: Kaynak) -> HamHaber {
        let baslik = Metin.duz(b), link = Adres.temizle(l), ozet = Metin.kisalt(Metin.duz(o))
        return HamHaber(anahtar: link, baslik: baslik, baslikTR: k.turkce ? baslik : nil, ozet: ozet, ozetTR: k.turkce ? ozet : nil, link: link, tarih: t)
    }
}

private extension String { var nilseBos: String? { isEmpty ? nil : self } }

enum Guc {
    /// Uzun arşiv çevirisi pili bitirmesin diye yalnız prizdeyken yapılır.
    static var prizde: Bool {
        guard let b = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else { return true }
        return (IOPSGetProvidingPowerSourceType(b)?.takeUnretainedValue() as String?) != kIOPSBatteryPowerValue
    }
}
