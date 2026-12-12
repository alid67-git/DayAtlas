import SwiftUI

struct HelpView: View {
    var body: some View {
        ScrollView {
            Text(helpText)
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .navigationTitle(L10n.t("help"))
    }

    private var helpText: String {
        """
        DayAtlas — günlük iz

        Ne yapar?
        Günlük rota defteri: mesafe ve izi gün gün saklar. myTracks “Diary” gibi pil dostu — sürekli GPS değil.

        Günlük mod
        Açıkken kayıt otomatik devam eder. Otomatik kademe (Android ile aynı ladder): durunca SLC + kısa GPS; hareket edince aralık incelir ve hafif GPS açılır; oturunca tekrar kabalaşır. Ayarlar’daki saniye taban aralıktır.

        Arka plan / reboot / kapatma
        • Home’a dönmek: SLC ile devam (“Her Zaman” gerekir). Durum yalnızca uygulamadayken görünür (Island / mavi çubuk yok).
        • Yeniden başlatma: kilidi bir kez açın; günlük mod açıksa iOS uygulamayı konum olayıyla yeniden başlatabilir.
        • Yukarı kaydırarak kapatmak: Apple yeniden başlatmaz — elle açın (myTracks ile aynı).
        • Son kullanılanlarda gizleme: yalnızca Android’de var; iOS’ta mümkün değil.

        Harita
        Rota, GPS boşluklarında (uçak / uzun kesinti) kırılır. Spike/teleport noktaları düzeltilerek çizilir; kırmızı atlama pinlerine dokunarak silebilirsiniz. Turuncu pinler ≥15 dk duraklardır. Rota yakınına dokunarak nokta notu ekleyebilirsiniz.

        Fotoğraf / not
        Güne en fazla 3 fotoğraf; duraklara ve noktalara not/fotoğraf eklenebilir.

        Rotalar / İstatistik
        Geçmiş günler, GPX paylaşım, bugün / 7 / 30 / bu ay / tümü özetleri.

        Yedek
        Ayarlar’dan Files/iCloud klasörü seçip otomatik yedek veya geri yükleme. JSON/GPX Android ile aynı formattadır.

        İzinler
        Günlük mod için “Her Zaman” konum izni ve Tam Konum şarttır.
        Uygulama açıkken konum duruyorsa Ayarlar → DayAtlas → Konum’u kontrol edin.
        """
    }
}
