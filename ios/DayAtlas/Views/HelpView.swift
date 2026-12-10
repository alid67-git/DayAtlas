import SwiftUI

struct HelpView: View {
    var body: some View {
        ScrollView {
            Text(helpText)
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .navigationTitle("Yardım")
    }

    private var helpText: String {
        """
        DayAtlas — günlük iz

        Ne yapar?
        Seyrek konum noktaları alır; mesafe ve rotayı gün gün saklar. Amaç canlı takip değil, hafif bir günlük harita defteridir.

        Günlük mod
        Açıkken kayıt otomatik devam eder. iPhone’da arka planda Apple yalnızca belirgin yer değişikliklerinde (~500 m) uyandırır; sabit aralıklı Android AlarmManager birebir kopyalanamaz.

        Harita
        Rota, GPS boşluklarında (uçak modu / uzun kesinti) kırılır — sahte koridor çizilmez. Başlangıç ve bitiş işaretleri gösterilir.

        Rotalar / İstatistik
        Geçmiş günlere göz atın, GPX paylaşın, mesafe ve hız özetlerini görün.

        Yedek
        Dosyalar uygulamasında DayAtlas → days klasöründeki JSON/GPX dosyaları Android ile aynı formattadır. Ayarlar’dan Android yedeği içe aktarabilirsiniz.

        İzinler
        Günlük mod için “Her Zaman” konum izni önerilir. Reboot sonrası: kilidi bir kez açın; uygulamayı görev listesinden zorla kapatmayın.
        """
    }
}
