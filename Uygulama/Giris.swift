import SwiftUI
import WidgetKit

@main
enum Giris {
    static func main() {
        // Günlük görev uygulamayı pencere açmadan böyle çalıştırır.
        if CommandLine.arguments.contains("--yenile") {
            Task.detached {
                guard let vt = try? Veritabani() else { exit(1) }
                let y = Yenileyici(vt: vt)
                let s = await y.indir()
                _ = await y.cevir()
                await Ozetleyici(vt: vt).gerekenleriCikar()
                y.widgetiGuncelle()
                let b = await y.bultenler()
                let cevrildi = await y.cevir(arsivZorla: CommandLine.arguments.contains("--arsiv"))
                y.widgetiGuncelle()
                if !b.isEmpty { print("bülten: \(b)") }
                print("yeni: \(s.yeni), hata: \(s.hatalar), çeviri: \(cevrildi)")
                try? await Task.sleep(for: .seconds(2))   // widget isteğinin iletilmesi için
                exit(0)
            }
            dispatchMain()
        }
        // Claude gibi araçlar arşivi buradan okur.
        if CommandLine.arguments.contains("--mcp") {
            guard let vt = try? Veritabani() else { exit(1) }
            MCPSunucu(vt: vt).calistir()
            exit(0)
        }
        // Tanı: masaüstüne ya da Bildirim Merkezi'ne eklenmiş widget'ları yazar.
        if CommandLine.arguments.contains("--widgetlar") {
            WidgetCenter.shared.reloadAllTimelines()
            WidgetCenter.shared.getCurrentConfigurations { r in
                switch r {
                case .success(let l): print("ekli widget: \(l.count)"); l.forEach { print("-", $0.kind, $0.family) }
                case .failure(let e): print("hata:", e)
                }
                exit(0)
            }
            dispatchMain()
        }
        SEOHaberleriApp.main()
    }
}

struct SEOHaberleriApp: App {
    @State private var model = AkisModeli()
    @AppStorage("gorunum") private var gorunum = Gorunum.sistem

    var body: some Scene {
        Window("SEO Haberleri", id: "ana") {
            AnaPencere()
                .environment(model)
                .environment(\.locale, Locale(identifier: "tr_TR"))
                .frame(minWidth: 980, minHeight: 560)
                .preferredColorScheme(gorunum.sema)
        }
        .defaultSize(width: 1240, height: 800)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Yenile") { model.yenile() }.keyboardShortcut("r").disabled(model.yenileniyor)
            }
            CommandMenu("Git") {
                ForEach(Array(Bolum.allCases.enumerated()), id: \.element) { i, b in
                    Button(b.ad) { model.bolum = b }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)")))
                }
                Divider()
                Button("Haberi tarayıcıda aç") { model.secili.map(model.tarayicidaAc) }
                    .keyboardShortcut("o").disabled(model.secili == nil)
            }
        }
        Settings {
            AyarlarGorunumu().environment(model).environment(\.locale, Locale(identifier: "tr_TR"))
        }
    }
}
