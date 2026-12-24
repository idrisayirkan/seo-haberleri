import OSLog
import SwiftUI
import WidgetKit

@main
struct SEOHaberleriWidgetlari: WidgetBundle {
    var body: some Widget { GunlukWidget(); HaftaWidget(); OzetWidget() }
}

struct Kayit: TimelineEntry { let date: Date; let ozet: WidgetOzeti? }

struct Saglayici: TimelineProvider {
    func placeholder(in c: Context) -> Kayit { Kayit(date: .now, ozet: nil) }
    func getSnapshot(in c: Context, completion: @escaping (Kayit) -> Void) { completion(Kayit(date: .now, ozet: .oku())) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Kayit>) -> Void) {
        // Gece yarısında "bugün" değiştiği için liste yeniden çizilir.
        let o = WidgetOzeti.oku(), simdi = Date()
        Logger(subsystem: "com.tuli.seohaberleri.widget", category: "liste")
            .notice("liste çizildi: \(o?.gunluk.count ?? -1) günlük, \(o?.hafta.count ?? -1) haftalık")
        let yarin = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: simdi))!
        completion(Timeline(entries: [Kayit(date: simdi, ozet: o), Kayit(date: yarin, ozet: o)], policy: .after(yarin.addingTimeInterval(60))))
    }
}

struct GunlukWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "gunluk", provider: Saglayici()) { GunlukGorunum(k: $0).cerceve("gunluk") }
            .configurationDisplayName("Bugünün başlıkları")
            .description("Günün öne çıkan haberi ve son başlıklar.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
            .contentMarginsDisabled()
    }
}
struct HaftaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "hafta", provider: Saglayici()) { HaftaGorunum(k: $0).cerceve("hafta") }
            .configurationDisplayName("Haftanın önemlileri")
            .description("Son 7 günün en önemli SEO haberleri.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
            .contentMarginsDisabled()
    }
}
struct OzetWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ozet", provider: Saglayici()) { OzetGorunum(k: $0).cerceve("ozet") }
            .configurationDisplayName("Günün özeti")
            .description("Günün SEO özetinin giriş paragrafı.")
            .supportedFamilies([.systemMedium, .systemLarge])
            .contentMarginsDisabled()
    }
}

// MARK: Ortak parçalar

private extension View {
    func cerceve(_ hedef: String) -> some View {
        padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .widgetURL(URL(string: "seohaberleri://\(hedef)")!)
            .containerBackground(Renk.zemin, for: .widget)
    }
}

private struct Baslik: View {
    let ad: String
    var sag: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(ad).font(.system(size: 12, weight: .bold)).foregroundStyle(Renk.vurgu).widgetAccentable()
            Spacer(minLength: 4)
            if let sag { Text(sag).font(.system(size: 11)).foregroundStyle(Renk.ikincil) }
        }
        .lineLimit(1)
    }
}

private struct Bos: View {
    let yazi: String
    var body: some View { Text(yazi).font(.system(size: 13)).foregroundStyle(Renk.ikincil).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center).multilineTextAlignment(.center) }
}

/// Küçük widget tek bir yere gider; diğerlerinde her haber kendi sayfasını açar.
private struct Bag<V: View>: View {
    @Environment(\.widgetFamily) private var boy
    let adres: URL
    @ViewBuilder let icerik: V
    var body: some View { if boy == .systemSmall { icerik } else { Link(destination: adres) { icerik } } }
}

private enum Bicim {
    static let tr = Locale(identifier: "tr_TR")
    static func gun(_ d: Date) -> String { d.formatted(.dateTime.day().month(.wide).locale(tr)) }
    /// Bugünse saat, değilse "Dün" ya da gün.
    static func zaman(_ d: Date, _ simdi: Date) -> String {
        let t = Calendar.current
        if t.isDate(d, inSameDayAs: simdi) { return Int(d.timeIntervalSince1970) % 86_400 == 0 ? "Bugün" : d.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(tr)) }
        if t.isDate(d, inSameDayAs: simdi.addingTimeInterval(-86_400)) { return "Dün" }
        return d.formatted(.dateTime.day().month(.abbreviated).locale(tr))
    }
}

// MARK: Bugün

struct GunlukGorunum: View {
    @Environment(\.widgetFamily) private var boy
    let k: Kayit

    var body: some View {
        let hepsi = k.ozet?.gunluk ?? []
        let bugun = hepsi.filter { Calendar.current.isDate($0.tarih, inSameDayAs: k.date) }
        if let bas = bugun.first(where: { $0.id == k.ozet?.manset }) ?? hepsi.first {
            let kalan = hepsi.filter { $0.id != bas.id }
            VStack(alignment: .leading, spacing: 0) {
                Baslik(ad: boy == .systemSmall ? "SEO gündemi" : "SEO gündemi, \(Bicim.gun(k.date))", sag: bugun.isEmpty ? nil : boy == .systemSmall ? "\(bugun.count)" : "\(bugun.count) yeni")
                switch boy {
                case .systemSmall:
                    Spacer(minLength: 6)
                    Text(bas.baslik).font(.system(size: 15, weight: .bold)).foregroundStyle(Renk.metin).lineLimit(5).minimumScaleFactor(0.85)
                    Spacer(minLength: 4)
                    Text(bas.alt).font(.system(size: 11)).foregroundStyle(Renk.ikincil).lineLimit(1)
                case .systemMedium:
                    HStack(alignment: .top, spacing: 14) {
                        Bag(adres: bas.adres) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(bas.baslik).font(.system(size: 15, weight: .bold)).foregroundStyle(Renk.metin).lineLimit(5).minimumScaleFactor(0.85)
                                Spacer(minLength: 0)
                                Text(bas.alt).font(.system(size: 11)).foregroundStyle(Renk.ikincil).lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        }
                        Rectangle().fill(Renk.cizgi).frame(width: 1)
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(kalan.prefix(3).enumerated()), id: \.element.id) { i, s in
                                if i > 0 { Spacer(minLength: 4) }
                                Bag(adres: s.adres) { Text(s.baslik).font(.system(size: 12, weight: .medium)).foregroundStyle(Renk.metin).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading) }
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.top, 9)
                default:
                    Bag(adres: bas.adres) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(bas.baslik).font(.system(size: 18, weight: .bold)).foregroundStyle(Renk.metin).lineLimit(3)
                            if let o = bas.ozet, !o.isEmpty { Text(o).font(.system(size: 12)).lineSpacing(2).foregroundStyle(Renk.ikincil).lineLimit(2) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.top, 8)
                    ForEach(kalan.prefix(5)) { s in
                        Spacer(minLength: 5)
                        Rectangle().fill(Renk.cizgi).frame(height: 1)
                        Spacer(minLength: 5)
                        Bag(adres: s.adres) {
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text(Bicim.zaman(s.tarih, k.date)).font(.system(size: 11)).monospacedDigit().foregroundStyle(Renk.ikincil).frame(width: 36, alignment: .leading)
                                Text(s.baslik).font(.system(size: 12.5, weight: .medium)).foregroundStyle(Renk.metin).lineLimit(2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
            .multilineTextAlignment(.leading)
        } else { Bos(yazi: "Haberler için uygulamayı aç") }
    }
}

// MARK: Hafta

struct HaftaGorunum: View {
    @Environment(\.widgetFamily) private var boy
    let k: Kayit

    var body: some View {
        let sinir = Calendar.current.date(byAdding: .day, value: -6, to: Calendar.current.startOfDay(for: k.date))!
        let l = (k.ozet?.hafta ?? []).filter { $0.tarih >= sinir }
        if let ilk = l.first {
            VStack(alignment: .leading, spacing: 0) {
                Baslik(ad: boy == .systemSmall ? "Haftanın haberi" : "Haftanın önemlileri", sag: boy == .systemSmall ? nil : "\(Bicim.gun(sinir)) – \(Bicim.gun(k.date))")
                if boy == .systemSmall {
                    Spacer(minLength: 6)
                    Text(ilk.baslik).font(.system(size: 15, weight: .bold)).foregroundStyle(Renk.metin).lineLimit(5).minimumScaleFactor(0.85)
                    Spacer(minLength: 4)
                    Text(ilk.alt).font(.system(size: 11)).foregroundStyle(Renk.ikincil).lineLimit(2)
                } else {
                    ForEach(Array(l.prefix(boy == .systemMedium ? 3 : 6).enumerated()), id: \.element.id) { i, s in
                        Spacer(minLength: 6)
                        Bag(adres: s.adres) {
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text("\(i + 1)").font(.system(size: 16, weight: .bold)).monospacedDigit().foregroundStyle(Renk.vurgu).frame(width: 14, alignment: .leading)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.baslik).font(.system(size: 13, weight: .semibold)).foregroundStyle(Renk.metin).lineLimit(2)
                                    if boy == .systemLarge { Text(s.alt).font(.system(size: 11)).foregroundStyle(Renk.ikincil).lineLimit(1) }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            .multilineTextAlignment(.leading)
        } else { Bos(yazi: "Bu hafta öne çıkan haber yok") }
    }
}

// MARK: Özet

struct OzetGorunum: View {
    @Environment(\.widgetFamily) private var boy
    let k: Kayit

    var body: some View {
        if let m = k.ozet?.ozetMetni, let g = k.ozet?.ozetGunu {
            VStack(alignment: .leading, spacing: 8) {
                Baslik(ad: "Günün özeti", sag: Bicim.gun(g))
                Text(m).font(.system(size: boy == .systemLarge ? 14 : 12.5)).lineSpacing(boy == .systemLarge ? 5 : 2.5).foregroundStyle(Renk.metin)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        } else { Bos(yazi: "Özet için uygulamayı aç") }
    }
}
