import SwiftUI

/// Sütunun başındaki büyük başlık.
struct SutunBasligi<Sag: View>: View {
    let ad: String
    var alt: String? = nil
    @ViewBuilder var sag: Sag

    var body: some View {
        HStack(alignment: .lastTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text(ad).font(.system(size: 24, weight: .bold)).foregroundStyle(Renk.metin)
                if let alt { Text(alt).font(.system(size: 13)).foregroundStyle(Renk.ikincil) }
            }
            Spacer(minLength: 8)
            sag
        }
        .padding(.horizontal, 24).padding(.top, 4).padding(.bottom, 14)
    }
}
extension SutunBasligi where Sag == EmptyView {
    init(ad: String, alt: String? = nil) { self.init(ad: ad, alt: alt) { EmptyView() } }
}

struct GunBasligi: View {
    let ad: String
    var sayi: Int? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(ad).font(.system(size: 13, weight: .bold)).foregroundStyle(Renk.vurgu)
            Spacer()
            if let sayi { Text("\(sayi)").font(.system(size: 12)).monospacedDigit().foregroundStyle(Renk.ikincil) }
        }
        .padding(.horizontal, 12).padding(.top, 20).padding(.bottom, 6)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Seçilebilir satır listesi: tık seçer, çift tık ya da Return açar, ok tuşları gezer.
struct SecimListesi<Kimlik: Hashable, Icerik: View>: View {
    let sira: [Kimlik]
    @Binding var secili: Kimlik?
    var ac: (Kimlik) -> Void = { _ in }
    @ViewBuilder let icerik: Icerik
    @FocusState private var odak: Bool

    var body: some View {
        ScrollViewReader { kaydir in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) { icerik }
                    .padding(.horizontal, 12).padding(.bottom, 24)
            }
            .focusable().focusEffectDisabled().focused($odak)
            .onMoveCommand { yon in
                let i = secili.flatMap { sira.firstIndex(of: $0) }
                let yeni = switch yon { case .down: i.map { $0 + 1 } ?? 0; case .up: (i ?? 1) - 1; default: -1 }
                if sira.indices.contains(yeni) { secili = sira[yeni]; kaydir.scrollTo(sira[yeni]) }
            }
            .onKeyPress(.return) { if let s = secili { ac(s); return .handled }; return .ignored }
            .onChange(of: secili, initial: true) { _, y in
                // Widget'tan gelindiğinde liste daha kurulmamış olabilir.
                if let y, !odak { Task { try? await Task.sleep(for: .milliseconds(120)); kaydir.scrollTo(y) } }
            }
            .environment(\.satirSecildi) { odak = true }
        }
    }
}

extension EnvironmentValues { @Entry var satirSecildi: () -> Void = {} }

/// Satırın seçili ve üzerine gelinmiş hâlleri.
struct SatirZemini: ViewModifier {
    @Environment(\.satirSecildi) private var satirSecildi
    @State private var ustunde = false
    let secili: Bool
    let sec: () -> Void
    var ac: () -> Void = {}

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 12).padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(secili ? Renk.secili : ustunde ? Renk.kenar : .clear, in: .rect(cornerRadius: 10))
            .contentShape(.rect)
            .onHover { ustunde = $0 }
            .simultaneousGesture(TapGesture(count: 2).onEnded(ac))
            .simultaneousGesture(TapGesture().onEnded { satirSecildi(); sec() })
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(secili ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { sec() }
    }
}

struct AnaDugme: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(Renk.dolgu.opacity(c.isPressed ? 0.8 : 1), in: .rect(cornerRadius: 8))
    }
}
struct YanDugme: ButtonStyle {
    @Environment(\.isEnabled) private var acik
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size: 13, weight: .medium)).foregroundStyle(acik ? Renk.metin : Renk.ikincil)
            .padding(.horizontal, 14).padding(.vertical, 7.5)
            .background(c.isPressed ? Renk.kenar : Renk.yuzey, in: .rect(cornerRadius: 8))
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Renk.cizgi) }
    }
}

/// Boş ekran yazısı.
struct BosEkran<Alt: View>: View {
    let baslik: String
    let yazi: String
    @ViewBuilder var alt: Alt
    var body: some View {
        VStack(spacing: 8) {
            Text(baslik).font(.system(size: 17, weight: .semibold)).foregroundStyle(Renk.metin)
            Text(yazi).font(.system(size: 13)).foregroundStyle(Renk.ikincil).multilineTextAlignment(.center).frame(maxWidth: 300)
            alt.padding(.top, 8)
        }
        .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
extension BosEkran where Alt == EmptyView {
    init(baslik: String, yazi: String) { self.init(baslik: baslik, yazi: yazi) { EmptyView() } }
}
