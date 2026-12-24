import Foundation
import SQLite3

private let KOPYALA = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// Bütün haberlerin durduğu yerel arşiv. Haberler hiçbir zaman silinmez.
final class Veritabani: @unchecked Sendable {
    static let klasor: URL = {
        // Deneme için ayrı klasör: SEO_HABERLERI_KLASOR=/bir/yer
        if let k = ProcessInfo.processInfo.environment["SEO_HABERLERI_KLASOR"] { return URL(fileURLWithPath: k) }
        return WidgetOzeti.klasor
    }()

    private var db: OpaquePointer?
    private let kilit = NSRecursiveLock()

    init(yol: URL = klasor.appendingPathComponent("haberler.sqlite")) throws {
        try FileManager.default.createDirectory(at: yol.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard sqlite3_open(yol.path, &db) == SQLITE_OK else { throw hata() }
        sqlite3_busy_timeout(db, 5000)
        try calistir("PRAGMA journal_mode=WAL")
        try calistir("""
            CREATE TABLE IF NOT EXISTS haber(
              id INTEGER PRIMARY KEY, kaynak TEXT NOT NULL, anahtar TEXT NOT NULL,
              baslik TEXT NOT NULL, baslik_tr TEXT, ozet TEXT NOT NULL, ozet_tr TEXT,
              link TEXT NOT NULL, tarih REAL NOT NULL, eklenme REAL NOT NULL,
              okundu INTEGER NOT NULL DEFAULT 0, arama TEXT NOT NULL DEFAULT '',
              UNIQUE(kaynak, anahtar))
            """)
        try calistir("CREATE TABLE IF NOT EXISTS gun_ozeti(gun REAL PRIMARY KEY, icerik TEXT NOT NULL)")
        try calistir("CREATE TABLE IF NOT EXISTS bulten(id TEXT PRIMARY KEY, baslik TEXT NOT NULL, tarih REAL NOT NULL, link TEXT NOT NULL)")
        var sutunlar: Set<String> = []
        try calistir("PRAGMA table_info(haber)") { sutunlar.insert(String(cString: sqlite3_column_text($0, 1))) }
        if !sutunlar.contains("bolum") { try calistir("ALTER TABLE haber ADD COLUMN bolum TEXT") }
        try calistir("CREATE INDEX IF NOT EXISTS haber_tarih ON haber(tarih DESC)")
    }
    deinit { sqlite3_close(db) }

    private func hata() -> NSError {
        NSError(domain: "Veritabani", code: Int(sqlite3_errcode(db)), userInfo: [NSLocalizedDescriptionKey: String(cString: sqlite3_errmsg(db))])
    }

    @discardableResult
    private func calistir(_ sql: String, _ d: [Any?] = [], satir: ((OpaquePointer) -> Void)? = nil) throws -> Int {
        kilit.lock(); defer { kilit.unlock() }
        var s: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &s, nil) == SQLITE_OK, let s else { throw hata() }
        defer { sqlite3_finalize(s) }
        for (i, v) in d.enumerated() {
            let n = Int32(i + 1)
            switch v {
            case let v as String: sqlite3_bind_text(s, n, v, -1, KOPYALA)
            case let v as Date: sqlite3_bind_double(s, n, v.timeIntervalSince1970)
            case let v as Int64: sqlite3_bind_int64(s, n, v)
            case let v as Int: sqlite3_bind_int64(s, n, Int64(v))
            default: sqlite3_bind_null(s, n)
            }
        }
        while true {
            switch sqlite3_step(s) {
            case SQLITE_ROW: satir?(s)
            case SQLITE_DONE: return Int(sqlite3_changes(db))
            default: throw hata()
            }
        }
    }

    /// Yeni olanları ekler, zaten kayıtlı olanlara dokunmaz. Eklenen sayısını döndürür.
    func ekle(_ haberler: [HamHaber], kaynak: String) throws -> Int {
        kilit.lock(); defer { kilit.unlock() }
        let simdi = Date()
        var eklenen = 0
        try calistir("BEGIN IMMEDIATE")
        do {
            for h in haberler {
                eklenen += try calistir("""
                    INSERT OR IGNORE INTO haber(kaynak, anahtar, baslik, baslik_tr, ozet, ozet_tr, link, tarih, eklenme, arama) VALUES(?,?,?,?,?,?,?,?,?,?)
                    """, [kaynak, h.anahtar, h.baslik, h.baslikTR, h.ozet, h.ozetTR, h.link, min(h.tarih, simdi), simdi,
                          Metin.arama([h.baslik, h.baslikTR ?? "", h.ozet].joined(separator: " "))])
            }
            try calistir("COMMIT")
        } catch { _ = try? calistir("ROLLBACK"); throw error }
        return eklenen
    }

    func ceviriYaz(_ h: Haber, baslikTR: String?, ozetTR: String?) throws {
        let b = baslikTR ?? h.baslikTR, o = ozetTR ?? h.ozetTR
        try calistir("UPDATE haber SET baslik_tr=?, ozet_tr=?, arama=? WHERE id=?",
                     [b, o, Metin.arama([h.baslik, b ?? "", h.ozet, o ?? ""].joined(separator: " ")), h.id])
    }

    func okunduYap(_ id: Int64, _ okundu: Bool = true) throws {
        try calistir("UPDATE haber SET okundu=? WHERE id=?", [okundu ? 1 : 0, id])
    }

    func cevrilecekler(arsivDahil: Bool = true) throws -> [Haber] {
        try sec("WHERE (baslik_tr IS NULL OR (ozet_tr IS NULL AND ozet<>'')) " + (arsivDahil ? "" : "AND tarih > strftime('%s','now','-45 days') ") + "ORDER BY (tarih < strftime('%s','now','-45 days')), tarih DESC, id", [])
    }

    func haber(_ id: Int64) throws -> Haber? { try sec("WHERE id=?", [id]).first }

    /// Arşiv araması: kelimelerin hepsi geçmeli; kaynak ve tarih aralığı isteğe bağlı.
    func ara(kelime: String = "", kaynak: String? = nil, baslangic: Date? = nil, bitis: Date? = nil, sinir: Int = 20_000) throws -> [Haber] {
        var kosul: [String] = [], d: [Any?] = []
        for k in Metin.arama(kelime).split(separator: " ") {
            kosul.append("arama LIKE ? ESCAPE '\\'")
            let kacis = k.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "%", with: "\\%").replacingOccurrences(of: "_", with: "\\_")
            d.append("%\(kacis)%")
        }
        if let kaynak { kosul.append("kaynak=?"); d.append(kaynak) }
        if let baslangic { kosul.append("tarih>=?"); d.append(baslangic) }
        if let bitis { kosul.append("tarih<?"); d.append(bitis) }
        d.append(sinir)
        return try sec((kosul.isEmpty ? "" : "WHERE " + kosul.joined(separator: " AND ")) + " ORDER BY tarih DESC, id DESC LIMIT ?", d)
    }

    // MARK: Bülten

    func bultenVar(_ id: String) throws -> Bool {
        var v = false
        try calistir("SELECT 1 FROM bulten WHERE id=?", [id]) { _ in v = true }
        return v
    }
    func bultenEkle(_ s: BultenSayisi, maddeler: [(ham: HamHaber, bolum: Seofomo.Bolum)]) throws {
        kilit.lock(); defer { kilit.unlock() }
        _ = try ekle(maddeler.map(\.ham), kaynak: Seofomo.kaynakID)
        for m in maddeler { try calistir("UPDATE haber SET bolum=? WHERE kaynak=? AND anahtar=?", [m.bolum.rawValue, Seofomo.kaynakID, m.ham.anahtar]) }
        try calistir("INSERT OR REPLACE INTO bulten(id, baslik, tarih, link) VALUES(?,?,?,?)", [s.id, s.baslik, s.tarih, s.link])
    }
    func bultenler() throws -> [BultenSayisi] {
        var l: [BultenSayisi] = []
        try calistir("""
            SELECT b.id, b.baslik, b.tarih, b.link, (SELECT count(*) FROM haber h WHERE h.kaynak='seofomo' AND h.anahtar >= b.id || '#' AND h.anahtar < b.id || '$')
            FROM bulten b ORDER BY b.tarih DESC
            """) { s in
            func m(_ i: Int32) -> String { String(cString: sqlite3_column_text(s, i)) }
            l.append(BultenSayisi(id: m(0), baslik: m(1), tarih: Date(timeIntervalSince1970: sqlite3_column_double(s, 2)), link: m(3), maddeSayisi: Int(sqlite3_column_int(s, 4))))
        }
        return l
    }
    func bultenMaddeleri(_ id: String) throws -> [Haber] {
        try sec("WHERE kaynak='seofomo' AND anahtar >= ? AND anahtar < ? ORDER BY id", [id + "#", id + "$"])
    }

    func gunOzetiYaz(_ o: GunOzeti) throws {
        try calistir("INSERT OR REPLACE INTO gun_ozeti(gun, icerik) VALUES(?,?)", [o.gun, String(decoding: try JSONEncoder().encode(o), as: UTF8.self)])
    }
    func gunOzeti(_ gun: Date) throws -> GunOzeti? { try gunOzetleri("WHERE gun=?", [gun]).first }
    func gunOzetleri(_ kosul: String = "ORDER BY gun DESC", _ d: [Date] = []) throws -> [GunOzeti] {
        var l: [GunOzeti] = []
        try calistir("SELECT icerik FROM gun_ozeti " + kosul, d) { s in
            if let m = sqlite3_column_text(s, 0), let o = try? JSONDecoder().decode(GunOzeti.self, from: Data(String(cString: m).utf8)) { l.append(o) }
        }
        return l
    }

    func var_(kaynak: String, anahtar: String) throws -> Bool {
        var v = false
        try calistir("SELECT 1 FROM haber WHERE kaynak=? AND anahtar=?", [kaynak, anahtar]) { _ in v = true }
        return v
    }
    func kaynakSayilari() throws -> [String: Int] {
        var s: [String: Int] = [:]
        try calistir("SELECT kaynak, count(*) FROM haber GROUP BY kaynak") { s[String(cString: sqlite3_column_text($0, 0))] = Int(sqlite3_column_int($0, 1)) }
        return s
    }

    func sayi() throws -> Int {
        var n = 0
        try calistir("SELECT count(*) FROM haber") { n = Int(sqlite3_column_int64($0, 0)) }
        return n
    }

    private func sec(_ kuyruk: String, _ d: [Any?]) throws -> [Haber] {
        var sonuc: [Haber] = []
        try calistir("SELECT id,kaynak,baslik,baslik_tr,ozet,ozet_tr,link,tarih,okundu,bolum FROM haber " + kuyruk, d) { s in
            func m(_ i: Int32) -> String? { sqlite3_column_text(s, i).map { String(cString: $0) } }
            sonuc.append(Haber(id: sqlite3_column_int64(s, 0), kaynakID: m(1) ?? "", baslik: m(2) ?? "", baslikTR: m(3), ozet: m(4) ?? "",
                               ozetTR: m(5), link: m(6) ?? "", tarih: Date(timeIntervalSince1970: sqlite3_column_double(s, 7)),
                               okundu: sqlite3_column_int(s, 8) != 0, bolum: m(9)))
        }
        return sonuc
    }
}
