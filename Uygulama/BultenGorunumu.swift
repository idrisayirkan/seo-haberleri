import SwiftUI

/// Orta sütun: seçili bültenin sayıları.
struct BultenListesi: View {
    @Environment(AkisModeli.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            SutunBasligi(ad: "Bültenler", alt: altYazi)
            Picker("Bülten", selection: $model.bultenKaynagi) {
                ForEach(AkisModeli.bultenKaynaklari) { Text($0.ad).tag($0.id) }
            }
            .labelsHidden().frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 24).padding(.bottom, 6)
            if bos {
                BosEkran(baslik: "Henüz sayı yok", yazi: "Eski sayılar arka planda iniyor. Biraz sonra burada görünür.")
            } else if model.bultenKaynagi == Seofomo.kaynakID {
                SecimListesi(sira: model.sayilar.map(\.id), secili: $model.seciliSayi) {
                    ForEach(yillar(model.sayilar, \.tarih), id: \.yil) { y in
                        GunBasligi(ad: String(y.yil), sayi: y.ogeler.count)
                        ForEach(y.ogeler) { s in
                            HStack(alignment: .firstTextBaseline) {
                                Text(TarihYazi.gunAy(s.tarih)).font(.system(size: 14, weight: .semibold)).foregroundStyle(Renk.metin)
                                Spacer()
                                Text("\(s.maddeSayisi) haber").font(.system(size: 12)).monospacedDigit().foregroundStyle(Renk.ikincil)
                            }
                            .modifier(SatirZemini(secili: model.seciliSayi == s.id, sec: { model.seciliSayi = s.id }))
                            .id(s.id)
                        }
                    }
                }
            } else {
                HaberListesi(haberler: model.bultenYazilari) {
                    ForEach(yillar(model.bultenYazilari, \.tarih), id: \.yil) { y in
                        GunBasligi(ad: String(y.yil), sayi: y.ogeler.count)
                        ForEach(y.ogeler) { HaberSatiri(haber: $0, sol: .tarih) }
                    }
                }
            }
        }
    }
    private var bos: Bool { model.bultenKaynagi == Seofomo.kaynakID ? model.sayilar.isEmpty : model.bultenYazilari.isEmpty }
    private var altYazi: String {
        let n = model.bultenKaynagi == Seofomo.kaynakID ? model.sayilar.count : model.bultenYazilari.count
        return "\(n) sayı"
    }
    private func yillar<T>(_ l: [T], _ t: KeyPath<T, Date>) -> [(yil: Int, ogeler: [T])] {
        Dictionary(grouping: l) { Calendar.current.component(.year, from: $0[keyPath: t]) }.map { ($0.key, $0.value) }.sorted { $0.0 > $1.0 }
    }
}

/// Sağ sütun: bir SEOFOMO sayısı, bölümlere ayrılmış.
struct SayiGorunumu: View {
    @Environment(AkisModeli.self) private var model

    var body: some View {
        if let s = model.sayilar.first(where: { $0.id == model.seciliSayi }) {
            let maddeler = model.sayiMaddeleri(s.id)
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("SEOFOMO, Aleyda Solis").font(.system(size: 13, weight: .semibold)).foregroundStyle(Renk.vurgu)
                        Text(TarihYazi.uzun(s.tarih)).font(.system(size: 26, weight: .bold))
                        if let u = URL(string: s.link) {
                            Button("Bülteni sitesinde aç") { NSWorkspace.shared.open(u) }.buttonStyle(AnaDugme()).padding(.top, 4)
                        }
                    }
                    ForEach(Seofomo.Bolum.allCases, id: \.self) { b in
                        let l = maddeler.filter { $0.bolum == b.rawValue }
                        if !l.isEmpty {
                            VStack(alignment: .leading, spacing: 18) {
                                Rectangle().fill(Renk.cizgi).frame(height: 1)
                                Text(b.rawValue).font(.system(size: 20, weight: .bold))
                                ForEach(l) { h in
                                    VStack(alignment: .leading, spacing: 5) {
                                        Button { model.tarayicidaAc(h) } label: {
                                            Text(h.gorunenBaslik).font(.system(size: 15, weight: .semibold)).multilineTextAlignment(.leading).contentShape(.rect)
                                        }
                                        .buttonStyle(.plain).pointerStyle(.link).help(h.baslik)
                                        if !h.gorunenOzet.isEmpty { Text(h.gorunenOzet).font(.system(size: 14)).lineSpacing(4) }
                                        Text(h.adres?.host()?.replacingOccurrences(of: "www.", with: "") ?? "").font(.system(size: 12)).foregroundStyle(Renk.ikincil)
                                    }
                                }
                            }
                        }
                    }
                }
                .foregroundStyle(Renk.metin).textSelection(.enabled)
                .frame(maxWidth: 640, alignment: .leading)
                .padding(.horizontal, 32).padding(.top, 8).padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(s.id)
        } else {
            BosEkran(baslik: "Bir sayı seç", yazi: "Haberler, rehberler ve araçlar burada açılır.")
        }
    }
}
