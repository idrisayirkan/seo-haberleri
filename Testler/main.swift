import Foundation

// Gerçek beslemelerle çekirdek denemesi: ./test.sh
var hatali = 0
func dene(_ ad: String, _ k: Bool) { print(k ? "  tamam " : "  HATA  ", ad); if !k { hatali += 1 } }

dene("HTML temizliği", Metin.duz("<p>A &amp; B&#8217;s <b>c</b></p><script>x</script>") == "A & B’s c")
dene("Türkçe arama biçimi", Metin.arama("İÇERİK Sıralama") == "icerik siralama")
dene("İzleme parametresi", Adres.temizle("http://a.com/x?utm_source=b&p=1") == "https://a.com/x?p=1")
dene("Ek uyumu", Terim.geriKoy("XQ1Z'ye ve XQ2Z'yi", [Terim.hepsi.first { $0.yazim == "AI Mode" }!, Terim.hepsi.first { $0.yazim == "core update" }!]) == "AI Mode'a ve core update'i")
dene("Düşen işaret yakalanır", Terim.geriKoy("yok", [Terim.hepsi.first { $0.yazim == "core update" }!]) == nil)
dene("Cümle düzeni", CumleDuzeni.hazirla("Holiday Gift Orders Skew Google Ads Data – 5 Settings To Fix Before January") == "Holiday gift orders skew Google Ads data – 5 settings to fix before January")

dene("Yazar adı ayrılır", Seofomo.yazarsiz("Core Update Preannounced by Barry Schwartz") == "Core Update Preannounced" && Seofomo.yazarsiz("Traffic Down by 20%") == "Traffic Down by 20%")
dene("Uydurma sayı atılır", Ozetleyici.dogrula("Google fixed 12 bugs. It took 99 days. Users are", "12 bugs fixed") == "Google fixed 12 bugs.")
if let c = await Cevirmen() {
    let m = await c.baslik("Introducing the Microsoft Clarity MCP Server") ?? ""
    let mu = await c.baslik("Google's Mueller Weighs In On SEOs Diners Club Newsletter Debate") ?? ""
    dene("Kişi ve bülten adı korunur: \(mu)", mu.contains("Mueller") && mu.contains("SEOs Diners Club"))
    let mc = await c.baslik("Taming the Bots: AI Crawler Management for the Modern SEO") ?? ""
    dene("Crawl tarama olarak çevrilir: \(mc)", mc.lowercased().contains("tara"))
    let ms = await c.baslik("The SEOs Diners Club - Issue #147 - Weekly SEO Tips & News") ?? ""
    dene("Bülten sayısı sorun diye çevrilmez: \(ms)", ms.contains("Sayı #147"))
    let mv = await c.baslik("Brand SEO: The Low-Hanging Fruit You Are Missing") ?? ""
    dene("Deyim kelime kelime çevrilmez: \(mv)", !mv.lowercased().contains("meyve"))
    dene("Başka kaynağa Google öznesi eklenmez: \(m)", !m.contains("Google") && m.contains("Microsoft Clarity"))
    let g = await c.baslik("Added a FAQ to the spam policy", googleBelgesi: true) ?? ""
    dene("Google belgesinde özne var: \(g)", g.hasPrefix("Google"))
    let b = await c.baslik("Google Analytics Missed the Source of 1 in 5 Visits") ?? ""
    dene("Oran yüzdeye dönmez: \(b)", !b.contains("%"))
}
if CommandLine.arguments.contains("--ozet") {   // SEO_HABERLERI_KLASOR ile arşivin kopyasında çalıştır
    let vt = try Veritabani(), dun = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
    let bas = Date()
    guard let o = await Ozetleyici(vt: vt).cikar(dun) else { print("özet yok"); exit(1) }
    print("GENEL:", o.genel)
    for m in o.maddeler { print("\n•", try vt.haber(m.id)!.gorunenBaslik, m.sayfaOkundu ? "[sayfa]" : "[besleme]", m.nedenler, "\n ", m.metin) }
    for k in o.kisiler { print("\n@", Kaynak.bul(k.kaynakID).ad, k.gonderiler.count, "\n ", k.metin) }
    print("\nDiğer:", o.digerleri.count, "süre:", Int(-bas.timeIntervalSinceNow), "sn"); exit(0)
}

for i in CommandLine.arguments.dropFirst() where i.hasSuffix(".html") {
    let s = BultenSayisi(id: "x", baslik: "", tarih: Date(), link: "", maddeSayisi: 0)
    let m = Seofomo.coz(try String(contentsOfFile: i, encoding: .utf8), s)
    print("\n#####", i.suffix(16), m.count); for x in m { print("[\(x.bolum)] \(x.ham.baslik)\n      \(x.ham.ozet.prefix(150))") }
}
if CommandLine.arguments.contains(where: { $0.hasSuffix(".html") }) { exit(0) }

let yol = FileManager.default.temporaryDirectory.appendingPathComponent("seo-test-\(UUID().uuidString).sqlite")
let vt = try Veritabani(yol: yol)
for k in Kaynak.hepsi where k.bicim != .seofomo {
    do {
        let h = try await BeslemeOkuyucu.getir(k)
        let ilk = try vt.ekle(h, kaynak: k.id), iki = try vt.ekle(h, kaynak: k.id)
        dene("\(k.ad): \(h.count) haber, \(ilk) kayıt", iki == 0 && (ilk > 0 || k.suzgec))
    } catch { dene("\(k.ad): \(error.localizedDescription)", false) }
}
dene("Kelime araması", try !vt.ara(kelime: "core UPDATE").isEmpty)
dene("Aramada özel işaret", try vt.ara(kelime: "%_%zzz").isEmpty)
let hepsi = try vt.ara()
let gruplar = Gruplama.grupla(hepsi.filter(\.kaynak.akista))
print("\nBirleşen haberler:")
for g in gruplar where g.digerleri.count > 0 { print("  •", g.hepsi.map { "[\($0.kaynakID)] \($0.baslik)" }.joined(separator: "\n      ")) }
print("\nHaftanın önemlileri:")
for o in Onem.sec(gruplar.filter { $0.ana.tarih >= Yenileyici.haftaBasi(Date()) }, enFazla: 15) { print("  \(o.puan)  \(o.grup.ana.baslik)  — \(o.neden)") }
if CommandLine.arguments.contains("--ceviri"), let c = await Cevirmen() {
    print("\nÇeviri:")
    for h in hepsi.filter({ $0.baslikTR == nil }).prefix(45) { print("  \(h.baslik)\n    → \(await c.baslik(h.baslik) ?? "-")") }
}
print(hatali == 0 ? "\nHepsi geçti" : "\n\(hatali) hata"); exit(hatali == 0 ? 0 : 1)
