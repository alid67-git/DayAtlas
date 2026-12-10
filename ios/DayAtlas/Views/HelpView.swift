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
        Rota, GPS boşluklarında (uçak / uzun kesinti) kırılır. Spike/teleport noktaları haritada düzeltilerek çizilir; kırmızı atlama pinlerine dokunarak silebilirsiniz. Turuncu pinler ≥15 dk duraklardır.

        Fotoğraf / not
        Güne en fazla 3 fotoğraf; duraklara not ve fotoğraf eklenebilir.

        Rotalar / İstatistik
        Geçmiş günler, GPX paylaşım (tek gün / aralık), bugün / 7 / 30 / bu ay / tümü özetleri.

        Yedek
        Ayarlar’dan Files/iCloud klasörü seçip otomatik yedek veya geri yükleme yapın. JSON/GPX Android ile aynı formattadır.

        İzinler
        Günlük mod için “Her Zaman” konum izni önerilir. Reboot sonrası: kilidi bir kez açın; uygulamayı görev listesinden zorla kapatmayın.
        """
    }
}
