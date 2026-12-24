import SwiftUI

func kopyala(_ s: String) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(s, forType: .string)
}

/// Bir haber satırının ortak davranışı: seçme, açma, sağ tık menüsü.
private struct HaberDavranisi: ViewModifier {
    @Environment(AkisModeli.self) private var model
    let haber: Haber
    func body(content: Content) -> some View {
        content
            .modifier(SatirZemini(secili: model.seciliID == haber.id, sec: { model.seciliID = haber.id }, ac: { model.tarayicidaAc(haber) }))
            .contextMenu {
                Button("Tarayıcıda aç") { model.tarayicidaAc(haber) }
                Button("Linki kopyala") { kopyala(haber.link) }
            }
            .id(haber.id)
    }
}

struct HaberListesi<Icerik: View>: View {
    @Environment(AkisModeli.self) private var model
    let haberler: [Haber]
    @ViewBuilder let icerik: Icerik
    var body: some View {
        @Bindable var model = model
        SecimListesi(sira: haberler.map(\.id), secili: $model.seciliID, ac: { id in haberler.first { $0.id == id }.map(model.tarayicidaAc) }) { icerik }
    }
}

/// Solda saat, sıra ya da gün; sağda başlık ve kaynak.
struct HaberSatiri: View {
    enum Sol { case saat, sira(Int), tarih }
    let haber: Haber
    var sol: Sol = .saat
    var kaynakSayisi = 1
    var neden: String? = nil
    var manset = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            solYazi.frame(width: 44, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                Text(haber.gorunenBaslik)
                    .font(.system(size: manset ? 18 : 14, weight: haber.okundu ? .regular : manset ? .bold : .semibold))
                    .foregroundStyle(haber.okundu ? Renk.ikincil : Renk.metin)
                    .lineSpacing(manset ? 2 : 1).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                if manset, !haber.gorunenOzet.isEmpty {
                    Text(haber.gorunenOzet).font(.system(size: 13)).lineSpacing(3).foregroundStyle(Renk.ikincil).lineLimit(3)
                }
                if let neden { Text(neden).font(.system(size: 12, weight: .medium)).foregroundStyle(Renk.vurgu) }
                HStack(spacing: 5) {
                    if haber.kaynak.resmi {
                        Image(systemName: "checkmark.seal.fill").imageScale(.small).foregroundStyle(Renk.vurgu).help("Resmî kaynak").accessibilityLabel("Resmî kaynak")
                    }
                    Text(haber.kaynak.ad + (kaynakSayisi > 1 ? " ve \(kaynakSayisi - 1) kaynak daha" : "")).lineLimit(1)
                }
                .font(.system(size: 12)).foregroundStyle(Renk.ikincil)
            }
        }
        .modifier(HaberDavranisi(haber: haber))
    }

    @ViewBuilder private var solYazi: some View {
        switch sol {
        case .saat: Text(haber.saatiVar ? TarihYazi.saat(haber.tarih) : "").font(.system(size: 12)).monospacedDigit().foregroundStyle(Renk.ikincil)
        case .tarih: Text(TarihYazi.gunKisa(haber.tarih)).font(.system(size: 12)).monospacedDigit().foregroundStyle(Renk.ikincil)
        case .sira(let n): Text("\(n)").font(.system(size: 26, weight: .bold)).monospacedDigit().foregroundStyle(Renk.vurgu)
        }
    }
}

struct GunlukListe: View {
    @Environment(AkisModeli.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            SutunBasligi(ad: "Günlük akış", alt: altYazi)
            if model.gunluk.isEmpty {
                BosEkran(baslik: model.yenileniyor ? "Haberler getiriliyor" : "Henüz haber yok",
                         yazi: model.internetYok ? "İnternete bağlanınca Yenile'ye bas." : "İlk seferde birkaç dakika sürebilir.") {
                    if !model.yenileniyor { Button("Yenile") { model.yenile() }.buttonStyle(AnaDugme()) }
                }
            } else {
                HaberListesi(haberler: model.gunluk.flatMap(\.gruplar).map(\.ana)) {
                    if bugunSayisi == 0 {
                        GunBasligi(ad: "Bugün")
                        Text("Bugün henüz yeni haber yok.").font(.system(size: 13)).foregroundStyle(Renk.ikincil).padding(.horizontal, 12).padding(.vertical, 8)
                    }
                    ForEach(model.gunluk, id: \.gun) { g in
                        GunBasligi(ad: TarihYazi.gun(g.gun), sayi: g.gruplar.count)
                        let manset = model.manset(g.gun)
                        ForEach(g.gruplar) { HaberSatiri(haber: $0.ana, kaynakSayisi: $0.kaynakSayisi, manset: $0.id == manset) }
                    }
                }
            }
        }
    }
    private var bugunSayisi: Int { model.gunluk.first.map { Calendar.current.isDateInToday($0.gun) ? $0.gruplar.count : 0 } ?? 0 }
    private var altYazi: String { TarihYazi.uzun(Date()) + (bugunSayisi > 0 ? ", \(bugunSayisi) haber" : "") }
}

struct HaftaListesi: View {
    @Environment(AkisModeli.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            SutunBasligi(ad: "Haftanın önemlileri", alt: aralik) {
                HStack(spacing: 6) {
                    Button { model.haftaGeri += 1 } label: { Image(systemName: "chevron.left") }.disabled(model.haftaGeri >= 15)
                        .help("Önceki hafta").accessibilityLabel("Önceki hafta")
                    Button { model.haftaGeri -= 1 } label: { Image(systemName: "chevron.right") }.disabled(model.haftaGeri == 0)
                        .help("Sonraki hafta").accessibilityLabel("Sonraki hafta")
                }
                .buttonStyle(YanDugme())
            }
            if model.onemliler.isEmpty {
                BosEkran(baslik: "Öne çıkan haber yok", yazi: "Bu hafta için kayıtlı önemli haber bulunmuyor.")
            } else {
                HaberListesi(haberler: model.onemliler.map(\.grup.ana)) {
                    ForEach(Array(model.onemliler.enumerated()), id: \.element.id) { i, o in
                        HaberSatiri(haber: o.grup.ana, sol: .sira(i + 1), kaynakSayisi: o.grup.kaynakSayisi, neden: o.neden, manset: i == 0)
                    }
                }
            }
        }
    }
    private var aralik: String {
        let h = model.haftaAraligi, son = Calendar.current.date(byAdding: .day, value: -1, to: h.son)!
        return "\(TarihYazi.gunAy(h.bas)) – \(TarihYazi.gunAy(son))"
    }
}

/// SEO'cuların kendi yazdıkları; haber değil görüş olduğu için günlük akışa karışmaz.
struct KisilerListesi: View {
    @Environment(AkisModeli.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            SutunBasligi(ad: "SEO'cular", alt: "Son 30 günde Bluesky'de yazdıkları")
            if model.kisiler.isEmpty {
                BosEkran(baslik: "Henüz gönderi yok", yazi: "Yenile'ye basınca SEO'cuların yazdıkları gelir.")
            } else {
                HaberListesi(haberler: model.kisiler.flatMap(\.haberler)) {
                    ForEach(model.kisiler, id: \.gun) { g in
                        GunBasligi(ad: TarihYazi.gun(g.gun), sayi: g.haberler.count)
                        ForEach(g.haberler) { GonderiSatiri(haber: $0) }
                    }
                }
            }
        }
    }
}

private struct GonderiSatiri: View {
    let haber: Haber
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(TarihYazi.saat(haber.tarih)).font(.system(size: 12)).monospacedDigit().foregroundStyle(Renk.ikincil).frame(width: 44, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                Text(haber.kaynak.ad).font(.system(size: 14, weight: .semibold)).foregroundStyle(Renk.metin)
                Text(haber.gorunenBaslik).font(.system(size: 13)).lineSpacing(3)
                    .foregroundStyle(haber.okundu ? Renk.ikincil : Renk.metin)
                    .lineLimit(5).fixedSize(horizontal: false, vertical: true)
            }
        }
        .modifier(HaberDavranisi(haber: haber))
    }
}

struct ArsivListesi: View {
    @Environment(AkisModeli.self) private var model
    @FocusState private var aramada: Bool

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            SutunBasligi(ad: "Arşiv", alt: "\(model.arsiv.count) haber")
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Renk.ikincil)
                    TextField("Haberlerde ara", text: $model.arama).textFieldStyle(.plain).font(.system(size: 14)).focused($aramada)
                    if !model.arama.isEmpty {
                        Button { model.arama = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .buttonStyle(.plain).foregroundStyle(Renk.ikincil).accessibilityLabel("Aramayı temizle")
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 9)
                .background(Renk.yuzey, in: .rect(cornerRadius: 10))
                .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(aramada ? Renk.vurgu : Renk.cizgi) }
                HStack(spacing: 10) {
                    Picker("Kaynak", selection: $model.arsivKaynak) {
                        Text("Bütün kaynaklar").tag(String?.none)
                        ForEach(Kaynak.Tur.allCases, id: \.self) { t in
                            Section(t.rawValue) { ForEach(Kaynak.hepsi.filter { $0.tur == t }) { Text($0.ad).tag(String?.some($0.id)) } }
                        }
                    }
                    Picker("Tarih", selection: $model.aralik) { ForEach(TarihAraligi.allCases) { Text($0.rawValue).tag($0) } }
                }
                .labelsHidden().fixedSize(horizontal: false, vertical: true)
                if model.aralik == .ozel {
                    HStack {
                        DatePicker("İlk gün", selection: $model.ilkGun, in: ...Date(), displayedComponents: .date)
                        Text("–").foregroundStyle(Renk.ikincil)
                        DatePicker("Son gün", selection: $model.sonGun, in: ...Date(), displayedComponents: .date)
                    }
                    .labelsHidden()
                }
            }
            .padding(.horizontal, 24).padding(.bottom, 10)
            if model.arsiv.isEmpty {
                BosEkran(baslik: "Haber bulunamadı", yazi: "Başka bir kelime, kaynak ya da tarih dene.")
            } else {
                HaberListesi(haberler: model.arsiv) { ForEach(model.arsiv) { HaberSatiri(haber: $0, sol: .tarih) } }
            }
        }
    }
}
