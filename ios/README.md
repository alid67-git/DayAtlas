# DayAtlas — iOS

Android'deki DayAtlas'ın native Swift/SwiftUI karşılığı. Aynı ürün fikri
(günlük rota defteri), aynı dosya formatı (`Documents/days/yyyy-MM-dd.json`
ve `.gpx`, Android'le birebir aynı JSON şeması). Arka plan kaydı Android ile
aynı zamanlı aralığı kullanır: hareket edince ~10 sn, oturunca kademeli kabalaşır.
Kayıt durumu yalnızca uygulama içinde görünür (Dynamic Island / Live Activity kapalı).

## Ekranlar (Android parity)

- **Günlük:** MapKit rota haritası (gap-aware polyline + dwell pinleri), gün ileri/geri, istatistik şeridi, gün notu, fotoğraf şeridi (max 3), başlat/durdur / günlük mod
- **İstatistik:** bugün / 7 / 30 / tümü özet + güne detay
- **Rotalar:** gün listesi, GPX paylaş (tek gün / aralık)
- **Diğer:** Ayarlar (dil, dwell, klasör yedek, paywall), Yardım, sürüm

0.4.x ile tamamlananlar: PhotoStore UI, dwell + nokta notu (harita dokunuşu), 8 dil, StoreKit paywall kabuğu, Files/iCloud klasör yedek/geri yükleme, SpikeConfirm + TrackHeal + GPS atlama temizleme, örnekleme 10–300 sn, istatistik “Bu ay” + max/aktif/en iyi gün, sürüm changelog. Veri şeması Android JSON ile uyumlu.

**Bilinçli platform farkları (taşınmaz):** Android batarya muafiyeti / OEM autostart / exact alarm; APK otomatik güncelleme; Recents gizleme; istatistik kartı sürükle-sırala / ay çubukları (kozmetik); Usage/OwnerStats. Değiştiriciden kapatınca kayıt, son noktadan uzaklaşınca arka planda yeniden başlar.


| | Android | iOS |
| --- | --- | --- |
| Arka plan | Foreground service + AlarmManager | Sürekli konum güncellemesi + aynı aralık merdiveni |
| Ön plan örnekleme | Aynı zamanlayıcı | Aynı aralık, açık uygulamada sürekli güncelleme |
| Reboot sonrası devam | `BOOT_COMPLETED` (OEM izin verirse) | SLC uyanma (Always + kilit aç + force-quit yok) |
| Force-quit | OEM’e göre değişir | Son kayıttan ~200 m çıkınca arka planda yeniden başlar |

## Arka plan / reboot / force-quit / Recents — gerçek kısıtlar

| Senaryo | Durum |
| --- | --- |
| Home’a dönmek (kart duruyor) | Çalışır — aynı aralık + **Her Zaman** |
| iOS bellek için durdurursa | Sonraki konum olayı uygulamayı arka planda açar; ekran ve değiştirici kartı gerekmez |
| Yeniden başlatma | Çalışabilir — Always + kilidi bir kez aç + force-quit yok |
| Yukarı kaydırıp kapatmak | Günlük mod açıksa son kayıttan ~200 m uzaklaşınca kayıt arka planda sürer |
| Son kullanılanlarda gizle (Android RecentsHider) | **Yok** — iOS public API vermez; UI’yi öldürmek kaydı bozar |

Kayıt açıkken nokta sıklığı Android’deki aralık merdiveniyle aynıdır.
Aralık 10–60 sn iken GPS akışı açık kalır. Aralık 3 veya 5 dakikaya
çıkınca GPS kapanır; hareket veya sıradaki örnek gelince yeniden açılır.

## CI

`.github/workflows/ios.yml` her `ios/**` değişikliğinde (push + PR) macOS
runner'da `xcodegen generate` ile projeyi üretir, `DayAtlasTests`'i simülatörde
koşar, ve cihaz hedefi için imzasız bir derleme yapar. Bu, elde Xcode/Mac
olmadan da native kodun derlendiğini ve testlerin geçtiğini doğrular — asıl
cihaza kurulum (imzalama) için hâlâ aşağıdaki adımlar + kendi Mac'iniz gerekir.

## Kurulum (Xcode projesi üretme)

Bu depoda hazır bir `.xcodeproj` **yok** — proje, [XcodeGen](https://github.com/yonaskolb/XcodeGen)
ile `project.yml`'den üretiliyor. Bunun sebebi: elle yazılmış bir
`project.pbxproj`'un bu ortamda (macOS/Xcode yok) doğrulanamaması; XcodeGen
deterministik ve gözden geçirilebilir bir kaynaktan projeyi her seferinde
aynı şekilde üretir.

```bash
brew install xcodegen
cd ios
xcodegen generate
open DayAtlas.xcodeproj
```

Xcode açılınca:

1. `DayAtlas` hedefi → **Signing & Capabilities** → kendi Apple ID'nizi
   (ücretsiz kişisel takım) seçin. Şu an için App Store/TestFlight
   hesabı gerekmiyor; ücretsiz imzalamayla cihaza kurulum 7 gün geçerli
   olur, süre dolunca Xcode'dan tekrar "Run" yeterli.
2. Gerçek bir cihaza bağlayıp **Run** edin — simülatörde arka plan konum /
   significant-location-change testi anlamlı değildir.
3. Uygulamada Ayarlar → Günlük mod'u açın; sistem önce "Uygulamayı
   kullanırken", ardından "Her Zaman" izni soracak — ikisini de kabul edin.
4. Kayıt açıkken Home’a dönün; ayarlı aralık dolunca yeni nokta gelir.
   Reboot: kilidi açın. Değiştiriciden kapattıysanız yaklaşık 200 m hareket kaydı yeniden başlatır.

## Android yedeğini geri yükleme

Ayarlar → **Android / yedek geri yükle** → `JSON veya GPX seç…`.

Android Drive klasöründeki `yyyy-MM-dd.gpx` (veya `.json`) dosyalarını
çoklu seç; iOS bunları `Documents/days/` altına yazar. Aynı gün telefonda
zaten varsa onay sorulur, üzerine yazılır.

Dosyalar uygulamasından DayAtlas klasörüne de kopyalayabilirsiniz
(`UIFileSharingEnabled`); geri yükleme seçici Drive / İndirilenler’den
doğrudan da çalışır.

## Dağıtım / güncelleme

Android'deki gibi bir "sessiz APK indir/kur" akışı iOS'ta **mümkün değil** —
Apple, App Store/TestFlight dışında uygulamaların kendini güncellemesine izin
vermiyor, ve imzasız hiçbir ikiliyi çalıştırmıyor. İki seçenek var:

### A) Xcode ile doğrudan cihaza (Mac gerekir)

Yukarıdaki "Kurulum" bölümündeki adımlar: `xcodegen generate` → Xcode aç →
kendi Apple ID'niz → gerçek cihaza Run. Ücretsiz imza 7 gün geçerli, süre
dolunca tekrar Run yeterli.

### B) Sideloadly / AltStore ile (Mac şart değil — MedyaAtlas'taki Android/Windows "sabit isim release" düzeniyle aynı fikir)

`.github/workflows/ios.yml`, Android'in `android.yml`'deki (ve
MedyaAtlas'ın `release-android.yml`'deki) "tek sabit isimli rolling release"
düzenini izler: her `main` push'unda **imzasız** bir `DayAtlas.ipa` üretip
tek bir `ios-latest` GitHub release'ine üzerine yazar — sabit indirme:

https://github.com/alid67-git/DayAtlas/releases/download/ios-latest/DayAtlas.ipa

Bu `.ipa` imzasız olduğu için **doğrudan kurulamaz** (iOS'un tek istisnasız
kuralı); indirdikten sonra kendi ücretsiz Apple ID'nizle imzalamanız gerekir:

1. [Sideloadly](https://sideloadly.io/) kurun (Windows veya Mac — **Xcode
   gerekmez**), iPhone'u kabloyla bağlayın.
2. `DayAtlas.ipa`'yı Sideloadly'e sürükleyin, Apple ID girin, **Start**.
3. İlk açılışta iPhone Ayarlar → Genel → VPN ve Cihaz Yönetimi'nden
   geliştirici profiline güvenin.
4. 7 gün sonra imza süresi dolar; Sideloadly ile aynı `.ipa`'yı tekrar
   imzalayın. Kabloya bağlamadan otomatik haftalık yenileme isteyenler
   [AltStore](https://altstore.io/) kullanabilir (yalnızca Mac/PC'de bir kez
   AltServer kurulumu gerekir, sonrası Wi-Fi üzerinden).

### C) Codemagic → TestFlight (gerçek imzalı kurulum, Mac gerekmez — MedyaAtlas'taki gibi)

Repo kökündeki **`codemagic.yaml`**, MedyaAtlas'ın `ios-testflight`
workflow'uyla birebir aynı desen: [Codemagic](https://codemagic.io/) bir Mac
build makinesi + App Store Connect API entegrasyonuyla imzalamayı,
derlemeyi ve TestFlight'a yüklemeyi tek seferde yapar — A ve B'nin aksine
7 günde bir yeniden imzalama derdi yok, gerçek TestFlight uygulaması gibi
kurulur (App Store uygulamasından güncellenir).

Fark: MedyaAtlas Flutter (`flutter build ipa`, CocoaPods, `Runner.xcworkspace`);
DayAtlas native Swift (XcodeGen + düz `xcodebuild`/`xcode-project build-ipa`,
CocoaPods yok). `codemagic.yaml` bunun için üç ek adım atıyor: XcodeGen kurup
`ios/project.yml`'den projeyi üretiyor, ve her TestFlight yüklemesinden önce
build numarasını (`CURRENT_PROJECT_VERSION`) App Store Connect'teki son
build'e göre otomatik artırıyor (Apple aynı numarayı iki kez kabul etmiyor).

Gereken (bir kerelik, Codemagic/Apple Developer hesabınızda — bunlar bu
depodan veya CI'dan yapılamaz, MedyaAtlas için zaten yaptıysanız çoğu
yeniden kullanılabilir):

1. Apple Developer Program üyeliği ($99/yıl) — MedyaAtlas'takiyle aynı hesap
   kullanılabilir.
2. Codemagic'te DayAtlas reposunu yeni bir "app" olarak bağlayın.
3. App Store Connect entegrasyonu: Codemagic → Teams → Integrations → App
   Store Connect, MedyaAtlas'ta kullandığınız **"Codemagic"** adlı
   entegrasyonu seçin (takım genelinde tek entegrasyon, tüm app'ler
   paylaşır — yeniden kurmanıza gerek yok).
4. `code-signing` environment group: Codemagic'te bu grup takım/kullanıcı
   seviyesinde zaten varsa (MedyaAtlas'tan) DayAtlas app'ine de otomatik
   görünür; yoksa `CERTIFICATE_PRIVATE_KEY` içeren grubu burada da tanımlayın.
5. App Store Connect'te `com.dayatlas.app` için bir App ID/App kaydı
   gerekir — `fetch-signing-files --create` adımı sertifika/profili
   otomatik oluşturur, ama App Store Connect'teki **App** kaydını (ad,
   SKU, bundle ID seçimi) elle bir kez oluşturmanız gerekebilir.
6. Codemagic UI'dan workflow'u (`ios-testflight`) tetikleyin; başarılı
   build TestFlight'a düşer, telefonunuzda **TestFlight** uygulamasından
   kurup güncelleyebilirsiniz.

İleride App Store'a (TestFlight değil, herkese açık) yayınlamak isterseniz
`submit_to_app_store: true` + App Store inceleme süreci gerekir — şimdilik
`false`.

## Testler

```bash
xcodegen generate
xcodebuild test -project DayAtlas.xcodeproj -scheme DayAtlas -destination 'platform=iOS Simulator,name=iPhone 15'
```

`DayAtlasTests/DayLogicTests.swift`, Android'deki `DayLogicTest.kt` ile aynı
beklentileri (mesafe hesabı, Türkçe gün başlığı, JSON round-trip) kontrol
eder — iki platformun aynı gün dosyasını üretip okuyabildiğinden emin olmak
için.
