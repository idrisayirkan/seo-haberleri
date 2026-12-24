# SEO Haberleri

Mac için yerel çalışan, Türkçe bir SEO haber ve bülten arşivi. Haberleri 50'ye yakın kaynaktan toplar, başlıkları cihaz içinde Türkçeye çevirir, günün özetini çıkarır ve hiçbir şeyi silmeden saklar.

*A native macOS app that collects SEO news and newsletters, translates headlines to Turkish on device, writes a daily brief with Apple's on-device model, and exposes the archive over MCP. The interface is in Turkish.*

## Neler var

- **Günün özeti:** öne çıkan haberler, SEO'cuların konuştukları, kaynak linkleri. Apple'ın cihaz içi modeliyle, ücretsiz.
- **Günlük akış ve haftanın önemlileri:** her haberin neden önemli sayıldığı yazılır.
- **Bültenler:** SEOFOMO'nun bütün sayıları bölümlere ayrılmış olarak; ayrıca Substack ve beehiiv bültenlerinin eski sayıları.
- **SEO'cular:** Bluesky'de SEO yazan kişilerin herkese açık gönderileri.
- **Arşiv:** kelime, kaynak ve tarihle arama. Türkçe harf farkı gözetilmez.
- **Widget'lar:** SEO gündemi, haftanın önemlileri, günün özeti.
- **MCP sunucusu:** Claude gibi araçlar arşivi okuyabilir.

## Gerekenler

- Apple silikonlu Mac, macOS 26.4 ya da yenisi, Xcode
- Çeviri için: Sistem Ayarları › Genel › Dil ve Bölge › Çeviri Dilleri bölümünden İngilizce ve Türkçe
- Günün özeti için: Apple Intelligence açık olmalı

## Kurulum

```bash
./kur.sh
```

Derler ve `~/Applications` içine koyar. Apple geliştirici hesabı gerekmez (yerel imza). İlk açılışta eski bülten sayıları yavaşça iner; uzun arşiv çevirisi yalnız Mac prizdeyken yapılır ve kaldığı yerden sürer.

## MCP

```bash
claude mcp add -s user seo-haberleri -- "$HOME/Applications/SEO Haberleri.app/Contents/MacOS/SEO Haberleri" --mcp
```

Araçlar: `haber_ara`, `gunun_ozeti`, `haftanin_onemlileri`, `bulten_sayilari`, `bulten_sayisi`, `kaynaklar`. Hepsi salt okunur.

## Geliştirme

| Ne | Nerede |
| --- | --- |
| Kaynak ya da kişi ekleme | `Cekirdek/Kaynak.swift`, bir satır |
| Çeviride korunan SEO terimleri | `Cekirdek/Terimler.swift` |
| Önem puanları | `Cekirdek/Onem.swift` |
| Günün özeti | `Cekirdek/GunOzeti.swift` |
| Bülten okuyucuları | `Cekirdek/Seofomo.swift`, `Cekirdek/Gecmis.swift` |
| MCP | `Cekirdek/MCPSunucu.swift` |
| Renkler | `Ortak/Renkler.xcassets` |

```bash
./test.sh            # çekirdeği gerçek beslemelerle dener
./test.sh --ceviri   # çeviri örnekleri
```

Uygulama komut satırından da çalışır: `--yenile` (pencere açmadan yeniler), `--yenile --arsiv` (pildeyken de bütün arşivi çevirir), `--widgetlar`, `--mcp`. Bağlantılar: `seohaberleri://ozet`, `gunluk`, `hafta`, `bulten`, `kisiler`, `arsiv?ara=kelime`, `haber/<id>`, `ayarlar`.

## İçerik hakkında

Uygulama yalnız başlık, kısa açıklama, kaynak ve link saklar; haber metinlerini kopyalamaz. Haberlerin hakları yayımlayanlarındır. Bu depoda haber içeriği yoktur, her şey kullanıcının kendi Mac'ine iner. Bu proje Google, SEOFOMO ya da listelenen yayınlarla bağlantılı değildir.
