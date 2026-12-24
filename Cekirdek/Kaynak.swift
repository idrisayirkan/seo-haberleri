import Foundation

/// Yeni kaynak eklemek için `hepsi` listesine bir satır eklemek yeterli.
struct Kaynak: Identifiable, Hashable, Sendable {
    enum Bicim: Sendable { case besleme, googleDurum, bluesky, seofomo }
    /// Eski sayıları toplu alınabilen bülten altyapıları.
    enum Arsiv: Sendable { case substack, beehiiv }
    enum Tur: String, CaseIterable, Sendable {
        case resmi = "Resmî kaynaklar", haber = "Haber siteleri", uzman = "Uzman blogları ve bültenler"
        case arac = "SEO araçlarının blogları", yerel = "Yerel SEO", bulten = "Bülten", sosyal = "SEO'cular (Bluesky)"
    }

    let id: String
    let ad: String
    let adres: URL
    var tur: Tur = .haber
    var bicim: Bicim = .besleme
    /// Haberi Google'ın ya da Bing'in kendisi mi yayımlıyor?
    var resmi: Bool { tur == .resmi }
    var sosyal: Bool { tur == .sosyal }
    /// Günlük akış, haftalık seçki ve özet yalnız haber kaynaklarından kurulur.
    var akista: Bool { tur != .sosyal && tur != .bulten }
    /// Haftalık sıralamada başlangıç puanı.
    var puan = 0
    /// Resmî kaynağın "neden önemli" yazısı.
    var neden: String? = nil
    /// Haberleri zaten Türkçe; çevrilmez.
    var turkce = false
    /// Konusu geniş kaynaklarda yalnız aramayla ilgili haberler alınır.
    var suzgec = false
    var arsiv: Arsiv? = nil

    static let hepsi: [Kaynak] = [
        Kaynak(id: "google-durum", ad: "Google Arama Durumu", adres: URL(string: "https://status.search.google.com/incidents.json")!, tur: .resmi, bicim: .googleDurum, puan: 60, neden: "Resmî Google duyurusu"),
        Kaynak(id: "google-blog", ad: "Google Search Central", adres: URL(string: "https://developers.google.com/search/blog/feed.xml")!, tur: .resmi, puan: 60, neden: "Resmî Google duyurusu"),
        Kaynak(id: "google-belge", ad: "Google Belge Güncellemeleri", adres: URL(string: "https://developers.google.com/search/updates/search_docs_updates.rss")!, tur: .resmi, puan: 45, neden: "Google belgeleri değişti"),
        Kaynak(id: "google-video", ad: "Google Search Central (YouTube)", adres: URL(string: "https://www.youtube.com/feeds/videos.xml?channel_id=UCWf2ZlNsCGDS89VBF_awNvA")!, tur: .resmi, puan: 15, neden: "Google videosu"),
        Kaynak(id: "google-urun", ad: "Google Arama Ürün Blogu", adres: URL(string: "https://blog.google/products/search/rss/")!, tur: .resmi, puan: 15, neden: "Google ürün duyurusu"),
        Kaynak(id: "bing", ad: "Bing Webmaster", adres: URL(string: "https://blogs.bing.com/webmaster/feed")!, tur: .resmi, puan: 35, neden: "Resmî Bing duyurusu"),
        Kaynak(id: "seroundtable", ad: "Search Engine Roundtable", adres: URL(string: "https://feeds.feedburner.com/SearchEngineRoundtable1")!, tur: .haber, puan: 10),
        Kaynak(id: "sejournal", ad: "Search Engine Journal", adres: URL(string: "https://www.searchenginejournal.com/feed/")!, tur: .haber, puan: 10),
        Kaynak(id: "ppcland", ad: "PPC Land", adres: URL(string: "https://ppc.land/rss/")!, tur: .haber, puan: 5, suzgec: true),
        Kaynak(id: "webrazzi", ad: "Webrazzi (Google)", adres: URL(string: "https://webrazzi.com/etiket/google/feed/")!, tur: .haber, puan: 5, turkce: true, suzgec: true),
        Kaynak(id: "gsqi", ad: "Glenn Gabe (GSQi)", adres: URL(string: "https://www.gsqi.com/marketing-blog/feed/")!, tur: .uzman, puan: 10),
        Kaynak(id: "mariehaynes", ad: "Marie Haynes", adres: URL(string: "https://www.mariehaynes.com/feed/")!, tur: .uzman, puan: 10),
        Kaynak(id: "lilyray", ad: "Lily Ray", adres: URL(string: "https://lilyraynyc.substack.com/feed")!, tur: .uzman, puan: 10, arsiv: .substack),
        Kaynak(id: "aleyda", ad: "Aleyda Solis", adres: URL(string: "https://www.aleydasolis.com/en/feed/")!, tur: .uzman, puan: 10),
        Kaynak(id: "growthmemo", ad: "Growth Memo (Kevin Indig)", adres: URL(string: "https://www.growth-memo.com/feed")!, tur: .uzman, puan: 10, arsiv: .substack),
        Kaynak(id: "seogooglenews", ad: "SEO for Google News (Barry Adams)", adres: URL(string: "https://www.seoforgooglenews.com/feed")!, tur: .uzman, puan: 10, arsiv: .substack),
        Kaynak(id: "wtfseo", ad: "WTF is SEO?", adres: URL(string: "https://www.seoforjournalism.com/feed")!, tur: .uzman, puan: 5, arsiv: .substack),
        Kaynak(id: "ipullrank", ad: "iPullRank", adres: URL(string: "https://ipullrank.com/feed")!, tur: .uzman, puan: 5),
        Kaynak(id: "sparktoro", ad: "SparkToro", adres: URL(string: "https://sparktoro.com/blog/feed/")!, tur: .uzman, puan: 5),
        Kaynak(id: "brodie", ad: "Brodie Clark", adres: URL(string: "https://brodieclark.com/feed/")!, tur: .uzman, puan: 10),
        Kaynak(id: "dinersclub", ad: "SEOs Diners Club (Mert Erkal)", adres: URL(string: "https://seosdinersclub.beehiiv.com/feed")!, tur: .uzman, puan: 10, arsiv: .beehiiv),
        Kaynak(id: "seoforlunch", ad: "SEO For Lunch (Nick LeRoy)", adres: URL(string: "https://www.seoforlunch.com/feed")!, tur: .uzman, puan: 5, arsiv: .beehiiv),
        Kaynak(id: "zyppy", ad: "Zyppy Signal (Cyrus Shepard)", adres: URL(string: "https://signal.zyppy.com/feed")!, tur: .uzman, puan: 10, arsiv: .substack),
        Kaynak(id: "productledseo", ad: "Product-Led SEO (Eli Schwartz)", adres: URL(string: "https://www.productledseo.com/feed")!, tur: .uzman, puan: 5, arsiv: .substack),
        Kaynak(id: "searchleaders", ad: "Search Leaders", adres: URL(string: "https://newsletter.searchleaders.ai/feed")!, tur: .uzman, puan: 5, arsiv: .substack),
        Kaynak(id: "icerikbulutu", ad: "İçerik Pazarlaması Bülteni", adres: URL(string: "https://icerikbulutuakademi.substack.com/feed")!, tur: .uzman, puan: 5, turkce: true, arsiv: .substack),
        Kaynak(id: "ahrefs", ad: "Ahrefs", adres: URL(string: "https://ahrefs.com/blog/feed/")!, tur: .arac, puan: 5),
        Kaynak(id: "semrush", ad: "Semrush", adres: URL(string: "https://www.semrush.com/blog/feed/")!, tur: .arac, puan: 5),
        Kaynak(id: "moz", ad: "Moz", adres: URL(string: "https://moz.com/feeds/blog.rss")!, tur: .arac, puan: 5),
        Kaynak(id: "yoast", ad: "Yoast", adres: URL(string: "https://yoast.com/feed/")!, tur: .arac, puan: 5),
        Kaynak(id: "sistrix", ad: "SISTRIX", adres: URL(string: "https://www.sistrix.com/feed/")!, tur: .arac, puan: 5),
        Kaynak(id: "screamingfrog", ad: "Screaming Frog", adres: URL(string: "https://www.screamingfrog.co.uk/feed/")!, tur: .arac, puan: 5),
        Kaynak(id: "oncrawl", ad: "Oncrawl", adres: URL(string: "https://www.oncrawl.com/feed/")!, tur: .arac, puan: 5),
        Kaynak(id: "rankmath", ad: "Rank Math", adres: URL(string: "https://rankmath.com/blog/feed/")!, tur: .arac, puan: 5),
        Kaynak(id: "schemaapp", ad: "Schema App", adres: URL(string: "https://www.schemaapp.com/feed/")!, tur: .arac, puan: 5),
        Kaynak(id: "sterlingsky", ad: "Sterling Sky", adres: URL(string: "https://www.sterlingsky.ca/feed/")!, tur: .yerel, puan: 5),
        Kaynak(id: "nearmedia", ad: "Near Media", adres: URL(string: "https://www.nearmedia.co/rss/")!, tur: .yerel, puan: 5),
        Kaynak(id: "whitespark", ad: "Whitespark", adres: URL(string: "https://whitespark.ca/feed/")!, tur: .yerel, puan: 5),
        Kaynak(id: "seofomo", ad: "SEOFOMO (Aleyda Solis)", adres: URL(string: "https://hub.seofomo.co/newsletters/")!, tur: .bulten, bicim: .seofomo),
    ] + hesaplar.map { h in
        Kaynak(id: "bsky-" + h.0, ad: h.1,
               adres: URL(string: "https://public.api.bsky.app/xrpc/app.bsky.feed.getAuthorFeed?filter=posts_no_replies&limit=60&actor=" + h.0)!,
               tur: .sosyal, bicim: .bluesky, suzgec: true)
    }

    /// Bluesky'de SEO yazan kişiler. X (Twitter) ücretsiz okuma yolu vermediği için burada yok.
    private static let hesaplar: [(String, String)] = [
        ("glenngabe.bsky.social", "Glenn Gabe"),
        ("lilyray.nyc", "Lily Ray"),
        ("aleyda.bsky.social", "Aleyda Solis"),
        ("markwilliamscook.com", "Mark Williams-Cook"),
        ("jono.id", "Jono Alderson"),
        ("dejanseo.bsky.social", "Dan Petrovic"),
        ("mariehaynes.bsky.social", "Marie Haynes"),
        ("johnmu.com", "John Mueller (Google)"),
        ("methode.bsky.social", "Gary Illyes (Google)"),
        ("splitti.online", "Martin Splitt"),
    ]

    static func bul(_ id: String) -> Kaynak {
        hepsi.first { $0.id == id } ?? Kaynak(id: id, ad: id, adres: URL(string: "https://example.invalid")!)
    }

    // Kapatılan kaynaklar ayarda tutulur; varsayılan: hepsi açık.
    static let kapaliAnahtari = "kapaliKaynaklar"
    static var kapalilar: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: kapaliAnahtari) ?? []) }
        set { UserDefaults.standard.set(newValue.sorted(), forKey: kapaliAnahtari) }
    }
    static var acikOlanlar: [Kaynak] { let k = kapalilar; return hepsi.filter { !k.contains($0.id) } }
}
