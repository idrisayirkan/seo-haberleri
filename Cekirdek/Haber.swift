import Foundation

/// Veritabanındaki tek bir haber.
struct Haber: Identifiable, Hashable, Sendable {
    let id: Int64
    let kaynakID: String
    let baslik: String        // özgün başlık
    let baslikTR: String?     // çeviri yapılamadıysa nil
    let ozet: String
    let ozetTR: String?
    let link: String
    let tarih: Date
    let okundu: Bool
    var bolum: String? = nil  // yalnız bülten maddelerinde

    var gorunenBaslik: String { baslikTR ?? baslik }
    var gorunenOzet: String { ozetTR ?? ozet }
    var kaynak: Kaynak { Kaynak.bul(kaynakID) }
    /// Yalnız http/https adresleri açılır; beslemeden gelen başka şemalar yok sayılır.
    var adres: URL? {
        guard let u = URL(string: link), ["http", "https"].contains(u.scheme?.lowercased() ?? "") else { return nil }
        return u
    }
    /// Bazı kaynaklar yalnız gün verir (00:00 UTC); o zaman saat gösterilmez.
    var saatiVar: Bool { Int(tarih.timeIntervalSince1970) % 86_400 != 0 }
}

/// Beslemeden okunmuş, henüz kaydedilmemiş haber.
struct HamHaber: Sendable {
    var anahtar: String       // kaynak içinde benzersiz kimlik
    var baslik: String
    var baslikTR: String? = nil   // çeviri gerektirmeyen (kuralla kurulan) başlıklar
    var ozet: String
    var ozetTR: String? = nil
    var link: String
    var tarih: Date
}
