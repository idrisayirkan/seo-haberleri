import Foundation

enum Metin {
    /// HTML'i düz metne çevirir. Betik çalıştırmaz, dış kaynak yüklemez.
    static func duz(_ html: String) -> String {
        var s = html
        for d in ["(?is)<(script|style)[^>]*>.*?</\\1>", "(?is)<p>\\s*The post .*? appeared first on .*?</p>",
                  "(?is)<div class=\"read-more\">.*?</div>", "(?s)<!--.*?-->"] {
            s = s.replacingOccurrences(of: d, with: " ", options: .regularExpression)
        }
        s = s.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        s = varliklariCoz(s)
        s = s.replacingOccurrences(of: "[\\s\\u00A0]+", with: " ", options: .regularExpression)
        s = s.replacingOccurrences(of: " ([.,;:!?])(?=\\s|$)", with: "$1", options: .regularExpression)
        return s.trimmingCharacters(in: .whitespaces)
    }

    private static let varliklar = ["amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ",
        "hellip": "…", "ndash": "–", "mdash": "—", "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”", "rsaquo": "›"]

    static func varliklariCoz(_ s: String) -> String {
        guard s.contains("&"), let re = try? NSRegularExpression(pattern: "&(#x?[0-9A-Fa-f]+|[A-Za-z]+);") else { return s }
        let ns = s as NSString
        var son = "", yer = 0
        for m in re.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
            son += ns.substring(with: NSRange(location: yer, length: m.range.location - yer))
            let ad = ns.substring(with: m.range(at: 1))
            var karsilik = varliklar[ad]
            if ad.hasPrefix("#") {
                let hex = ad.lowercased().hasPrefix("#x")
                if let n = UInt32(ad.dropFirst(hex ? 2 : 1), radix: hex ? 16 : 10), let u = Unicode.Scalar(n) { karsilik = String(Character(u)) }
            }
            son += karsilik ?? ns.substring(with: m.range)
            yer = m.range.location + m.range.length
        }
        return son + ns.substring(from: yer)
    }

    /// Haber metnini kopyalamamak için özet kısa tutulur; mümkünse cümle sonunda kesilir.
    static func kisalt(_ s: String, _ sinir: Int = 220) -> String {
        guard s.count > sinir else { return s }
        let bas = String(s.prefix(sinir))
        if let r = bas.range(of: "[.!?] ", options: [.regularExpression, .backwards]),
           bas.distance(from: bas.startIndex, to: r.lowerBound) > sinir / 3 {
            return String(bas[...r.lowerBound])
        }
        let kelime = bas.lastIndex(of: " ").map { String(bas[..<$0]) } ?? bas
        return kelime.trimmingCharacters(in: CharacterSet(charactersIn: " ,;:–—-…")) + "…"
    }

    /// Türkçe harf ve büyük/küçük farkını yok sayan arama biçimi: "İçerik" ve "icerik" aynıdır.
    static func arama(_ s: String) -> String {
        s.replacingOccurrences(of: "İ", with: "i").replacingOccurrences(of: "I", with: "i").replacingOccurrences(of: "ı", with: "i")
            .lowercased().folding(options: .diacriticInsensitive, locale: nil)
    }

    static func varMi(_ s: String, _ desen: String) -> Bool {
        s.range(of: desen, options: [.regularExpression, .caseInsensitive]) != nil
    }
}
