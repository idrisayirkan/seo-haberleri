import AppKit
import Foundation
import Translation

/// Mac'in kendi çevirisi: cihaz içinde, ücretsiz, internetsiz çalışır.
final class Cevirmen {
    private let oturum: TranslationSession
    private static let en = Locale.Language(identifier: "en"), tr = Locale.Language(identifier: "tr")

    /// Türkçe dil paketi Mac'te kurulu değilse nil.
    init?() async {
        let durum = await LanguageAvailability(preferredStrategy: .highFidelity).status(from: Self.en, to: Self.tr)
        guard durum == .installed else { return nil }
        oturum = TranslationSession(installedSource: Self.en, target: Self.tr, preferredStrategy: .highFidelity)
    }

    /// googleBelgesi: yalnız Google'ın kendi belge güncellemeleri için; başka kaynakta özne eklemek haberi yanlışlar.
    func baslik(_ s: String, googleBelgesi: Bool = false) async -> String? {
        // Google belgelerinde özne yazılmaz: "Added a FAQ…" → "ekledim" diye çevrilmesin.
        if googleBelgesi, let m = s.wholeMatch(of: #/(Add|Updat|Remov|Clarif[iy]|Port|Consolidat|Mov|Renam|Expand|Document|Introduc|Replac|Chang|Fix|Correct|Simplif[iy]|Publish)(?:ed|ing)( .+)/#) {
            let kok = String(m.1).lowercased().replacingOccurrences(of: "fy", with: "fi")
            return await baslik("Google \(kok)ed\(m.2)")
        }
        guard var c = await cevir(await CumleDuzeni.hazirla(s)) else { return nil }
        if c.hasSuffix("."), !c.hasSuffix(".."), !s.hasSuffix(".") { c.removeLast() }
        // "schema", "core update" gibi küçük yazılan terimler başa gelirse büyütülür.
        return c.prefix(1).uppercased(with: Locale(identifier: "tr_TR")) + c.dropFirst()
    }
    func ozet(_ s: String) async -> String? { await cevir(s) }

    /// Çevirmenin sık yaptığı küçük hatalar.
    private static let duzeltmeler = ["Sorun #": "Sayı #", "sorun #": "sayı #", " bir bir ": " bir ", "özetlemesi": "özeti", "Özetlemesi": "Özeti", "Beyaz tahta cuma": "Whiteboard Friday", "Beyaz Tahta Cuma": "Whiteboard Friday"]

    private func cevir(_ ham: String) async -> String? {
        // "1 in 5 visits" yüzde sanılıyor; açık yazılınca doğru çevriliyor.
        let s = ham.replacingOccurrences(of: "\\b1 (?:in|out of) (\\d+)\\b", with: "one out of every $1", options: .regularExpression)
            // "Crawl" gezinme, tırmanma ya da sürüngen oluyor; SEO'daki karşılığı tarama.
            .replacingOccurrences(of: "(?<!Common )\\bcrawlers\\b", with: "scanning bots", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "(?<!Common )\\bcrawler\\b", with: "scanning bot", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "\\bcrawl(ing|ed|able)\\b", with: "scann$1", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "(?<!Common )\\bcrawl(s?)\\b(?! budget)", with: "scan$1", options: [.regularExpression, .caseInsensitive])
            // Deyimler kelime kelime çevrilince anlamsızlaşıyor ("düşük meyve").
            .replacingOccurrences(of: "low[- ]hanging fruits?", with: "easy opportunities", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "\\bin the wild\\b", with: "in live results", options: [.regularExpression, .caseInsensitive])
        let (sakli, terimler) = Terim.sakla(s)
        if !terimler.isEmpty, let c = try? await oturum.translate(sakli).targetText, let son = Terim.geriKoy(duzelt(c.trimmingCharacters(in: .whitespacesAndNewlines)), terimler) { return son }
        // Terim yoksa ya da işaretler bozulduysa düz çeviri.
        guard let c = try? await oturum.translate(s).targetText, !c.isEmpty else { return nil }
        return duzelt(c.trimmingCharacters(in: .whitespacesAndNewlines))
    }
    private func duzelt(_ s: String) -> String { Self.duzeltmeler.reduce(s) { $0.replacingOccurrences(of: $1.key, with: $1.value) } }
}

/// İngilizce haber başlıklarında Her Kelime Büyük Yazılır ve çeviri bunları özel ad sanır ("Skew Google Ads").
/// Çeviriden önce özel adlar dışındaki kelimeler küçültülür.
enum CumleDuzeni {
    private static let adlar: Set<String> = ["Google", "Bing", "Microsoft", "Meta", "Apple", "Amazon", "Yahoo", "Gemini", "Claude", "Chrome", "Android", "Reddit", "Perplexity",
        "Christmas", "Halloween", "Thanksgiving", "Easter", "Doodle", "Europe", "America", "Turkey", "China", "India", "Discover", "English", "French", "German", "Spanish", "European",
        "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December",
        "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    /// Bir markanın hemen ardından gelirse ürün adıdır: "Google Maps", "Merchant Center".
    private static let urunler: Set<String> = ["Search", "Ads", "Maps", "Analytics", "Trends", "News", "Business", "Profile", "Profiles", "Images", "Shopping", "Merchant", "Center",
        "Console", "Assistant", "Lens", "Finance", "Cloud", "Docs", "Sheets", "Webmaster", "Tools", "Edge", "Copilot", "Store", "Home", "Photos"]

    @MainActor static func hazirla(_ s: String) -> String {
        let k = s.split(separator: " ").map(String.init)
        let uzun = k.dropFirst().filter { $0.count > 3 && $0.first!.isLetter }
        guard uzun.count > 1, uzun.filter({ $0.first!.isUppercase }).count * 10 > uzun.count * 6 else { return s }
        var basta = true, markadan = false
        return k.map { kelime in
            let govde = kelime.trimmingCharacters(in: .punctuationCharacters)
            let kok = govde.replacingOccurrences(of: "['’]s$", with: "", options: .regularExpression)
            let ad = adlar.contains(kok) || (markadan && urunler.contains(kok))
            defer {
                basta = [":", ".", "?", "!"].contains { kelime.hasSuffix($0) } || ["–", "—", "-", "|"].contains(kelime)
                markadan = ad && !basta
            }
            if basta || ad || govde.isEmpty || !govde.first!.isUppercase { return kelime }
            // iPhone, SEO, GA4, ChatGPT gibi yazılışlar korunur; "Pay-Per-Lead" küçülür.
            let parcalar = govde.split(separator: "-")
            if parcalar.contains(where: { $0.dropFirst().contains { $0.isUppercase || $0.isNumber } }) { return kelime }
            let kucuk = kok.lowercased().replacingOccurrences(of: "’", with: "'")
            let hata = NSSpellChecker.shared.checkSpelling(of: kucuk, startingAt: 0, language: "en", wrap: false, inSpellDocumentWithTag: 0, wordCount: nil)
            return hata.length == 0 ? kelime.lowercased() : kelime
        }.joined(separator: " ")
    }
}
