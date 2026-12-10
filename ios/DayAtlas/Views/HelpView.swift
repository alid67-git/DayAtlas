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
        Seyrek konum noktaları alır; mesafe ve rotayı gün gün saklar. Amaç canlı takip değil, hafif bir günlük harita defteridir.

        Günlük mod
        Açıkken kayıt otomatik devam eder. iPhone’da arka planda Apple yalnızca belirgin yer değişikliklerinde (~500 m) uyandırır; Android’deki sabit AlarmManager aralığı birebir kopyalanamaz. Ön plandayken Ayarlar’daki saniye aralığı kullanılır.

        Arka plan / reboot / kapatma
        • Home’a dönmek: kayıt devam eder (“Her Zaman” izni gerekir).
        • Yeniden başlatma: kilidi bir kez açın; günlük mod açıksa iOS uygulamayı konum olayıyla yeniden başlatabilir.
        • Yukarı kaydırarak kapatmak: Apple yeniden başlatmaz — elle açın.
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
        Günlük mod için “Her Zaman” konum izni şarttır.
        """
    }
}
