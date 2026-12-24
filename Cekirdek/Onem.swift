import Foundation

struct OnemliHaber: Identifiable, Hashable, Sendable {
    let grup: HaberGrubu
    let puan: Int
    let nedenler: [String]
    var id: Int64 { grup.id }
    var neden: String { nedenler.joined(separator: " · ") }
}

/// Haftanın önemlileri. Her puanın okunabilir bir nedeni vardır; nedeni olmayan haber listeye girmez.
enum Onem {
    private struct Kural { let desen: String; let puan: Int; let neden: String }

    private static let kurallar: [Kural] = [
        Kural(desen: "(core|spam|discover|helpful content|reviews) update", puan: 50, neden: "Algoritma güncellemesi"),
        Kural(desen: "manual action|penalt|spam polic|next spam|spam target", puan: 25, neden: "Ceza ve spam kuralları"),
        Kural(desen: "outage|serving .*issue|indexing (bug|issue|problem)|crawling (bug|issue|problem)|disruption", puan: 35, neden: "Arama ya da dizin sorunu"),
        Kural(desen: "getting hit|volatil|ranking (drop|shuffle|shift)|google visibility|traffic (drop|loss)", puan: 25, neden: "Sıralama hareketliliği"),
        Kural(desen: "deprecat|no longer support|drops? support|shut(ting)? down|sunset|retir(es|ing)", puan: 25, neden: "Kaldırılan özellik"),
        Kural(desen: "search console", puan: 20, neden: "Search Console'u ilgilendiriyor"),
        Kural(desen: "ai mode|ai overview|ai search|ai visibility|\\bllms?\\b", puan: 15, neden: "Yapay zekâ araması"),
        Kural(desen: "googlebot|robots\\.txt|canonical|hreflang|noindex|crawl(ing|er)?s?\\b|sitemap|structured data", puan: 15, neden: "Teknik SEO"),
    ]
    /// Reklam, tanıtım, günlük derleme ve kutlama haberleri geriye düşer.
    private static let geri = "premium email|google ads|\\bppc\\b|pmax|performance max|roas|recap|webinar|sponsored|doodle|decoration|template|\\[new feature\\]|snowflake|video 360"

    static func degerlendir(_ g: HaberGrubu) -> OnemliHaber {
        let k = g.ana.kaynak
        var puan = k.puan, nedenler: [String] = []
        if let n = k.neden { nedenler.append(n) }
        let basliklar = g.hepsi.map(\.baslik).joined(separator: " | ")
        for r in kurallar where Metin.varMi(basliklar, r.desen) { puan += r.puan; nedenler.append(r.neden) }
        if g.kaynakSayisi > 1 { puan += 25 * (min(g.kaynakSayisi, 4) - 1); nedenler.append("\(g.kaynakSayisi) kaynakta geçti") }
        if Metin.varMi(g.ana.baslik, geri) { puan -= 45 }
        if Metin.varMi(g.ana.baslik, "\\bhow to\\b|checklist|^\\d+ (ways|best|steps)") { puan -= 15 }   // haber değil, rehber
        return OnemliHaber(grup: g, puan: puan, nedenler: Array(nedenler.prefix(3)))
    }

    static func sec(_ gruplar: [HaberGrubu], enFazla: Int = 10) -> [OnemliHaber] {
        gruplar.map(degerlendir).filter { $0.puan >= 25 && !$0.nedenler.isEmpty }
            .sorted { ($0.puan, $0.grup.ana.tarih) > ($1.puan, $1.grup.ana.tarih) }
            .prefix(enFazla).map { $0 }
    }
}
