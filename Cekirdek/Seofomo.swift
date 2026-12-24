import Foundation

/// Aleyda Solis'in haftalık bülteninin bir sayısı. Maddeleri `haber` tablosunda, kaynak = "seofomo" olarak durur.
struct BultenSayisi: Identifiable, Hashable, Sendable {
    let id: String      // adresin son parçası
    let baslik: String
    let tarih: Date
    let link: String
    let maddeSayisi: Int
}

enum Seofomo {
    static let kaynakID = "seofomo"
    private static let arsiv = URL(string: "https://hub.seofomo.co/newsletters/")!
    private static let tamAnahtari = "seofomoArsiviTamam"

    enum Bolum: String, CaseIterable { case haber = "Arama motorlarından haberler", yz = "Yapay zekâ araması", rehber = "Rehberler ve kaynaklar", arac = "Ücretsiz araçlar" }

    /// Yeni sayıları, ilk seferde bütün arşivi indirir. Yarıda kalırsa sonraki çalışmada kaldığı yerden sürer.
    static func guncelle(_ vt: Veritabani, ilerleme: (@Sendable (Int) async -> Void)? = nil) async throws {
        let tam = UserDefaults.standard.bool(forKey: tamAnahtari)
        var adres: URL? = arsiv, sayfa = 1, eksik = false
        while let u = adres, sayfa < 80 {
            let html = try await getir(u)
            for s in liste(html) where try !vt.bultenVar(s.id) {
                try Task.checkCancellation()
                try await Task.sleep(for: .seconds(1))   // siteyi yormamak için yavaş
                do { try vt.bultenEkle(s, maddeler: coz(try await getir(URL(string: s.link)!), s)) } catch { eksik = true }
                await ilerleme?(try vt.sayi())
            }
            sayfa += 1
            adres = tam ? nil : sonraki(html, sayfa)
            try await Task.sleep(for: .seconds(1))
        }
        if !tam, !eksik, sayfa > 2 { UserDefaults.standard.set(true, forKey: tamAnahtari) }
    }

    private static func getir(_ u: URL) async throws -> String {
        var i = URLRequest(url: u, timeoutInterval: 30)
        i.setValue("SEOHaberleri/1.0 (macOS RSS reader)", forHTTPHeaderField: "User-Agent")
        let (v, y) = try await URLSession.shared.data(for: i)
        guard (y as? HTTPURLResponse)?.statusCode == 200 else { throw BeslemeHatasi.durum((y as? HTTPURLResponse)?.statusCode ?? 0) }
        return String(decoding: v, as: UTF8.self)
    }

    static func liste(_ html: String) -> [BultenSayisi] {
        html.matches(of: #/(?s)<time datetime="(\d{4}-\d{2}-\d{2})">.*?<a href="(https://seofomo\.co/posts/([^"?]+))[^"]*"[^>]*>(.*?)</a>/#).compactMap { m in
            guard let t = Tarih.oku(m.output.1 + "T00:00:00Z") else { return nil }
            return BultenSayisi(id: String(m.output.3), baslik: Metin.duz(String(m.output.4)), tarih: t, link: String(m.output.2), maddeSayisi: 0)
        }
    }
    static func sonraki(_ html: String, _ n: Int) -> URL? {
        html.matches(of: #/href="(https://hub\.seofomo\.co/newsletters/\?convertkit-broadcasts-page=(\d+)[^"]*)"/#)
            .first { Int($0.output.2) == n }.flatMap { URL(string: Metin.varliklariCoz(String($0.output.1))) }
    }

    // MARK: Sayıyı maddelere ayırma

    private struct Blok { let tur: String; let metin: String; let linkler: [(yazi: String, adres: String)]; let linkleBaslar: Bool }

    static func coz(_ html: String, _ s: BultenSayisi) -> [(ham: HamHaber, bolum: Bolum)] {
        var sonuc: [(ham: HamHaber, bolum: Bolum)] = [], gorulen: Set<String> = []
        var bolum: Bolum? = .haber, bekleyen = false   // h3 yorumundan sonraki ilk paragraf haberdir
        for b in bloklar(html) {
            let bas = String(b.metin.prefix(70)).lowercased()
            let baslikMi = b.tur == "h2" || (b.tur != "li" && !b.linkleBaslar && b.metin.first.map { !$0.isLetter && !$0.isNumber && !"\"“‘'(".contains($0) } == true)
            if baslikMi {
                if Metin.varMi(bas, "sponsor|job|event|refer|feedback|want more|follow|non-seo|supporter|announcement|giveaway|learn seo|featured|digital marketing news|subscribe|best of") { bolum = nil }
                else if Metin.varMi(bas, "tool") { bolum = .arac }
                else if Metin.varMi(bas, "ai search insight|ai search (guide|resource)|ai insight") { bolum = .yz }
                else if Metin.varMi(bas, "resource|guide|awesomeness") { bolum = .rehber }
                else if Metin.varMi(bas, "update|search stor|news|search engine") { bolum = .haber }
                else if b.tur == "h2" { bolum = nil }
                bekleyen = false
                continue
            }
            guard let bolum else { continue }
            if b.tur == "h3" || b.tur == "h4" { bekleyen = true; if !b.linkleBaslar { continue } }
            let ilgili = b.tur == "li" && bas.hasPrefix("related")
            let ilk = b.linkler.first { $0.yazi.count > 3 && disari($0.adres) }
            if let ilk, b.linkleBaslar && ilk.yazi.count > 11 || bekleyen || ilgili {
                bekleyen = false
                // "Google [released] and [completed]…": başlık cümlenin tamamıdır.
                let baslik = b.linkleBaslar || ilgili ? yazarsiz(ilk.yazi) : Metin.kisalt(b.metin.replacingOccurrences(of: "\n", with: " "), 160)
                let link = Adres.temizle(ilk.adres)
                guard !Metin.varMi(baslik, "^(subscribe|stay updated|read more|see the|check|visit|register|explore|keep up|get |view all|sponsor)"), gorulen.insert(link).inserted else { continue }
                let kalan = b.linkleBaslar ? String(b.metin.dropFirst(ilk.yazi.count)) : ""
                sonuc.append((HamHaber(anahtar: "\(s.id)#\(sonuc.count)", baslik: baslik, ozet: "", link: link, tarih: s.tarih), bolum))
                ekle(&sonuc, kalan)
            } else if b.tur == "p", !sonuc.isEmpty, sonuc.last!.bolum == bolum, !bekleyen {
                ekle(&sonuc, b.metin)
            }
        }
        for i in sonuc.indices { sonuc[i].ham.ozet = Metin.kisalt(Metin.duz(sonuc[i].ham.ozet)) }
        return sonuc
    }

    /// "… by Barry Schwartz" → yazar adı başlığın çevirisini bozuyor.
    static func yazarsiz(_ s: String) -> String {
        let k = s.replacingOccurrences(of: ",? by \\p{Lu}[\\p{L}.'’-]+(?: (?:\\p{Lu}[\\p{L}.'’-]*|de|van|von|der)){1,3}$", with: "", options: .regularExpression)
        return k.count > 12 ? k : s
    }

    /// Yazar satırını ("Barry Schwartz / Search Engine Land") atıp yorumu ekler.
    private static func ekle(_ s: inout [(ham: HamHaber, bolum: Bolum)], _ metin: String) {
        let satirlar = metin.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        let yorum = satirlar.filter { $0.count > 40 && ($0.count > 90 || Metin.varMi($0, "[.!?…]")) }.joined(separator: " ")
        guard !yorum.isEmpty, s[s.count - 1].ham.ozet.count < 200 else { return }
        s[s.count - 1].ham.ozet += (s[s.count - 1].ham.ozet.isEmpty ? "" : " ") + yorum
    }

    private static func disari(_ a: String) -> Bool { a.hasPrefix("http") && !a.contains("//seofomo.co") && !a.contains("hub.seofomo.co") }

    private static func bloklar(_ html: String) -> [Blok] {
        let s = html.replacingOccurrences(of: "(?is)<(script|style|noscript|svg)\\b.*?</\\1>", with: "", options: .regularExpression)
        let ac = s.matches(of: #/(?i)<(h1|h2|h3|h4|p|li)\b[^>]*>/#)
        // İlk h1 site adı, ikincisi sayının başlığı; içerik ondan sonra gelir.
        guard let ilk = ac.enumerated().filter({ $0.element.output.1.lowercased() == "h1" }).dropFirst().first?.offset else { return [] }
        return ac.indices.dropFirst(ilk + 1).compactMap { i in
            let son = i + 1 < ac.count ? ac[i + 1].range.lowerBound : s.endIndex
            let ic = String(s[ac[i].range.upperBound..<son])
            let linkler = ic.matches(of: #/(?is)<a\b[^>]*href="([^"]+)"[^>]*>(.*?)</a>/#).map { (yazi: temiz(String($0.output.2)), adres: Metin.varliklariCoz(String($0.output.1))) }
            let metin = ic.replacingOccurrences(of: "(?i)<br\\s*/?>", with: "\n", options: .regularExpression).split(separator: "\n").map { temiz(String($0)) }.filter { !$0.isEmpty }.joined(separator: "\n")
            guard !metin.isEmpty else { return nil }
            let l = linkler.first { !$0.yazi.isEmpty }
            return Blok(tur: ac[i].output.1.lowercased(), metin: metin, linkler: linkler, linkleBaslar: l.map { metin.hasPrefix($0.yazi) } ?? false)
        }
    }
    private static func temiz(_ s: String) -> String {
        Metin.duz(s).replacingOccurrences(of: "[\\u200B\\uFEFF]", with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    }
}
