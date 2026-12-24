import Foundation

/// Çeviride bozulmaması gereken SEO terimleri. Yeni terim için listeye satır eklemek yeterli.
struct Terim {
    let desen: String
    let yazim: String
    /// Terimin okunuşunun sonu; ekler buna göre uyar ("AI Mode'a", "core update'i").
    let sonUnlu: Character
    var unluyleBiter = false
    var sertBiter = false
    var harfDuyarli = false

    static let hepsi: [Terim] = [
        Terim(desen: "Search Engine Roundtable", yazim: "Search Engine Roundtable", sonUnlu: "ı"),
        Terim(desen: "Search Engine Journal", yazim: "Search Engine Journal", sonUnlu: "ı"),
        Terim(desen: "Search Engine Land", yazim: "Search Engine Land", sonUnlu: "e"),
        Terim(desen: "core updates?", yazim: "core update", sonUnlu: "e", sertBiter: true),
        Terim(desen: "spam updates?", yazim: "spam update", sonUnlu: "e", sertBiter: true),
        Terim(desen: "helpful content update", yazim: "helpful content update", sonUnlu: "e", sertBiter: true),
        Terim(desen: "crawl budget", yazim: "crawl budget", sonUnlu: "e", sertBiter: true),
        Terim(desen: "canonicali[sz]ation", yazim: "canonicalization", sonUnlu: "ı"),
        Terim(desen: "canonicals?", yazim: "canonical", sonUnlu: "ı"),
        Terim(desen: "hreflang", yazim: "hreflang", sonUnlu: "a"),
        Terim(desen: "AI Overviews?", yazim: "AI Overviews", sonUnlu: "i"),
        Terim(desen: "AI Mode", yazim: "AI Mode", sonUnlu: "o"),
        Terim(desen: "Search Console", yazim: "Search Console", sonUnlu: "o"),
        Terim(desen: "Google Ads", yazim: "Google Ads", sonUnlu: "e", sertBiter: true),
        Terim(desen: "Performance Max", yazim: "Performance Max", sonUnlu: "a", sertBiter: true),
        Terim(desen: "PMax", yazim: "PMax", sonUnlu: "a", sertBiter: true),
        Terim(desen: "pay-per-lead", yazim: "pay-per-lead", sonUnlu: "i"),
        Terim(desen: "robots\\.txt", yazim: "robots.txt", sonUnlu: "e", sertBiter: true),
        Terim(desen: "llms\\.txt", yazim: "llms.txt", sonUnlu: "e", sertBiter: true),
        Terim(desen: "noindex", yazim: "noindex", sonUnlu: "e", sertBiter: true),
        Terim(desen: "nofollow", yazim: "nofollow", sonUnlu: "o"),
        Terim(desen: "sitemaps?", yazim: "sitemap", sonUnlu: "e", sertBiter: true),
        Terim(desen: "backlinks?", yazim: "backlink", sonUnlu: "i", sertBiter: true),
        Terim(desen: "schema(?: markup)?", yazim: "schema", sonUnlu: "a", unluyleBiter: true),
        Terim(desen: "Core Web Vitals", yazim: "Core Web Vitals", sonUnlu: "ı", sertBiter: true),
        Terim(desen: "query fan-?out", yazim: "query fan-out", sonUnlu: "a", sertBiter: true),
        Terim(desen: "Google Discover", yazim: "Google Discover", sonUnlu: "ı"),
        Terim(desen: "E-E-A-T", yazim: "E-E-A-T", sonUnlu: "i", unluyleBiter: true),
        Terim(desen: "Microsoft Clarity", yazim: "Microsoft Clarity", sonUnlu: "i", unluyleBiter: true),
        Terim(desen: "SEO['’]?s Diners Club", yazim: "SEOs Diners Club", sonUnlu: "a"),
        Terim(desen: "SEOFOMO News", yazim: "SEOFOMO News", sonUnlu: "u"),
        Terim(desen: "Growth Memo", yazim: "Growth Memo", sonUnlu: "o", unluyleBiter: true),
        Terim(desen: "Whiteboard Friday", yazim: "Whiteboard Friday", sonUnlu: "e"),
        Terim(desen: "Screaming Frog", yazim: "Screaming Frog", sonUnlu: "o"),
        Terim(desen: "Looker Studio", yazim: "Looker Studio", sonUnlu: "o", unluyleBiter: true),
        Terim(desen: "Search Central", yazim: "Search Central", sonUnlu: "ı"),
        Terim(desen: "Deep Research", yazim: "Deep Research", sonUnlu: "ö"),
        Terim(desen: "Mayo Clinic", yazim: "Mayo Clinic", sonUnlu: "i"),
        Terim(desen: "John Mueller", yazim: "John Mueller", sonUnlu: "ı"),
        Terim(desen: "Mueller", yazim: "Mueller", sonUnlu: "ı"),
        Terim(desen: "Martin Splitt", yazim: "Martin Splitt", sonUnlu: "i", sertBiter: true),
        Terim(desen: "Lily Ray", yazim: "Lily Ray", sonUnlu: "e"),
        Terim(desen: "Perplexity", yazim: "Perplexity", sonUnlu: "i", unluyleBiter: true, harfDuyarli: true),
        Terim(desen: "MCP", yazim: "MCP", sonUnlu: "e", unluyleBiter: true, harfDuyarli: true),
        Terim(desen: "SERPs?", yazim: "SERP", sonUnlu: "e", sertBiter: true, harfDuyarli: true),
        Terim(desen: "GEO", yazim: "GEO", sonUnlu: "o", unluyleBiter: true, harfDuyarli: true),
        Terim(desen: "AEO", yazim: "AEO", sonUnlu: "o", unluyleBiter: true, harfDuyarli: true),
    ]

    /// Terimleri çevirmenin dokunmayacağı işaretlerle değiştirir.
    static func sakla(_ s: String) -> (metin: String, terimler: [Terim]) {
        var m = s, bulunan: [Terim] = []
        for t in hepsi {
            let sec: String.CompareOptions = t.harfDuyarli ? .regularExpression : [.regularExpression, .caseInsensitive]
            while let r = m.range(of: "(?<![\\w-])(?:\(t.desen))(?![\\w])", options: sec) {
                bulunan.append(t)
                m.replaceSubrange(r, with: "XQ\(bulunan.count)Z")
            }
        }
        return (m, bulunan)
    }

    /// İşaretleri terimlere çevirir. Çevirmen birini düşürmüş ya da bozmuşsa nil döner.
    static func geriKoy(_ s: String, _ terimler: [Terim]) -> String? {
        var m = s
        for (i, t) in terimler.enumerated().reversed() {
            let isaret = "XQ\(i + 1)Z"
            guard m.components(separatedBy: isaret).count == 2 else { return nil }
            if let r = m.range(of: "\(isaret)['’]?(\\p{Ll}+)", options: .regularExpression) {
                let ek = m[r].dropFirst(isaret.count).drop { $0 == "'" || $0 == "’" }
                m.replaceSubrange(r, with: "\(t.yazim)'\(t.ekUydur(String(ek)))")
            } else {
                m = m.replacingOccurrences(of: isaret, with: t.yazim)
            }
        }
        return m.contains("XQ") ? nil : m
    }

    func ekUydur(_ ek: String) -> String {
        let kalin = "aıou".contains(sonUnlu)
        let a = kalin ? "a" : "e"
        let i = "aı".contains(sonUnlu) ? "ı" : "ei".contains(sonUnlu) ? "i" : "ou".contains(sonUnlu) ? "u" : "ü"
        let d = sertBiter ? "t" : "d"
        func uyar(_ desen: String) -> Bool { ek.range(of: "^(?:\(desen))$", options: .regularExpression) != nil }
        if uyar("y?[ıiuü]") { return (unluyleBiter ? "y" : "") + i }
        if uyar("s[ıiuü]") { return (unluyleBiter ? "s" : "") + i }
        if uyar("y?[ae]") { return (unluyleBiter ? "y" : "") + a }
        if uyar("n?[ıiuü]n") { return (unluyleBiter ? "n" : "") + i + "n" }
        if uyar("[dt][ae]") { return d + a }
        if uyar("[dt][ae]n") { return d + a + "n" }
        if uyar("[dt][ae]ki") { return d + a + "ki" }
        if uyar("y?l[ae]") { return (unluyleBiter ? "y" : "") + "l" + a }
        return ek
    }
}
