import Foundation

/// Aynı olayı anlatan haberler tek satırda toplanır.
struct HaberGrubu: Identifiable, Hashable, Sendable {
    let ana: Haber
    let digerleri: [Haber]
    var id: Int64 { ana.id }
    var hepsi: [Haber] { [ana] + digerleri }
    var kaynakSayisi: Int { Set(hepsi.map(\.kaynakID)).count }
    var okundu: Bool { ana.okundu }
}

enum Gruplama {
    private static let onemsiz: Set<String> = Set("""
        a an and are as at be but by can do does for from get has have how in into is it its it's more most my new no not now of on or our out
        over says say said still that the their them they this to up use using via was we what when where why will with you your after about
        all also than then here some may via just don't doesn't isn't aren't google google's search seo ai update updates updated
        january february march april may june july august september october november december recap daily
        """.split(whereSeparator: \.isWhitespace).map(String.init))

    static func kelimeler(_ s: String) -> Set<String> {
        Set(s.lowercased().replacingOccurrences(of: "’", with: "'").split { !$0.isLetter && !$0.isNumber && $0 != "'" }.map { k -> String in
            var k = String(k)
            if k.hasSuffix("'s") { k.removeLast(2) }
            // Kaba kök: leaked/leaks, ads/ad aynı sayılsın.
            for ek in ["ing", "ed", "es", "s"] where k.count > ek.count + 3 && k.hasSuffix(ek) { k.removeLast(ek.count); break }
            return k
        }.filter { $0.count > 1 && !onemsiz.contains($0) && !($0.count == 4 && $0.hasPrefix("20") && Int($0) != nil) })
    }

    /// "Google completes December 2026 spam update" → "december-spam-bitti". Algoritma güncellemelerini kesin eşler.
    static func guncellemeAnahtari(_ h: Haber) -> String? {
        // Google Durum'da aşama özetin ilk cümlesindedir; devamında "to complete" gibi yanıltıcı sözler geçer.
        let ilkCumle = h.ozet.components(separatedBy: ". ").first ?? ""
        let m = h.baslik.lowercased() + (h.kaynakID == "google-durum" ? " " + ilkCumle.lowercased() : "")
        guard let t = m.range(of: "(core|spam|discover) update", options: .regularExpression),
              let ay = GoogleDurum.aylar.keys.first(where: { m.contains($0 + " ") }) else { return nil }
        let tur = m[t].prefix { $0 != " " }
        if Metin.varMi(m, "complete|finished|is done|now done|is over") { return "\(ay)-\(tur)-bitti" }
        if Metin.varMi(m, "preannounce|pre-announce|coming in|scheduled|upcoming") { return "\(ay)-\(tur)-duyuru" }
        if Metin.varMi(m, "release|roll(s|ing|ed)? out|rolling|launch|begin|start") { return "\(ay)-\(tur)-basladi" }
        return nil
    }

    static func grupla(_ haberler: [Haber]) -> [HaberGrubu] {
        let sirali = haberler.sorted { $0.tarih < $1.tarih }
        let kume = sirali.map { kelimeler($0.baslik) }
        let anahtar = sirali.map(guncellemeAnahtari)
        var siklik: [String: Int] = [:]
        for k in kume { for w in k { siklik[w, default: 0] += 1 } }
        let n = Double(max(sirali.count, 1))
        func agirlik(_ w: String) -> Double { log(1 + n / Double(siklik[w] ?? 1)) }
        let toplam = kume.map { $0.reduce(0) { $0 + agirlik($1) } }

        var ust = Array(sirali.indices)
        func kok(_ i: Int) -> Int { var i = i; while ust[i] != i { i = ust[i] }; return i }

        for i in sirali.indices {
            for j in stride(from: i - 1, through: 0, by: -1) {
                guard sirali[i].tarih.timeIntervalSince(sirali[j].tarih) < 4 * 86_400 else { break }
                let ayni: Bool
                if let a = anahtar[i], let b = anahtar[j] { ayni = a == b }
                else if sirali[i].kaynakID == sirali[j].kaynakID { ayni = sirali[i].baslik == sirali[j].baslik && sirali[i].kaynakID != "google-durum" }
                else {
                    // Ortak kelimeler ne kadar az görülen kelimelerse benzerlik o kadar yüksek.
                    let ortak = kume[i].intersection(kume[j])
                    let kisa = min(toplam[i], toplam[j])
                    ayni = ortak.count >= 2 && kisa > 0 && ortak.reduce(0) { $0 + agirlik($1) } / kisa >= 0.55
                }
                if ayni { ust[kok(i)] = kok(j) }
            }
        }
        return Dictionary(grouping: sirali.indices, by: kok).values.map { uyeler in
            let u = uyeler.map { sirali[$0] }.sorted {
                ($0.kaynak.resmi ? 0 : 1, -$0.kaynak.puan, $0.tarih) < ($1.kaynak.resmi ? 0 : 1, -$1.kaynak.puan, $1.tarih)
            }
            return HaberGrubu(ana: u[0], digerleri: Array(u.dropFirst()))
        }.sorted { ($0.ana.tarih, $0.id) > ($1.ana.tarih, $1.id) }
    }
}
