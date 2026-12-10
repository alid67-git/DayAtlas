# DayAtlas — iOS

Android'deki DayAtlas'ın native Swift/SwiftUI karşılığı. Aynı ürün fikri
(seyrek, pil dostu günlük iz), aynı dosya formatı (`Documents/days/yyyy-MM-dd.json`
ve `.gpx`, Android'le birebir aynı JSON şeması) — ama arka planda **farklı**
bir mekanizmayla çalışır, çünkü Apple ikisine de izin vermiyor.

## Ekranlar (Android parity)

- **Günlük:** MapKit rota haritası (gap-aware polyline + dwell pinleri), gün ileri/geri, istatistik şeridi, gün notu, fotoğraf şeridi (max 3), başlat/durdur / günlük mod
- **İstatistik:** bugün / 7 / 30 / tümü özet + güne detay
- **Rotalar:** gün listesi, GPX paylaş (tek gün / aralık)
- **Diğer:** Ayarlar (dil, dwell, klasör yedek, paywall), Yardım, sürüm

0.4.x ile tamamlananlar: PhotoStore UI, dwell + nokta notu (harita dokunuşu), 8 dil, StoreKit paywall kabuğu, Files/iCloud klasör yedek/geri yükleme, SpikeConfirm + TrackHeal + GPS atlama temizleme, örnekleme 10–300 sn, istatistik “Bu ay” + max/aktif/en iyi gün, sürüm changelog. Veri şeması Android JSON ile uyumlu.

**Bilinçli platform farkları (taşınmaz):** Android batarya muafiyeti / OEM autostart / exact alarm; APK otomatik güncelleme; arka planda sabit aralıklı AlarmManager (iOS significant-location ~500 m); istatistik kartı sürükle-sırala / ay çubukları (kozmetik); Usage/OwnerStats; Recents gizleme.


| | Android | iOS |
| --- | --- | --- |
| Arka plan tetikleyici | `AlarmManager` (sabit 3/4/5 dk) | `CLLocationManager` significant-location-change (**mesafe** bazlı, ~500 m) |
| Reboot sonrası devam | `BOOT_COMPLETED` (OEM izin verirse) | Konum olayıyla sessiz yeniden başlatma (aşağıdaki 3 şart) |
| Ön planda örnekleme | Aynı zamanlayıcı | Uygulama açıkken ek bir `Timer` ile `requestLocation()`, seçilen aralıkta |

Bu yüzden iOS sürümü Android'deki "her zaman tam olarak 3/4/5 dakikada bir
nokta" davranışını **arka planda** birebir tekrar edemez. Ayarlar ekranındaki
aralık seçimi yalnızca uygulama ön plandayken uygulanır; arka planda / kilit
ekranındayken tetikleyici zaman değil, hareket mesafesidir.

## Reboot sonrası otomatik devam etme — gerçek kısıtlar

Üçüncü parti bir iOS uygulamasının Android'deki `BOOT_COMPLETED` dengi yok.
En yakın alternatif, `startMonitoringSignificantLocationChanges()` ile
kaydolmuş bir uygulamayı iOS'un konum olayı geldiğinde arka planda (gerekirse
süreç ölmüşse yeniden başlatarak) uyandırmasıdır. Bunun çalışması için üç şart
**hepsi birden** sağlanmalı:

1. **"Her Zaman" izni önceden verilmiş olmalı.** Yalnızca "Uygulamayı
   kullanırken" izniyle, uygulama arka plana düşer düşmez konum olayları
   durur.
2. **Reboot sonrası cihaz en az bir kez kilidi açılmış olmalı.** Dosya
   şifrelemesi (`NSFileProtectionComplete`) yüzünden ilk kilit açılana kadar
   hiçbir arka plan kodu (konum olayı dahil) çalışamaz — bu iOS'un veri
   koruma modelidir, uygulama bunu aşamaz.
3. **Kullanıcı uygulamayı görev listesinden yukarı kaydırarak kapatmamış
   olmalı.** Force-quit sonrası iOS o uygulamayı konum olayı için bir daha
   yeniden başlatmaz; kullanıcı elle bir kez açana kadar.

Bu üçü de Android README'sindeki "OEM otomatik başlatmayı keserse
`BootReceiver` hiç çalışmaz" notunun iOS karşılığıdır: uygulama kodu bunları
aşamaz, yalnızca doğru izinleri istemek ve kullanıcıyı bilgilendirmek elimizde
(bkz. Ayarlar ekranındaki "Reboot sonrası devam etme" bölümü).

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
4. Reboot testi: cihazı yeniden başlatın, kilidi açın, birkaç dakika bekleyin
   (uygulamayı elle açmadan). Bir sonraki ~500 m'lik hareketle yeni bir nokta
   düşmeli. Düşmezse yukarıdaki 3 şarttan biri sağlanmamıştır — bu beklenen
   iOS davranışıdır, hata değildir.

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
