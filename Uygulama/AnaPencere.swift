import SwiftUI

enum Gorunum: String, CaseIterable, Identifiable {
    case sistem = "Mac'e uy", acik = "Açık", koyu = "Koyu"
    var id: Self { self }
    var sema: ColorScheme? { switch self { case .sistem: nil; case .acik: .light; case .koyu: .dark } }
}

struct AnaPencere: View {
    @Environment(AkisModeli.self) private var model
    @Environment(\.scenePhase) private var evre
    @Environment(\.openSettings) private var ayarlariAc

    var body: some View {
        NavigationSplitView {
            KenarCubugu()
                .background(Renk.kenar.ignoresSafeArea())
                .navigationSplitViewColumnWidth(min: 210, ideal: 225, max: 260)
        } content: {
            Group {
                switch model.bolum {
                case .ozet: OzetGunleri()
                case .gunluk: GunlukListe()
                case .hafta: HaftaListesi()
                case .bulten: BultenListesi()
                case .kisiler: KisilerListesi()
                case .arsiv: ArsivListesi()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Renk.zemin.ignoresSafeArea())
            .navigationSplitViewColumnWidth(min: model.bolum == .ozet ? 250 : 450, ideal: model.bolum == .ozet ? 300 : 520, max: model.bolum == .ozet ? 350 : 720)
        } detail: {
            Group { if model.bolum == .ozet { GunOzetiGorunumu() } else if model.bolum == .bulten && model.bultenKaynagi == Seofomo.kaynakID { SayiGorunumu() } else { HaberAyrinti() } }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Renk.zemin.ignoresSafeArea())
                .overlay(alignment: .leading) { Rectangle().fill(Renk.cizgi).frame(width: 1).ignoresSafeArea() }
                .navigationSplitViewColumnWidth(min: 320, ideal: 440)
                .toolbar {
                    ToolbarSpacer(.flexible)
                    ToolbarItem(placement: .primaryAction) {
                        Button { model.yenile() } label: { Label("Yenile", systemImage: "arrow.clockwise") }
                            .disabled(model.yenileniyor).help("Yeni haberleri getir (⌘R)")
                    }
                }
        }
        .navigationTitle(model.bolum.ad)
        .toolbar(removing: .title)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .onOpenURL { if $0.host() == "ayarlar" { ayarlariAc() } else { model.ac($0) } }
        .onChange(of: evre, initial: true) { _, yeni in if yeni == .active { model.acildi() } }
    }
}

private struct KenarCubugu: View {
    @Environment(AkisModeli.self) private var model
    @State private var ustunde: Bolum?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("SEO Haberleri").font(.system(size: 17, weight: .bold)).foregroundStyle(Renk.metin)
                .padding(.horizontal, 10).padding(.top, 6).padding(.bottom, 14)
            ForEach(Bolum.allCases) { b in
                let secili = model.bolum == b
                Button { model.bolum = b } label: {
                    HStack(spacing: 10) {
                        Image(systemName: b.simge).font(.system(size: 14)).foregroundStyle(secili ? Renk.vurgu : Renk.ikincil).frame(width: 20)
                        Text(b.ad).font(.system(size: 14, weight: secili ? .semibold : .regular)).foregroundStyle(Renk.metin)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background(secili ? Renk.secili : ustunde == b ? Renk.cizgi.opacity(0.6) : .clear, in: .rect(cornerRadius: 8))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .onHover { ustunde = $0 ? b : nil }
                .accessibilityAddTraits(secili ? .isSelected : [])
            }
            Spacer(minLength: 12)
            DurumCubugu()
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// Kenar çubuğunun altı: son yenileme, çeviri ve bağlantı durumu.
private struct DurumCubugu: View {
    @Environment(AkisModeli.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let h = model.acilisHatasi { Text(h).foregroundStyle(.red) }
            if model.yenileniyor {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text(model.cevrilenKalan > 0 ? "Çevriliyor, \(model.cevrilenKalan) kayıt kaldı" : "Haberler getiriliyor")
                }
            } else if model.ozetleniyor != nil {
                HStack(spacing: 6) { ProgressView().controlSize(.mini); Text("Günün özeti çıkarılıyor") }
            } else if let ad = model.indirilen {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text(model.cevrilenKalan > 0 ? "Arşiv çevriliyor, \(model.cevrilenKalan) kayıt kaldı" : "Bülten arşivi: \(ad)")
                }
            } else if model.cevrilenKalan > 0 {
                HStack(spacing: 6) { ProgressView().controlSize(.mini); Text("Arşiv çevriliyor, \(model.cevrilenKalan) kayıt kaldı") }
            } else if model.internetYok {
                Label("İnternet yok, kayıtlı haberler gösteriliyor", systemImage: "wifi.slash")
            } else if !model.hatalar.isEmpty {
                Label("\(model.hatalar.count) kaynak yanıt vermedi", systemImage: "exclamationmark.triangle")
                    .help(model.hatalar.map { "\(Kaynak.bul($0.key).ad): \($0.value)" }.sorted().joined(separator: "\n"))
            }
            if model.ceviriYok {
                Text("Türkçe çeviri paketi kurulu değil. Sistem Ayarları › Genel › Dil ve Bölge › Çeviri Dilleri bölümünden indirebilirsin.")
            }
            if let s = model.sonYenileme {
                Text("Son yenileme: \(TarihYazi.kisa(s))")
            }
            Text("Arşivde \(model.toplam) haber")
        }
        .font(.system(size: 12)).foregroundStyle(Renk.ikincil)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10).padding(.bottom, 16)
    }
}

enum TarihYazi {
    private static let tr = Locale(identifier: "tr_TR")
    static func gun(_ d: Date) -> String {
        let t = Calendar.current
        if t.isDateInToday(d) { return "Bugün" }
        if t.isDateInYesterday(d) { return "Dün" }
        return d.formatted(.dateTime.day().month(.wide).weekday(.wide).locale(tr))
    }
    static func uzun(_ d: Date) -> String { d.formatted(.dateTime.day().month(.wide).year().weekday(.wide).locale(tr)) }
    static func saat(_ d: Date) -> String { d.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(tr)) }
    static func gunAy(_ d: Date) -> String { d.formatted(.dateTime.day().month(.wide).locale(tr)) }
    static func gunKisa(_ d: Date) -> String { d.formatted(.dateTime.day().month(.abbreviated).locale(tr)) }
    static func kisa(_ d: Date) -> String {
        let t = Calendar.current
        return (t.isDateInToday(d) ? "bugün" : t.isDateInYesterday(d) ? "dün" : gunAy(d)) + " " + saat(d)
    }
    static func tam(_ h: Haber) -> String {
        h.tarih.formatted(.dateTime.day().month(.wide).year().locale(tr)) + (h.saatiVar ? ", " + saat(h.tarih) : "")
    }
}
