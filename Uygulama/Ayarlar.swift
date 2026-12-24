import SwiftUI

struct AyarlarGorunumu: View {
    @Environment(AkisModeli.self) private var model
    @State private var kapalilar = Kaynak.kapalilar
    @State private var gunlukAcik = GunlukGorev.acik
    @State private var saat = GunlukGorev.saat
    @State private var hata: String?
    @AppStorage("gorunum") private var gorunum = Gorunum.sistem

    var body: some View {
        Form {
            Section("Görünüm") {
                Picker("Renkler", selection: $gorunum) { ForEach(Gorunum.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
            }
            Section {
                Toggle("Her gün kendiliğinden yenile", isOn: $gunlukAcik)
                DatePicker("Saat", selection: $saat, displayedComponents: .hourAndMinute).disabled(!gunlukAcik)
                if let hata { Text(hata).foregroundStyle(.red) }
            } header: { Text("Günlük yenileme") } footer: {
                Text("Uygulama kapalıyken de çalışır. Mac o saatte uykudaysa uyanınca yenilenir. Kapalıyken haberler yalnız uygulamayı açınca ya da Yenile'ye basınca gelir.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ForEach(Kaynak.Tur.allCases, id: \.self) { t in
                Section {
                    ForEach(Kaynak.hepsi.filter { $0.tur == t }) { k in
                        Toggle(k.ad, isOn: Binding(get: { !kapalilar.contains(k.id) }, set: { a in
                            if a { kapalilar.remove(k.id) } else { kapalilar.insert(k.id) }
                            Kaynak.kapalilar = kapalilar
                            model.kaynaklarDegisti()
                        }))
                    }
                } header: { Text(t.rawValue) } footer: {
                    if t == .sosyal {
                        Text("Yalnız aramayla ilgili gönderiler alınır. Kapatılan kaynağın eski haberleri arşivde kalır.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped).scrollContentBackground(.hidden).background(Renk.zemin)
        .preferredColorScheme(gorunum.sema)
        .frame(width: 460, height: 620)
        .onChange(of: gunlukAcik) { uygula() }
        .onChange(of: saat) { uygula() }
    }

    private func uygula() {
        do { try GunlukGorev.ayarla(acik: gunlukAcik, saat: saat); hata = nil }
        catch { hata = "Günlük yenileme ayarlanamadı: \(error.localizedDescription)" }
    }
}
