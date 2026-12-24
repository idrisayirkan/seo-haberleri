import SwiftUI

/// Orta sütun: özeti okunabilecek günler.
struct OzetGunleri: View {
    @Environment(AkisModeli.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            SutunBasligi(ad: "Günün özeti")
            SecimListesi(sira: model.ozetGunleri, secili: Binding(get: { model.seciliOzetGunu }, set: { model.ozetGunu = $0 })) {
                ForEach(model.ozetGunleri, id: \.self) { g in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(TarihYazi.gun(g)).font(.system(size: 14, weight: .semibold)).foregroundStyle(Renk.metin)
                        Text(altYazi(g)).font(.system(size: 12)).foregroundStyle(Renk.ikincil).lineLimit(2)
                    }
                    .modifier(SatirZemini(secili: model.seciliOzetGunu == g, sec: { model.ozetGunu = g }))
                    .id(g)
                }
            }
        }
    }
    private func altYazi(_ g: Date) -> String {
        guard let o = model.gunOzetleri[g] else { return model.ozetleniyor == g ? "Özet çıkarılıyor" : "Özet çıkarılmadı" }
        return o.maddeler.first.flatMap { model.haber($0.id)?.gorunenBaslik } ?? "\(o.haberSayisi) haber"
    }
}

/// Sağ sütun: seçili günün ayrıntılı özeti.
struct GunOzetiGorunumu: View {
    @Environment(AkisModeli.self) private var model

    var body: some View {
        if let gun = model.seciliOzetGunu {
            if let o = model.gunOzetleri[gun] {
                ScrollView { icerik(o).frame(maxWidth: 640, alignment: .leading).padding(.horizontal, 32).padding(.top, 8).padding(.bottom, 32).frame(maxWidth: .infinity, alignment: .leading) }
                    .id(gun)
            } else if model.ozetleniyor != nil {
                VStack(spacing: 12) { ProgressView(); Text("Haberler okunuyor ve özetleniyor.\nBir dakika kadar sürer.").multilineTextAlignment(.center).foregroundStyle(Renk.ikincil) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                BosEkran(baslik: "\(TarihYazi.gun(gun)) için özet yok",
                         yazi: Ozetleyici.kullanilabilir ? "Özet Mac'inde, ücretsiz çıkarılır. Bir dakika kadar sürer."
                            : "Özet için Apple Intelligence açık olmalı: Sistem Ayarları › Apple Intelligence ve Siri.") {
                    if Ozetleyici.kullanilabilir { Button("Özeti çıkar") { model.ozetCikar(gun) }.buttonStyle(AnaDugme()) }
                }
            }
        } else {
            BosEkran(baslik: "Henüz haber yok", yazi: "Yenile'ye basınca haberler ve özet gelir.")
        }
    }

    private func icerik(_ o: GunOzeti) -> some View {
        VStack(alignment: .leading, spacing: 32) {
            VStack(alignment: .leading, spacing: 10) {
                Text(TarihYazi.uzun(o.gun)).font(.system(size: 28, weight: .bold))
                if !o.genel.isEmpty { Text(o.genel).font(.system(size: 16)).lineSpacing(6) }
            }
            if !o.maddeler.isEmpty {
                bolum("Öne çıkanlar") {
                    ForEach(Array(o.maddeler.enumerated()), id: \.element.id) { i, m in
                        if let h = model.haber(m.id) {
                            HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Text("\(i + 1)").font(.system(size: 20, weight: .bold)).monospacedDigit().foregroundStyle(Renk.vurgu).frame(width: 18, alignment: .leading)
                            VStack(alignment: .leading, spacing: 6) {
                                Text(h.gorunenBaslik).font(.system(size: 16, weight: .semibold))
                                if !m.nedenler.isEmpty { Text(m.nedenler.joined(separator: " · ")).font(.system(size: 12, weight: .medium)).foregroundStyle(Renk.vurgu) }
                                Text(m.metin).font(.system(size: 14)).lineSpacing(5)
                                baglanti(h, m.sayfaOkundu ? h.kaynak.ad : "\(h.kaynak.ad) (yalnız kısa açıklamasından)")
                            }
                            }
                            .padding(.bottom, 16)
                        }
                    }
                }
            }
            if !o.kisiler.isEmpty {
                bolum("SEO'cular ne konuştu") {
                    ForEach(o.kisiler) { k in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(Kaynak.bul(k.kaynakID).ad).font(.system(size: 14, weight: .semibold))
                            Text(k.metin).font(.system(size: 14)).lineSpacing(4)
                            HStack(spacing: 12) {
                                ForEach(Array(k.gonderiler.enumerated()), id: \.element) { i, id in
                                    if let h = model.haber(id) { baglanti(h, k.gonderiler.count == 1 ? "Gönderi" : "Gönderi \(i + 1)") }
                                }
                            }
                        }
                        .padding(.bottom, 8)
                    }
                }
            }
            if !o.digerleri.isEmpty {
                bolum("Günün diğer başlıkları") {
                    ForEach(o.digerleri, id: \.self) { id in
                        if let h = model.haber(id) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(h.gorunenBaslik).font(.system(size: 13))
                                baglanti(h, h.kaynak.ad)
                            }
                            .padding(.bottom, 2)
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Rectangle().fill(Renk.cizgi).frame(height: 1).padding(.bottom, 8)
                Text("Bu özeti Mac'in yapay zekâsı çıkardı; yanlış olabilir. Önemli bir karar vermeden önce kaynağı aç. Son güncelleme: \(TarihYazi.kisa(o.uretim)).")
                    .font(.system(size: 12)).foregroundStyle(Renk.ikincil)
                Button(model.ozetleniyor == nil ? "Özeti yeniden çıkar" : "Özet çıkarılıyor") { model.ozetCikar(o.gun) }.buttonStyle(YanDugme()).disabled(model.ozetleniyor != nil)
            }
        }
        .foregroundStyle(Renk.metin).textSelection(.enabled)
    }

    private func baglanti(_ h: Haber, _ ad: String) -> some View {
        Button { model.tarayicidaAc(h) } label: { Text(ad).font(.system(size: 12)).underline().foregroundStyle(Renk.ikincil) }
            .buttonStyle(.plain).pointerStyle(.link).help(h.link)
    }

    private func bolum(_ ad: String, @ViewBuilder _ icerik: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Rectangle().fill(Renk.cizgi).frame(height: 1).padding(.bottom, 14)
            Text(ad).font(.system(size: 20, weight: .bold)).padding(.bottom, 6)
            icerik()
        }
    }
}
