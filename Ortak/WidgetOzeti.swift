import Foundation

/// Uygulamanın yazdığı, widget'ın okuduğu küçük dosya.
struct WidgetOzeti: Codable, Sendable {
    struct Satir: Codable, Identifiable, Sendable {
        let id: Int64
        let baslik: String
        let alt: String
        let tarih: Date
        var ozet: String? = nil
        var adres: URL { URL(string: "seohaberleri://haber/\(id)")! }
    }
    let uretim: Date
    let gunluk: [Satir]
    let hafta: [Satir]
    var manset: Int64? = nil       // bugünün en önemli haberi
    var ozetGunu: Date? = nil
    var ozetMetni: String? = nil

    /// Widget korumalı alanda çalışır; NSHomeDirectory orada başka yeri gösterir, bu yüzden gerçek ev klasörü sorulur.
    static let klasor: URL = {
        let ev = getpwuid(getuid()).map { String(cString: $0.pointee.pw_dir) } ?? NSHomeDirectory()
        return URL(fileURLWithPath: ev).appendingPathComponent("Library/Application Support/SEO Haberleri", isDirectory: true)
    }()
    private static let dosya = klasor.appendingPathComponent("widget.json")

    func yaz() throws { try JSONEncoder().encode(self).write(to: Self.dosya, options: .atomic) }
    static func oku() -> WidgetOzeti? {
        (try? Data(contentsOf: dosya)).flatMap { try? JSONDecoder().decode(WidgetOzeti.self, from: $0) }
    }
}
