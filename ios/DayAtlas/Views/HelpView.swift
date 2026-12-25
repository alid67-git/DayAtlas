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
        Günlük rota defteri: mesafe ve izi gün gün saklar. Örnekleme aralığı Android ile aynıdır.

        Günlük mod
        Açıkken kayıt otomatik devam eder. Otomatik kademe Android ile aynıdır: hareket edince aralık ~10 sn’ye iner, oturunca kademeli kabalaşır. Ayarlar’daki saniye taban aralıktır.

        Arka plan / reboot / kapatma
        • Home’a dönmek: aynı aralıkla kayıt sürer (“Her Zaman” gerekir). Durum yalnızca uygulamadayken görünür (Island / mavi çubuk yok).
        • iOS uygulamayı bellek için durdurursa sonraki konum olayı kaydı arka planda sürdürür. Ekran ve uygulama değiştirici kartı açılmaz.
        • Yeniden başlatma: kilidi bir kez açın; günlük mod açıksa iOS uygulamayı konum olayıyla yeniden başlatabilir.
        • Yukarı kaydırarak kapatmak: günlük mod açıksa son kayıttan yaklaşık 200 m uzaklaşınca kayıt arka planda yeniden başlar. Ekranı açmanız gerekmez.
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
