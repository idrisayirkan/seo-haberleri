import Foundation

enum BeslemeHatasi: LocalizedError {
    case durum(Int), bozuk, buyuk
    var errorDescription: String? {
        switch self {
        case .durum(let k): "Site yanıt vermedi (\(k))"
        case .bozuk: "Besleme okunamadı"
        case .buyuk: "Besleme beklenenden büyük"
        }
    }
}

enum BeslemeOkuyucu {
    private static let oturum: URLSession = {
        let a = URLSessionConfiguration.ephemeral
        a.timeoutIntervalForRequest = 20
        a.timeoutIntervalForResource = 40
        a.waitsForConnectivity = false
        a.httpAdditionalHeaders = ["User-Agent": "SEOHaberleri/1.0 (macOS RSS reader)"]
        return URLSession(configuration: a)
    }()

    static func getir(_ k: Kaynak) async throws -> [HamHaber] {
        let (veri, yanit) = try await oturum.data(from: k.adres)
        let kod = (yanit as? HTTPURLResponse)?.statusCode ?? 0
        guard kod == 200 else { throw BeslemeHatasi.durum(kod) }
        guard veri.count < 8_000_000 else { throw BeslemeHatasi.buyuk }
        return try coz(veri, k)
    }

    static func coz(_ veri: Data, _ k: Kaynak) throws -> [HamHaber] {
        let h = try hepsiniCoz(veri, k)
        return h.filter { !k.suzgec || Konu.aramaIleIlgili($0.baslik + " " + $0.ozet, sosyal: k.sosyal) }.map { h in
            var h = h
            if k.turkce { h.baslikTR = h.baslik; h.ozetTR = h.ozet }
            return h
        }
    }

    private static func hepsiniCoz(_ veri: Data, _ k: Kaynak) throws -> [HamHaber] {
        switch k.bicim {
        case .bluesky: try Bluesky.coz(veri)
        case .seofomo: []   // kendi okuyucusu var: Seofomo.guncelle
        case .besleme: try RSSCozucu().coz(veri, belge: k.id == "google-belge")
        case .googleDurum: try GoogleDurum.coz(veri)
        }
    }
}

/// RSS 2.0 ve Atom beslemelerini okur.
private final class RSSCozucu: NSObject, XMLParserDelegate {
    private var haberler: [HamHaber] = []
    private var alan: [String: String]?
    private var metin = ""
    private var yigin: [String] = []

    func coz(_ veri: Data, belge: Bool) throws -> [HamHaber] {
        let p = XMLParser(data: veri)
        p.shouldResolveExternalEntities = false
        p.delegate = self
        let tamam = p.parse()
        // Yarıda bozulan beslemede okunabilen haberler yine kullanılır.
        guard tamam || !haberler.isEmpty else { throw BeslemeHatasi.bozuk }
        guard belge else { return haberler }
        return haberler.map { h in
            var h = h
            // Belge güncellemelerinde "What: … Why: …" biçimi var; yalnız ne değiştiğini al.
            var o = h.ozet
            if let r = o.range(of: " Why:") { o = String(o[..<r.lowerBound]) }
            h.ozet = Metin.kisalt(o.replacingOccurrences(of: "^What: ?", with: "", options: .regularExpression))
            return h
        }
    }

    func parser(_ p: XMLParser, didStartElement ad: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String]) {
        yigin.append(ad); metin = ""
        if ad == "item" || ad == "entry" { alan = [:] }
        if ad == "link", let h = a["href"], alan != nil, (a["rel"] ?? "alternate") == "alternate" { alan?["link"] = h }
    }
    func parser(_ p: XMLParser, foundCharacters s: String) { metin += s }
    func parser(_ p: XMLParser, foundCDATA d: Data) { metin += String(decoding: d, as: UTF8.self) }

    func parser(_ p: XMLParser, didEndElement ad: String, namespaceURI: String?, qualifiedName: String?) {
        yigin.removeLast()
        guard alan != nil else { return }
        if ad == "item" || ad == "entry" { bitir(); alan = nil; return }
        guard yigin.last == "item" || yigin.last == "entry" else { return }
        let m = metin.trimmingCharacters(in: .whitespacesAndNewlines)
        if !m.isEmpty, alan?[ad] == nil { alan?[ad] = m }
    }

    private func bitir() {
        guard let a = alan, let hamBaslik = a["title"], let link = a["link"] ?? a["guid"], link.hasPrefix("http") else { return }
        guard let tarih = (a["pubDate"] ?? a["published"] ?? a["updated"] ?? a["dc:date"]).flatMap(Tarih.oku) else { return }
        var baslik = Metin.duz(hamBaslik)
        // SEJ başlığın sonuna sosyal medya adlarını ekliyor.
        baslik = baslik.replacingOccurrences(of: " via @.*$", with: "", options: .regularExpression)
        guard !baslik.isEmpty else { return }
        let temiz = Adres.temizle(link)
        // Google belge güncellemelerinin linkleri ortak olduğu için kimlik guid'den gelir.
        let anahtar = temiz.contains("#") ? (a["guid"] ?? a["id"] ?? temiz + baslik) : temiz
        haberler.append(HamHaber(anahtar: anahtar, baslik: baslik,
                                 ozet: Metin.kisalt(Metin.duz(a["description"] ?? a["summary"] ?? ""), 600), link: temiz, tarih: tarih))
        if yigin.isEmpty == false { haberler[haberler.count - 1].ozet = ozetKirp(haberler[haberler.count - 1].ozet) }
    }
    private func ozetKirp(_ o: String) -> String { o.contains(" Why:") || o.hasPrefix("What:") ? o : Metin.kisalt(o) }
}

/// Konusu geniş kaynaklarda aramayla ilgisi olmayan yazıları eler.
enum Konu {
    private static let genel = "\\bseo\\b|google (search|arama|discover|core)|arama (sonu|motor)|search (engine|console|results|update|traffic)|core update|spam update|ai mode|ai overviews?|yapay zek[aâ] arama|ai search|\\bserps?\\b|googlebot|crawler|publisher traffic|organic (search|traffic)"
    private static let kisi = genel + "|\\bgoogle\\b|\\baios?\\b|\\bllms?\\b|llms\\.txt|chatgpt|gemini|\\bbing\\b|crawl|\\bindex(ing|ed)?\\b|\\brank(ing|ings|ed)?\\b|schema|canonical|robots\\.txt|backlink|disavow"
    static func aramaIleIlgili(_ s: String, sosyal: Bool) -> Bool { Metin.varMi(s, sosyal ? kisi : genel) }
}

/// Bluesky'nin herkese açık arayüzü: yalnız kişinin kendi yazdıkları, paylaştıkları ve yanıtları değil.
enum Bluesky {
    private struct Akis: Decodable { let feed: [Oge] }
    private struct Oge: Decodable { let post: Gonderi; let reason: Neden? }
    private struct Neden: Decodable {}
    private struct Gonderi: Decodable { let uri: String; let author: Yazar; let record: Kayit; let embed: Ek? }
    private struct Yazar: Decodable { let handle: String }
    private struct Kayit: Decodable { let text: String; let createdAt: String }
    private struct Ek: Decodable { struct Dis: Decodable { let title: String? }; let external: Dis? }

    static func coz(_ veri: Data) throws -> [HamHaber] {
        try JSONDecoder().decode(Akis.self, from: veri).feed.compactMap { o in
            guard o.reason == nil, let kimlik = o.post.uri.split(separator: "/").last,
                  let tarih = Tarih.oku(String(o.post.record.createdAt.prefix(19)) + "Z") else { return nil }
            var m = o.post.record.text.replacingOccurrences(of: "\\S+\\.\\S+/\\S*(\\.\\.\\.|…)|https?://\\S+", with: "", options: .regularExpression)
            m = m.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
            let ek = o.post.embed?.external?.title ?? ""
            if m.count < 15 { m = ek }
            guard !m.isEmpty else { return nil }
            return HamHaber(anahtar: String(kimlik), baslik: Metin.kisalt(m), ozet: m == ek ? "" : ek,
                            link: "https://bsky.app/profile/\(o.post.author.handle)/post/\(kimlik)", tarih: tarih)
        }
    }
}

enum Adres {
    /// İzleme parametrelerini atar; aynı haber iki farklı adresle iki kez kaydedilmez.
    static func temizle(_ s: String) -> String {
        guard var c = URLComponents(string: s) else { return s }
        c.queryItems = c.queryItems?.filter { !$0.name.hasPrefix("utm_") && !["fbclid", "gclid", "ref"].contains($0.name) }
        if c.queryItems?.isEmpty == true { c.queryItems = nil }
        if c.scheme == "http" { c.scheme = "https" }
        return c.string ?? s
    }
}

enum Tarih {
    static func oku(_ s: String) -> Date? {
        let iso = ISO8601DateFormatter()
        if let d = iso.date(from: s) { return d }
        iso.formatOptions.insert(.withFractionalSeconds)
        if let d = iso.date(from: s) { return d }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        for b in ["EEE, dd MMM yyyy HH:mm:ss Z", "EEE, dd MMM yyyy HH:mm:ss zzz", "dd MMM yyyy HH:mm:ss Z", "MMMM d, yyyy"] {
            f.dateFormat = b
            f.timeZone = TimeZone(identifier: "UTC")
            if let d = f.date(from: s) { return d }
        }
        return nil
    }
}

/// Google Search Status: her güncellemenin duyurusu, yayını ve bitişi ayrı haberdir.
/// Atom beslemesi yalnız son kaydı verdiği için aynı sayfanın resmî JSON listesi okunur.
enum GoogleDurum {
    private struct Olay: Decodable {
        struct Adim: Decodable { let when: String; let text: String; let status: String }
        let id: String, external_desc: String, uri: String, updates: [Adim]
    }

    static func coz(_ veri: Data) throws -> [HamHaber] {
        try JSONDecoder().decode([Olay].self, from: veri).flatMap { o in
            o.updates.compactMap { a -> HamHaber? in
                guard var tarih = Tarih.oku(a.when) else { return nil }
                let metin = Metin.duz(a.text.replacingOccurrences(of: "\\s*<https?://[^>]+>", with: "", options: .regularExpression))
                // "Released … on December 2, 2026": kayıt sonradan girildiyse asıl gün metinde yazar.
                if metin.hasPrefix("Released"), let r = metin.range(of: "(?<= on )[A-Z][a-z]+ \\d{1,2}, \\d{4}", options: .regularExpression),
                   let d = Tarih.oku(String(metin[r])), d < tarih { tarih = d }
                return HamHaber(anahtar: "\(o.id)/\(a.when)", baslik: o.external_desc,
                                baslikTR: turkce(o.external_desc, metin, a.status), ozet: Metin.kisalt(metin),
                                link: "https://status.search.google.com/\(o.uri)", tarih: tarih)
            }
        }
    }

    static let aylar = ["january": "Ocak", "february": "Şubat", "march": "Mart", "april": "Nisan", "may": "Mayıs", "june": "Haziran",
        "july": "Temmuz", "august": "Ağustos", "september": "Eylül", "october": "Ekim", "november": "Kasım", "december": "Aralık"]

    /// "December 2026 core update" → "Google Aralık 2026 core update tamamlandı". Kalıba uymayan başlık çeviriye kalır.
    static func turkce(_ baslik: String, _ metin: String, _ durum: String) -> String? {
        let p = baslik.split(separator: " ").map(String.init)
        guard p.count >= 4, let ay = aylar[p[0].lowercased()], Int(p[1]) != nil, p.last?.lowercased() == "update" else { return nil }
        let asama = metin.contains("rollout was complete") || durum == "AVAILABLE" ? "tamamlandı"
            : metin.hasPrefix("Preannounced") ? "önceden duyuruldu"
            : metin.hasPrefix("Released") ? "yayınlanmaya başladı" : "hakkında yeni bilgi"
        return "Google \(ay) \(p[1]) \(p[2...].joined(separator: " ")) \(asama)"
    }
}
