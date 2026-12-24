import SwiftUI

struct HaberAyrinti: View {
    @Environment(AkisModeli.self) private var model

    var body: some View {
        if let h = model.secili {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 5) {
                            if h.kaynak.resmi { Image(systemName: "checkmark.seal.fill").imageScale(.small) }
                            Text(h.kaynak.ad).fontWeight(.semibold)
                        }
                        .font(.system(size: 13)).foregroundStyle(Renk.vurgu)
                        Text(h.gorunenBaslik).font(.system(size: h.kaynak.sosyal ? 18 : 26, weight: h.kaynak.sosyal ? .medium : .bold)).lineSpacing(h.kaynak.sosyal ? 5 : 2)
                        Text(TarihYazi.tam(h)).font(.system(size: 13)).foregroundStyle(Renk.ikincil)
                    }
                    if !h.gorunenOzet.isEmpty { Text(h.gorunenOzet).font(.system(size: 15)).lineSpacing(6) }
                    HStack(spacing: 8) {
                        Button(h.kaynak.sosyal ? "Bluesky'de aç" : "Haberi aç") { model.tarayicidaAc(h) }.buttonStyle(AnaDugme())
                        Button("Linki kopyala") { kopyala(h.link) }.buttonStyle(YanDugme())
                        if let u = h.adres { ShareLink(item: u) { Text("Paylaş") }.buttonStyle(YanDugme()) }
                    }
                    if let g = model.seciliGrup {
                        let o = Onem.degerlendir(g)
                        if model.bolum == .hafta, !o.nedenler.isEmpty {
                            bolum("Neden önemli") { ForEach(o.nedenler, id: \.self) { Text($0).font(.system(size: 14)) } }
                        }
                        let digerleri = g.hepsi.filter { $0.id != h.id }
                        if !digerleri.isEmpty {
                            bolum("Aynı konuda") {
                                ForEach(digerleri) { d in
                                    Button { model.tarayicidaAc(d) } label: {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(d.gorunenBaslik).font(.system(size: 14, weight: .medium)).multilineTextAlignment(.leading)
                                            Text(d.kaynak.ad).font(.system(size: 12)).foregroundStyle(Renk.ikincil)
                                        }
                                        .contentShape(.rect)
                                    }
                                    .buttonStyle(.plain).pointerStyle(.link).help(d.link)
                                }
                            }
                        }
                    }
                    if h.baslikTR != nil, h.baslikTR != h.baslik {
                        bolum(h.kaynak.sosyal ? "Özgün metin" : "Özgün başlık") { Text(h.baslik).font(.system(size: 14)).lineSpacing(3) }
                    }
                }
                .foregroundStyle(Renk.metin).textSelection(.enabled)
                .frame(maxWidth: 580, alignment: .leading)
                .padding(.horizontal, 32).padding(.top, 8).padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(h.id)
        } else {
            BosEkran(baslik: "Okumak için bir haber seç", yazi: "Çift tıklayınca haber tarayıcıda açılır.")
        }
    }

    private func bolum(_ ad: String, @ViewBuilder _ icerik: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Rectangle().fill(Renk.cizgi).frame(height: 1).padding(.bottom, 8)
            Text(ad).font(.system(size: 13, weight: .bold)).foregroundStyle(Renk.ikincil)
            icerik()
        }
    }
}
