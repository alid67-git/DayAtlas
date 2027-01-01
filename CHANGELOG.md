# Changelog

## iOS 0.5.23 / 1.1.53 — 2027-01-01

- **Yedek hedefi:** iCloud Drive, Google Drive veya ikisi birden seçilebilir. Her hedef kendi klasörüne gün GPX dosyasını bir kez kopyalar.

## iOS 0.5.22 / 1.1.52 — 2026-12-28

- **Android kayıt:** Hareket noktası, uygulamayı bir sonraki örneğe kadar bellekte tutmadan da kayda girer. Bekleyen nokta gün dosyasına yazılır; sonraki örnek onu onaylar.

## iOS 0.5.21 / 1.1.51 — 2026-12-26

- **Otoyol çizgisi:** 1 dakikalık otoyol örnekleri artık haritada kopmuyor. Nokta ve kilometre yazılıyor, çizgi de uzuyor. 120 km/sa üzerindeki sıçramalar ayrı kalır.

## iOS 0.5.20 / 1.1.50 — 2026-12-26

- **Harita ortala:** Günlük haritada bulunduğunuz konumu ortalayan tuş var. Konum yoksa o günün son noktasına gider. iOS derlemesi bu tuş yüzünden kırılmıştı; düzeltildi.

## iOS 0.5.19 / 1.1.49 — 2026-12-26

- **Çember birincil:** 200 m çemberden çıkınca GPS kısa süre açılır, nokta yazılır, kapanır. Çember kurulamazsa 60 saniyelik zamanlayıcı yedek kalır. Android açılışta çemberi yeniden kurar.

## iOS 0.5.18 / 1.1.48 — 2026-12-26

- **Sabit aralık:** Kayıt aralığı her koşulda 60 saniye. Hareket merdiveni yok. Her örnekte GPS kısa süre açılır, nokta yazılır, sonra kapanır.

## iOS 0.5.17 / 1.1.47 — 2026-12-26

- **GPS ve aralık:** Kayıt aralığı 3 veya 5 dakikaya çıkınca iPhone GPS akışını kapatır. Aralık 10–60 sn iken akış açık kalır. Hareket aralığı yeniden kısaltınca GPS açılır. Android zaten her örnekte GPS’i bir kez açıp kapatır; 3 ve 5 dakikalık beklemede dinleyici bırakılmaz.

## iOS 0.5.16 — 2026-12-25

- **Değiştiriciden kapatma:** Günlük mod açıkken DayAtlas’ı yukarı kaydırıp
  kapatsanız da son kayıttan yaklaşık 200 m uzaklaşınca kayıt arka planda
  yeniden başlar. Ekran açılmaz. Sonra nokta aralığı yine Android ile aynıdır.

## iOS 0.5.15 — 2026-12-25

- **Sessiz uyanış:** iOS DayAtlas’ı bellek için durdurunca sonraki konum
  olayı uygulamayı arka planda yeniden başlatır. Ekran açılmaz, kayıt sürer.
  Nokta aralığı Android ile aynı kalır.

## iOS 0.5.14 — 2026-12-24

- **GPS aralığı:** iPhone, Android ile aynı zamanlı örneklemeyi kullanır.
  Otururken arka plan artık yalnızca ~500 m harekette uyanmaz; süre dolunca
  nokta alınır. Hareket edince aralık yine ~10 sn’ye iner.

## 1.1.46 — 2026-12-24

- **Rota boşlukları:** 5 dk örneklemede geciken sürüş noktası artık çizgiyi
  koparmaz. 15 dakikadan uzun sessizlik ve sıçramalar ayrı kalır. Aynı
  aralık kilometreye de girer.

## iOS 0.5.13 — 2026-12-24

- **Rota boşlukları:** Android 1.1.46 ile aynı kural. Geciken sürüş
  örnekleri haritada birleşir.

## iOS 0.5.12 — 2026-12-19

- **GPX geri yükleme:** RideAtlas gibi başka uygulamanın GPX dosyaları
  seçilebilir. Dosya adındaki `yyyy-MM-dd` tarihi okunur.

## iOS 0.5.11 — 2026-12-19

- **Abonelik ekranı:** Kapat düğmesi eklendi. Paywall tüm uygulamayı
  kilitlediyse Kapat günlüğe döner.

## iOS 0.5.10 — 2026-12-19

- **GPX yükleme:** Her dosya tek tek gösterilir; gün, nokta sayısı ve
  kilometre onaydan sonra yazılır. Kesirli saniyeli GPX saatleri okunur,
  içe aktarılan gün 0 km kalmaz.
- **Gün silme:** Rotalar’da günü sola kaydırıp silmek, yanlış yüklenen
  kaydı kaldırır.

## iOS 0.5.9 — 2026-12-19

- **Harita yakınlaştırma:** Parmakla büyütünce harita tüm rotaya geri
  küçülmez. Gün değişince kamera bir kez rotaya oturur.

## iOS 0.5.8 — 2026-12-19

- **Açıkken kayıt:** Eski önbellek konumu canlı akış sayılmaz. Uygulama
  açıkken konum durursa 15 sn’de bir kontrol edilir ve akış yeniden başlar.
  Gün ekranında son nokta saati ve GPS kontrol sayısı görünür. Aynı yerde
  durunca nokta sayısı artmaz; saat ilerler.

## iOS 0.5.7 — 2026-12-18

- **Uçuş sonrası kayıt:** Aynı yerden üç konum gelince kayıt oradan devam eder.
  Tek uzak nokta hâlâ sıçrama sayılır; uçuş çizilmez ve kilometreye eklenmez.

## iOS 0.5.6 — 2026-12-12

- **Atlas Hub:** `dayatlas://` URL scheme. Hub’dan tıklayınca kurulu native
  uygulama açılır; yoksa Ad Hoc kurulum sayfasına düşer.

## iOS 0.5.5 — 2026-12-12

- **Görünürlük:** Dynamic Island / Live Activity ve mavi arka plan konum çubuğu
  kapatıldı. Kayıt durumu yalnızca uygulamaya girince görünür; arka planda
  sessiz devam eder.

## iOS 0.5.4 — 2026-12-11

- **iPhone konum kaydı:** Uygulama açıkken durunca da konum gelmeye devam eder.
  65 m’ye inmeyen GPS denemesi en iyi Wi‑Fi / hücresel konumu kaydeder.
  Dünden kalan önbellek konumu bugünün ilk noktası olarak yazılmaz.
  İzin veya Tam Konum kapalıysa günlük ekranda nedeni görünür.

## 1.1.45 — 2026-12-03

- **GPX / yedek yükleme göstergesi:** Tarama ve yazma sırasında kapanmayan
  ilerleme diyaloğu; butonlar kilitlenir. Kısa toast kaybolunca “dondu mu?”
  belirsizliği kalkar.

## 1.1.44 — 2026-12-03

- **GPX harita çizgisi:** Seyrek (~5 dk) otoyol bacakları artık sürekli çizilir.
  Eski 2 km / 90 km/sa harita kopması her noktayı tekil segment yapıp çizgiyi
  yok ediyordu (km doğruyken rota görünmüyordu).

## 1.1.43 — 2026-12-03

- **GPX / seyrek km:** myTracks gibi ~5 dk örneklemeli dış GPX’lerde otoyol
  bacakları artık mesafeye girer (eski 2 km tavan + tam 5:00 gap ~11 km’ye
  düşürüyordu). Harita çizim kopmaları ayrı kalır; teleporter’lar JumpFilter’da.

## 1.1.42 — 2026-11-16

- **Tam ekran gün tarihi:** Sağ/sol okla gezerken üstte seçili günün tarihi
  görünür (önceden gizleniyordu).
- **Rota yakınlaştırma:** Harita, GPS sıçrama noktalarını dışarıda bırakarak
  rotayı alana sığdırır; önceki aşırı uzak zoom kalktı.

## 1.1.41 — 2026-11-15

- **Hareketliyken 10 sn GPS:** Ayarlarda 1–5 dk seçili olsa bile yoldayken
  örnekleme otomatik 10 sn’ye iner (dağ/viraj km kaybını azaltır). Durunca
  yine kademeli seyreltilir.

## iOS 0.2.0 — 2026-11-08

- **Android yedek geri yükleme:** Ayarlar’dan `yyyy-MM-dd.gpx` / `.json`
  seçilerek Drive yedeği iPhone’a alınır; çakışmada üzerine yazma onayı.

## 1.1.40 — 2026-11-08

- **Tam ekran üst boşluk:** Tam ekranda istatistik şeridi status bar’ın
  altına iner (saat/ikonlarla çakışmaz).

## 1.1.39 — 2026-11-08

- **Tam ekran harita:** Üstte seçili günün istatistikleri 2 satır (4+3);
  sağ/sol oklarla önceki/sonraki güne geçiş.
- **Harita ok ikonları:** Koyu temada sağ/sol chevron’lar beyaz chip üzerinde
  görünür (sabit koyu tint).

## 1.1.38 — 2026-11-07

- **1.1.37 km yarıya inmesin:** Douglas–Peucker / yumuşatma gerçek yolu da
  kesiyordu (~350 → ~190, ~73 → ~50). Mesafe yine ~60 sn çapa + salınım
  iptali; Rotalar’daki pin sayısı düzeltmesi duruyor.

## 1.1.37 — 2026-11-07

- **Samsung vs diğer (73↔66 / 84↔59):** Yoğun GPS yanal titremesi polyline’ı
  şişiriyordu; mesafe artık yumuşatma + Douglas–Peucker (~55 m) ile
  sadeleştirilip toplanıyor. Rotalar/istatistik “nokta” sayıları oturma
  yenilemelerini değil harita pin’lerini gösterir — “2× GPS” yanılsaması
  kalkar. (Diğer telefonda Doze ile hiç yazılmayan parça hâlâ eksik kalır.)

## 1.1.36 — 2026-11-07

- **68 vs 89 km sınıfı:** Virajlı günde sık nokta daha uzun polyline + GPS
  titremesi biriktiriyordu. Mesafe/aktif süre artık ~60 sn çapaya inceltilip
  toplanıyor — iki telefon aynı sürüşü yakın kirişlerle ölçer. (Doze’da
  tamamen kaçan segment hâlâ düşük kalır; o kayıt eksikliği, filtre değil.)

## 1.1.35 — 2026-11-07

- **Aktif süre = mesafe kuralları:** Hız / aktif süre kartları artık günlük
  km ile aynı `pathLegs` geometrisini kullanıyor — bir telefonda 1,5 saat,
  diğerinde ~2 saat gibi örnekleme kaynaklı sapma kapanır.
- **Avlu eşiği örnekleme-bağımsız:** “&lt;100 m ve &lt;15 km/sa” kuralı sık
  GPS’te yavaş şehir hop’larını siliyordu (~%30 gün farkı). Yerine düşük
  hız tabanı + kısa geri-ileri salınım iptali var; yoğun/seyrek örnekleme
  aynı yolculukta yakın km ve aktif süre verir.

## 1.1.34 — 2026-11-07

- **Mesafe ≠ aktif filtre:** Günlük km artık polyline geometrisine yakın
  (atlama / uzun boşluk / yavaş avlu bulutu hariç). Accuracy ve 8–25 km/sa
  aktivite bandı sadece hız/aktif süre kartlarında — sık örnekleyen
  telefonda km’nin %10+ düşmesi engellenir.

## 1.1.32 — 2026-11-07

- **Samsung / Redmi mesafe farkı:** Sık GPS örneklemesinde (<150 m hop)
  gerçek şehir sürüşü mesafe/aktif süreden düşülüyordu; artık yalnızca
  8–25 km/sa avlu bandı elenir. Aşırı kötü accuracy kapısı 100 m ile
  sınırlandı — ucuz telefonda gün mesafesi yarıya inmesin.


## 1.1.31 — 2026-11-06

- **Harita +/- gizlendi:** Pinch-zoom yeterli; tam ekran (ve normal) görünümde
  artı/eksi düğmeleri yok.
- **Harita yazıları İngilizce/Latin:** Yerel yazı (Tayca vb.) yerine Latin /
  İngilizce adı tercih eden OSM.de karoları — anahtar gerekmez.

## 1.1.30 — 2026-11-05

- **Harita tam ekran:** Günlük haritaya dokununca chrome gizlenir, harita
  tam ekran incelenir; sistem Geri (veya sol üst çıkış) normale döner.
  Tam ekranda rota noktasına dokunarak not ekleme sürer.

## 1.1.29 — 2026-11-05

- **İstatistik ızgarası:** Yine 2-2-3 (harita büyür). Alt üçlüde yazı küçük
  ve ortalı; üst çiftlerde büyük. Sürükleyince slot’a göre boyut değişir.

## 1.1.28 — 2026-11-05

- **Kart / harita chrome:** 7 kutuda son satır tam genişlik (Aktif süre
  kesilmez); kart ikonları küçüldü. Harita fit alt boşluğu arttı, başlangıç/
  bitiş işaretleri küçüldü — gün şeridiyle karışmaz.
- **Mesafe cihaz farkı:** Raporlanan GPS doğruluğunun 2×’i (en az 25 m)
  içindeki hop mesafe/hıza yazılmaz (ucuz telefon sapması).

## 1.1.27 — 2026-11-04

- **Otururken GPS kademesi 5 dk’ya çıkar:** Aynı yerde 30 sn → 1 → 3 →
  5 dk. Significant Motion (veya iki dış ölçüm) gelince seçilen aralığa
  döner — kalkış gecikmesi sensörle sınırlı kalır.

## 1.1.26 — 2026-11-03

- **Patlama üçgenleri:** 1 dk örneklemede ~1–2 km içe doğru zıplamalar
  (ekrandaki sahil→iç→sahil çizgileri) artık hem çizimde hem mesafede
  yok sayılır. Sürekli hat eşiği 5 km→2 km; ≥800 m ve >90 km/sa hop
  koparılır. Kayıtta üst hız 120 km/sa.

## 1.1.25 — 2026-11-03

- **Rota bütünlüğü:** Patlama / uçak-modu zıplama pinleri haritada yok
  sayılarak rota yeniden kurulur; JSON’a otomatik silme yazılmaz (önceki
  otomatik temizlik ilk kümeyi tutup gerçek yolculuğu silebiliyordu).
  Yoğun gerçek rota + ara sıra ev GPS sıçraması doğru kalır.

## 1.1.24 — 2026-11-03

- **Uçak modu / GPS kopması — sahte çoklu rota:** Radyo kesilince sonraki
  nokta km’ler ötede olsa da hız “normal” görünebiliyordu; harita bunu
  koridor çizgisi olarak üst üste çiziyordu (1 gidiş-dönüş → 4 çizgi gibi).
  Artık kopma sonrası hat bölünür, mesafe/hız bu zıplamaları saymaz;
  eski günlerin mesafesi de noktalardan yeniden hesaplanır.
- **Bugünkü kayıt temizliği:** Uygulama bugünü açınca JSON’daki uçak-modu
  gidiş-dönüş zıplama pinleri otomatik silinir (yalnızca geri dönen sahte
  hop’lar; kopma sonrası gerçek yeni küme korunur).

## 1.1.23 — 2026-11-03

- **Airplane / GPS gap tracks:** After a radio outage the next fix can sit
  many km away while still looking like “normal” speed. The map no longer
  draws a continuous corridor line across that hop (splits the polyline),
  and distance / max speed ignore those reconnect legs. Soft-spike confirm
  after a long gap also waits until the new place is confirmed nearby —
  not merely “not back home”.
- **Live map pin count:** Geometry updates again use real pin count; the
  GPS-check counter stays separate so live polyline sync cannot drift.

## 1.1.22 — 2026-10-08

- **Gün dosyası telefon saatine göre:** GPS saati gece yarısını geçmiş
  olsa bile kayıt, telefonun duvar saatindeki güne yazılır (ABD saati /
  gece 23:30’un ertesi güne kayması).
- **Ayarlar → son GPS denemesi / kaydı:** Uygulamayı açmadan günlük modun
  tetiklenip tetiklenmediğini buradan kontrol edebilirsiniz.

## 1.1.21 — 2026-10-06

- **İstatistikler → Tümü:** Ay bazlı toplam mesafe listesi; bir aya
  dokununca o ayın günleri açılır.
- **Gün gün rota geri yükleme:** Yedek klasöründen veya birden fazla GPX
  dosyasından geri yüklerken her gün için mevcut / gelecek kayıt
  karşılaştırılır; üzerine yaz / atla / iptal.

## 1.1.20 — 2026-09-29

- **Nokta notu / foto:** Haritada rotaya (veya yakınına) dokununca o GPS
  noktasına not ve fotoğraf eklenebilir; eklenenler teal işaretle görünür.

## 1.1.19 — 2026-09-29

- **Kullanım sayısı (yalnızca sahip):** Anonim kurulum / bugün-aktif ping
  herkeste çalışır; sayıları Ayarlar’da görmek için sürüm satırına 7 kez
  dokunup sahip kodunu girmek gerekir. Google hesabı yok.

## 1.1.18 — 2026-09-29

- **15 dk+ duruşlar gerçekten çalışır:** Aynı yerde GPS birleşince varış
  zamanı artık korunuyor; haritada gri (pasif) / mavi (not veya foto var)
  noktalar. Dokununca süre, not ve fotoğraf eklenir. Ayar varsayılanı açık.
- **Fotoğraf ekleme:** Kamera veya galeri (gün fotoğrafı ve duruş).

## 1.1.17 — 2026-09-23

- **Fotoğraf ekleme:** Kamera veya galeri seçilebilir (önceden yalnızca
  galeri).

## 1.1.16 — 2026-09-22

- **15 dk+ duruş noktaları (opsiyonel):** Ayarlardan açılınca haritada
  15 dakikadan uzun kaldığınız yerlere mavi nokta konur; dokununca süre
  ve isteğe bağlı not.

## 1.1.15 — 2026-09-21

- **Ayarlar:** Örnekleme aralığına **10 sn** ve **20 sn** eklendi
  (10 / 20 / 30 / 1 / 3 / 5 dk). Dururken adaptive tavan hâlâ 1 dk.

## 1.1.14 — 2026-09-21

- **Kademeli GPS: 30 sn → en fazla 1 dk:** Dururken aralık artık 3/5 dk’ya
  çıkmıyor (en kötü uyanma ~1 dk). Varsayılan örnekleme 30 sn. Ayarlarda
  3/5 dk seçiliyse o taban korunur.

## 1.1.13 — 2026-09-21

- **Hareket başlayınca GPS hemen sıklaşır:** Significant-motion algılanınca
  (veya ilk çember-dışı GPS fix’te) aralık kullanıcı tabanına düşer ve birkaç
  saniye içinde yeni örnek alınır — 5 dk kaba aralıkta dakikalarca bekleme
  kalkar. Dururken kademeli seyreltme aynı kalır.

## 1.1.12 — 2026-09-20

- **Yenilikler metni güncellendi:** Açılış diyaloğu hâlâ 1.1.6 notunu
  gösteriyordu; tüm dillerde 1.1.7–1.1.11 özeti yazıldı.

## 1.1.11 — 2026-09-20

- **Kademeli GPS yine ilerlesin:** Uygulama her açıldığında backoff
  sıfırlanıyordu (hep 30 sn’de kalıyordu). Artık yalnızca takip gerçekten
  kapalıyken→açılınca sıfırlanır. Tek bir ev GPS sıçraması da durağan
  sayacını silmiyor — 30 sn → 1 → 3 → 5 dk basamakları takılmadan çıkar.

## 1.1.10 — 2026-09-20

- **Karanlık mod istatistik kartları:** Soft pastel arka planlar gece
  temasında da koyu tonlara düşüyor; değer metni artık okunaklı.
  Alt menü seçim göstergesi mor yerine teal markaya uyuyor.

## 1.1.9 — 2026-09-20

- **GPS alarm zinciri güçlendirildi:** Her örneklemeden *önce* bir sonraki
  alarm kuruluyor; süreç GPS beklerken öldürülse bile takip karanlıkta
  kalmıyor. Ön plan servisi başlamazsa 30 sn sonra yeniden deneniyor;
  GPS fix gelmezse daha kısa aralıkla tekrar bakılıyor. (Arka planda
  seyrek tetiklenme şikayetine yönelik.)

## 1.1.8 — 2026-09-20

- **Kademeli GPS aralığı geri açıldı:** Dururken örnekleme yine
  30 sn → 1 → 3 → 5 dk adımlarıyla seyrelir. Teşhis sürümünde kapatılmıştı;
  bu yüzden “Aktif GPS alma hızı” 30 sn’de kalıp binlerce kontrol
  birikebiliyordu. (Aktif süre yalnızca gerçek hareketi sayar — kısa
  gezi ≈ birkaç dakika normaldir.)

## 1.1.7 — 2026-09-20

- **Günlük istatistik kutuları:** Her kart soft renkli arka plan + eşleşen
  ikon; metin ve ikon kutunun içinde ortalanır (2+2+3 düzeni).

## 1.1.1 — 2026-09-19

- **Dururken GPS kontrol sayısı artsın:** Aynı yerde yeni harita pini
  eklenmez (spaghetti yok), ama her başarılı GPS ölçümü “GPS kontrol
  sayısı”na yazılır. Eski gün dosyaları nokta sayısından geriye uyumlu.

## 1.1.0-diag2 (düzeltme) — 2026-09-19

- **"Güncelleme yok" hatası HÂLÂ vardı — asıl sebep bulundu:** Bir önceki
  düzeltme, sürüm adının okunmasını (regex'i) düzeltti, ama uygulama
  yeni sürümün olup olmadığını hâlâ "sürüm adı birebir aynı mı" diye
  karşılaştırıyor — ve o derleme aynı "1.1.0-diag1" adıyla yayınlanmıştı.
  Yani artık doğru okunuyordu ama "zaten aynı" diye eşleşip yine
  güncelleme yok diyordu. Bu derleme adı gerçekten değişiyor
  ("1.1.0-diag2"), böylece güncelleme kontrolü artık gerçekten farkı
  görüp güncellemeyi sunacak.

## 1.1.0-diag1 (düzeltme) — 2026-09-19

- **"Güncelleme yok" hatası düzeltildi:** Uygulamanın güncelleme kontrolü,
  GitHub yayın adındaki sürüm numarasını yalnızca rakam/nokta ile bittiği
  varsayımıyla okuyordu; bir önceki derlemede eklenen "-diag1" soneki bu
  varsayımı bozup her kontrolde "zaten güncelsiniz" sonucunu veriyordu —
  aslında yeni bir teşhis derlemesi yayında olsa bile. Artık sürüm
  numarasının ardından gelen "-diag1" gibi bir etiket de doğru okunuyor.

## 1.1.0-diag1 (teşhis) — 2026-09-19

- **Hareketsizken bile örnekleme aralığı seyreltilmiyor (geçici):**
  Gerçek bir yolculukta (14,6 km, ~18 dk, 1 dk aralık seçiliyken) yalnızca
  8 nokta kaydedildiği görüldü — bu, arka plandaki gerçek örnekleme
  sıklığının seçilen aralıktan çok daha seyrek olduğunu gösteriyor.
  1.1.1'in hareket algılama mantığının geri alınmasından SONRA bile aynı
  sorun sürdüğü için, bir sonraki adım olarak `StationaryBackoff`'un
  hareketsizlikte aralığı otomatik seyreltmesi (30 sn → 1 → 3 → 5 dk)
  geçici olarak kapatıldı — böylece arka plandaki alarmın, hareket
  durumundan bağımsız olarak seçilen aralıkta gerçekten tetiklenip
  tetiklenmediği doğrudan gözlemlenebilir. Bu sadece bir teşhis sürümü;
  pil tüketimi artabilir, kalıcı bir sürüm değil.

## 1.1.0 (geri alma) — 2026-09-19

- **1.1.1'deki hareket algılama düzeltmesi de geri alındı:** 1.2.0'a
  geri almanın üzerine, arka plan/örnekleme aralığı şikayetinin
  `MovementConfirmation` mantığıyla ilgili olup olmadığını test etmek
  için 1.1.1'in "tek bir gürültülü GPS noktası artık hareket sayılmıyor"
  düzeltmesi de geri alındı — konum kaydı mantığı artık 1.1.0'daki
  haline döndü. 1.2.0'ın Gün Detayı ekranı gibi ilgisiz arayüz
  değişiklikleri yerinde kaldı. **Bilinen risk:** bu, 1.1.1'in düzelttiği
  eski hatayı geri getiriyor — hareketsizken tek bir gürültülü nokta
  yanlışlıkla "hareket" sayılıp hem aralığı sıfırlayabilir hem de
  haritada gerçek dışı, birbirini kesen çizgiler oluşturabilir.

## 1.2.0 (geri alma) — 2026-09-19

- **1.3.0 ve 1.3.1'deki tüm değişiklikler geri alındı:** Kullanıcının
  isteğiyle, arka planda konum kaydının çalışmadığı şikayetini o iki
  sürümün değişikliklerinden ayırmak için kod 1.2.0'daki haline
  döndürüldü — Günlük Detay ekranı, İstatistikler/Yardım/Ayarlar
  yenilemeleri ve dil seçimi düzeltmesi bu sürümde yok. Sürüm numarası
  görünürde 1.2.0'a döndü, ama Android'in güncelleme kuralı gereği
  içerideki sürüm kodu yine de yükseldi — telefonunuzdaki 1.3.1'in
  üzerine normal bir güncelleme gibi kurulabilir.

## 1.2.0 — 2026-09-17

- **Rotalar listesi artık tam detay ekranına açılıyor:** Bir güne
  dokunmak eskiden Günlük sekmesine geçip o günü küçük haritada
  gösteriyordu. Artık kendine ait, daha büyük bir haritayla, o günün tüm
  detaylarıyla (mesafe, son nokta, nokta sayısı, maks./ort. hız, aktif
  süre), notuyla (varsa) ve fotoğraflarıyla açılan ayrı bir ekran açılıyor
  — GPX dışa aktarma ve sıçrama temizleme de bu ekranda.
- **Rota listesinde not ikonu:** Bir günün notu varsa, o günün satırında
  dışa aktar okunun yanında küçük bir not ikonu görünüyor.

## 1.1.1 — 2026-09-17

- **Hareketsizken tek bir gürültülü GPS noktası artık "hareket" sayılmıyor:**
  1.1.0'daki hareket sensörü iyileştirmesi gerçek bir gerileme yarattı —
  evde saatlerce hareketsiz kalınsa bile, iç mekan GPS sapması (bina
  içi/çok yollu sinyal) tek bir noktayı gerçek yerden 80m'den uzakta
  gösterebiliyordu; eski kural "arka arkaya 2 uzak nokta = hareket"
  olduğundan, TAMAMEN FARKLI yönlerdeki iki ayrı gürültülü nokta bile
  "kesin hareket" sayılıp hem örnekleme aralığını hızlı ayara
  sıfırlıyordu hem de haritaya gerçek dışı, birbirini kesen çizgiler
  (harita üzerinde "patlama" gibi görünen desen) çiziyordu. Telefonu
  elden almak da (hareket sensörü ekstra bir GPS kontrolü tetiklediği
  için) bu ihtimali artırıyordu. Artık "hareket" sayılması için art arda
  gelen iki uzak nokta birbiriyle de tutarlı olmalı (yani cihaz gerçekten
  yeni bir yere yerleşmiş olmalı, rastgele sıçramamalı) — bkz.
  `MovementConfirmation`. Bu mantık hem örnekleme aralığına hem de günün
  haritaya çizilen rotasına uygulanıyor.

## 1.1.0 — 2026-09-16

- **Gün notu:** Her güne (geçmiş günler dahil) en fazla 500 karakterlik
  serbest bir not eklenebiliyor — haritanın üzerindeki gün gezici çubuğunda
  yeni bir not ikonuyla açılıyor, not varsa ikon renkleniyor. Not, o günün
  GPX yedeğinde de (`<desc>` alanında) korunuyor.
- **GPS sıçrama tespiti düzeltildi:** Eskiden tek bir hatalı GPS noktası,
  hem kendisini hem de kendisinden sonraki DOĞRU noktayı "sıçrama" olarak
  işaretliyordu (çünkü karşılaştırma bir önceki ham noktayla yapılıyordu) —
  bu da listede hangisinin gerçek hata olduğunu anlamayı zorlaştırıyordu.
  Artık her nokta, kendisinden önceki son *kabul edilmiş* noktayla
  karşılaştırılıyor (canlı kayıttaki mantıkla aynı), böylece her gerçek
  sıçrama listede yalnızca bir kez görünüyor. "Sıçramalar" penceresi de
  artık bir nokta silindikten sonra otomatik olarak yenileniyor, tek tek
  "Sıçramalar" düğmesine tekrar basmaya gerek kalmadan art arda
  temizlenebiliyor.
- **Güne fotoğraf ekleme (en fazla 3):** Fotoğraflar otomatik olarak
  küçültülüp sıkıştırılıyor (görüntüleme için ~1280px, şerit için ~320px
  küçük resim), cihaz deposunu şişirmiyor. Google Drive yedeği açıksa, bir
  günün fotoğrafları Drive'a yüklendiği doğrulandıktan sonra tam boyutlu
  yerel kopyalar silinip yalnızca küçük resim bırakılıyor — tam kalite hâlâ
  Drive'daki yedekte duruyor. Yeni telefonda "Yedekten geri yükle" fotoğrafları
  da geri getiriyor.
- **Harita varsayılan zumu bir kademe yakınlaştırıldı:** Boş/yeni bir günün
  haritası (henüz hiç nokta yokken, yalnızca anlık konum gösterildiğinde)
  artık bir kademe daha yakından açılıyor.
- **Hareketsizlik sonrası GPS gecikmesi kısaltıldı:** Uzun süre
  hareketsizken örnekleme aralığı kademeli olarak açılıyordu (ör. 1
  dakikadan 5 dakikaya); ama hareket tam bu uzun aralığın ortasında
  başladığında, sonraki GPS kontrolü aralığın tamamı geçene kadar
  tetiklenmiyor, üstüne hıza dönmek için de art arda 2 ölçüm gerektiği için
  gerçek hareketin fark edilmesi dakikalarca gecikebiliyordu. Artık
  cihazın düşük güçlü "önemli hareket" sensörü (destekleyen cihazlarda)
  hareketi algıladığı anda zamanlanmış bekleme atlanıp anlık bir GPS
  kontrolü tetikleniyor; gerçek hareketse örnekleme hemen hızlanıyor, yanlış
  alarmsa (ör. telefon elden alındı) mevcut yavaş aralık değişmeden devam
  ediyor. Bu sensörü desteklemeyen cihazlarda davranış öncekiyle aynı
  kalıyor.

## 1.0.0 — 2026-09-15

- **İlk genel yayın (Google Play):** Play sürümüne 7 gün ücretsiz deneme +
  aylık abonelik eklendi, self-update mekanizması Play politikası gereği
  Play derlemesinde kapatıldı, gizlilik politikası yayınlandı. Sideload
  (GitHub) sürümü değişmeden ücretsiz kalmaya devam ediyor.
- Hedef API düzeyi 36'ya, Play Billing kütüphanesi 8.0.0'a yükseltildi.

## 0.7.26 — 2026-09-14

- **Yedekleme yeniden kurgulandı:** Her gün artık yalnızca kendi GPX
  dosyası olarak, bir kez yedekleniyor — elle "Şimdi yedekle" ile alınan
  bir yedekten sonra otomatik yedek aynı günü tekrar yüklemiyor, ve
  otomatik yedek de elle tekrar tetiklenirse aynı günü tekrar yüklemiyor.
  Eskiden hem JSON hem GPX yükleniyor ve gün dosyası büyüdükçe tekrar
  tekrar üzerine yazılıyordu; artık ilk yedekleme o günün kalıcı,
  değişmeyen yedeği oluyor.
- **Günlük yedek artık daha güvenilir tetikleniyor:** Otomatik yedek
  önceden yalnızca GPS örneklemesine veya uygulama açılışına
  "tosluyordu" — uygulama o gün hiç açılmazsa veya arka planda
  çalışamazsa yedek de hiç alınmıyordu. Artık güncelleme kontrolündeki
  gibi, buna bağlı olmayan, her gün saat 23:00'te çalışan ayrı bir
  alarm da eklendi.
- **Geri yükleme GPX'ten çalışıyor:** Drive klasöründeki `.gpx`
  dosyaları okunup yerel kayıtlar buradan yeniden oluşturuluyor
  (uygulamanın kendi iç deposu hâlâ JSON kullanıyor, sadece Drive'a
  giden yedek formatı değişti).

## 0.7.25 — 2026-09-14

- **"Günlük" başlığı artık her dilde doğru çeviriyor:** Ana ekrandaki büyük
  gün başlığı, o günün dosyası ilk yazıldığında hangi dil aktifse o dilde
  kalıcı olarak saklanıyordu — dili sonradan değiştirseniz bile eski
  dildeki başlık ("Günlük ...") görünmeye devam ediyordu. Artık başlık
  her seferinde geçerli uygulama diline göre yeniden hesaplanıyor.
  Ayrıca tarih başlığı ve süre biçimlendirmesi (gün/ay adı, "sa/dk" gibi
  kısaltmalar) artık yeni eklenen 5 dili de kapsıyor — önceden bu diller
  sessizce İngilizce'ye düşüyordu.

## 0.7.24 — 2026-09-14

- **Gerçek karanlık tema:** Uygulamanın kendi renkleri (arka plan, kart
  zemini, başlıklar, ipucu metinleri) karanlık mod için hiç tanımlanmamıştı
  — telefon karanlık moddayken bazı metinler Android'in varsayılan açık
  renklerini kullanırken arka plan hep açık renk kalıyor, metin okunmuyordu
  (örn. Ayarlar'daki "Daily mode" başlığı, dil seçim listesi). Artık tüm
  ekranlar için ayrı bir koyu renk paleti var; karanlık modda arka planlar
  gerçekten koyulaşıyor, metinler buna göre açık renkte kalıyor.

## 0.7.23 — 2026-09-14

- **5 yeni dil eklendi:** Çince, Hintçe, İspanyolca, Fransızca ve Arapça —
  toplamda TR/EN/DE ile birlikte 8 dil. Yardım sayfasındaki dil seçici artık
  yatayda kaydırılan bir çip satırı (8 buton tek satıra sığmadığı için);
  Ayarlar'daki dil listesi de aynı 8 seçeneği içeriyor.
- **Çeviriler gözden geçirildi:** Uygulama içi "yenilikler" mesajı (build_note)
  0.7.15'ten beri güncellenmemişti, artık güncel; dil seçimi ipucu metni de
  8 dili kapsayacak şekilde yeniden yazıldı — her iki metin TR/EN/DE'de
  düzeltildi, yeni 5 dilde de eklendi.
- **Yardım sayfası genişletildi:** Hızlı başlangıç, dil, veri & gizlilik ve
  sık sorulan sorular bölümleri eklendi; mevcut bölümler daha detaylı
  anlatıldı. Tüm 8 dilde tutarlı, tam çevrilmiş içerik.

## 0.7.22 — 2026-09-12

- **Play Store yayını için altyapı:** Yeni bir `playRelease` derleme türü ve
  imzalama yapılandırması eklendi — repoya asla commit edilmeyen, yerel
  `keystore.properties` dosyasından okunan ayrı bir yükleme anahtarıyla
  imzalanıyor. Bu dosya yoksa (CI dahil her zamanki durum) yeni derleme
  türü hiç var olmuyor; mevcut sideload akışı tamamen değişmeden kalıyor.
  Play Store'a yüklenecek `.aab` şu şekilde alınır:
  `./gradlew bundlePlayRelease`.

## 0.7.21 — 2026-09-12

- **Küçük ekranlara özel sıkıştırma:** Bugün kartları ızgarasının satır
  sınırı artık ekranın gerçek yüksekliğine göre ayarlanıyor. Normal/büyük
  ekranlarda hiçbir şey değişmedi (yine 2 satıra kadar); yükseklik payı
  dar olan cihazlarda ızgara 1 satıra düşüyor, harita için daha fazla yer
  kalıyor.

## 0.7.20 — 2026-09-12

- **Günlük mod artık varsayılan olarak açık:** Ayarlar'a hiç girmemiş
  kurulumlarda uygulama artık otomatik olarak tüm günü kaydediyor —
  elle Başlat/Durdur düğmesi ve ipucu satırı bu durumda hiç görünmüyor.
  İsteyen Ayarlar'dan Günlük Modu kapatıp elle kontrole geçebilir.

## 0.7.19 — 2026-09-12

- **Harita daha uzaktan gösteriliyor:** Rota sığdırılırken bırakılan kenar
  boşluğu artırıldı, tek nokta / tek sıçrama görünümlerinin sabit zoom
  seviyeleri bir kademe düşürüldü — harita artık rotanın etrafında daha
  büyük bir alan gösteriyor, gereğinden fazla yakınlaşmıyor.

## 0.7.18 — 2026-09-11

- **Gün kartları 2 satırla sınırlandı:** 3. satıra geçince (7 kart) üst
  ızgara çok yükseliyor, haritaya yeterince yer kalmıyordu — bu da harita
  render sorununu geri getiriyordu. Izgara artık en fazla 2 satır
  yüksekliğinde; fazlası ızgaranın içinde kaydırılarak görülür, harita
  her zaman aynı boyutta kalır.
- **Kartları sürükleyip sıralama:** uzun basıp sürüklerken artık kart
  belirgin şekilde kalkıyor (büyüme + gölge) — sıralamanın çalıştığı
  net görülüyor.

## 0.7.17 — 2026-09-11

- **Gün gezici + seçili gün kartı haritanın üzerine taşındı:** Bu satırlar
  artık haritanın altında ayrı yer kaplamıyor, haritanın üzerinde yüzen
  bir katman olarak duruyor — harita her zaman tüm ayrılan alanı
  kullanabiliyor.

## 0.7.16 — 2026-09-11

- **Boş / şerit harita, kök sebep:** 0.7.12–0.7.15’teki yeniden sığdırma
  mantığı sonuçtan (harita boyutu değişince) hareket ediyordu; asıl
  sebep her açılışta ilk layout'un bugünün istatistik ızgarası ve
  günlük mod'daki başlat/ipucu satırları henüz boşken çizilmesiydi —
  harita o anda gereğinden büyük bir pay alıyor, veriler gelince
  ızgara büyüyüp harita küçülüyor, osmdroid da yeni boyutu tam
  yansıtamayıp beyaz alan + ince kiremit şeridi bırakıyordu. Artık
  ızgaranın satır sayısı (yer tutucu değerlerle) ve günlük moddaki
  başlat/ipucu görünürlüğü `onCreate`'te, ilk layout'tan önce,
  senkron olarak ayarlanıyor — harita ilk kareden itibaren doğru
  boyutta, sonradan küçülüp yeniden sığdırılması gerekmiyor.

## 0.7.15 — 2026-09-11

- **Boş / şerit harita:** İlk kamera sığdırması çoğu zaman `minHeight`
  ile oluyordu; pane büyüyünce projeksiyon güncellenmediği için uzun
  beyaz alan + altta ince kiremit şeridi kalıyordu. Boyut değişince ve
  layout oturunca kamera yeniden sığdırılıyor. Yatayda istatistikler tek
  satır.

## 0.7.14 — 2026-09-11

- **Boş harita:** Kısa MapView’da `zoomToBoundingBox` kenar boşluğu
  (96px) negatif iç boyut / NaN zoom üretiyordu → beyaz dikdörtgen.
  Kenar boşluğu harita boyutuna göre sınırlanıyor; bozuk zoom’a düşme
  koruması var. Harita kartların hemen altına alındı; bugün için tekrar
  eden gün-özet şeridi gizleniyor.

## 0.7.13 — 2026-09-11

- **ANR / boş harita (güçlü düzeltme):** Canlı GPS artık haritayı
  silip zoomlamıyor; polyline uç noktası güncelleniyor. UI disk okuması
  arka planda; aynı yerdeki örnekler yalnızca saati güncelliyor.
  DayStore süreç geneli kilit + bugün önbelleği.

## 0.7.12 — 2026-09-11

- **ANR / boş harita düzeltmesi:** GPS kaydı disk yazımını ana thread’den
  aldı; UI yenilemesi sönümlendi; her örnekte GPX yazımı kalktı; harita
  zoom animasyonu canlı güncellemede kapatıldı. Yatayda haritaya min.
  yükseklik.

## 0.7.11 — 2026-09-11

- **Gün ortası güncelleme kontrolü:** Her gün yerel saat 12:00’te sessiz
  güncelleme kontrolü (GPS kaydından bağımsız). Öğleden sonra açılış /
  örnekleme yedek olarak kaçan kontrolü tamamlar; günde bir kez.

## 0.7.10 — 2026-09-11

- **Aynı yerde üst üste nokta yok:** Sabit dururken (~80 m) yeni GPS
  ölçümü haritaya ikinci pin eklemez; son noktanın saati güncellenir.
  Aralık seyrelirken spaghetti birikmez.

## 0.7.9 — 2026-09-11

- **Sabit otururken GPS hızı:** Ev GPS titreşimi artık aralığı yeniden
  sıkılaştırmaz. Sabit çapa (~80 m) + ardışık 2 dış ölçüm şartı; tek
  sıçrama seyreltilmiş aralığı bozmaz.

## 0.7.8 — 2026-09-11

- **Tek renk kartlar:** Günlük istatistik kutuları aynı beyaz kart stili.
- **Aktif GPS alma hızı:** Etiket güncellendi (TR/EN/DE).
- **Ev GPS toleransı:** 25 m içindeki titreşim yerinde güncellenir (spaghetti
  büyümez); mesafe/aktif süre/maks. hız kısa ve yavaş segmentleri yok sayar.
  Atlama engeli kayıtta zaten açıktı; mesafe hesabında da uygulanır.
- **3. satır ortalı:** Eksik son satır yatayda ortalanır; kartlar biraz genişletildi.

## 0.7.7 — 2026-09-11

- **Tam uygulama dilleri (TR / EN / DE):** Tüm arayüz metinleri üç dilde.
  Ayarlar → Dil (sistem / Türkçe / English / Deutsch). Yardım metinleri
  uygulama dilini izler; istenirse yardım içinde dil değiştirilebilir.

## 0.7.6 — 2026-09-11

- **Üst sağ ikonlar kaldırıldı:** Marka şeridindeki GPX dışa aktar ve
  Ayarlar düğmeleri çıkarıldı (Rotalar / Daha fazla sekmelerinde zaten
  var).

## 0.7.5 — 2026-09-11

- **Günlük sabit üst / gezici alt:** Üst özet ve kartlar her zaman bugünü
  gösterir; alttaki gün okları önceki günlerin haritasını ve kompakt
  Mesafe / Son nokta / Nokta sayısı şeridini değiştirir.
- **Daraltılmış sürüklenen kartlar:** Tüm gün istatistikleri (hız/süre
  dahil) tek 3 sütunluk ızgarada; uzun basıp yer değiştirilebilir.
- **Dinamik GPS alma hızı:** Kart, ayardaki sabit değer yerine o anki
  etkili örnekleme aralığını gösterir.
- **Modern klasik palet:** Gri / mavi / kırmızı / beyaz.
- **Yedek / GPX:** Otomatik Drive yedeği takvim gününde bir kez; aynı
  boyutlu dosyalar yeniden yüklenmez. Dışa aktarım adı her zaman `.gpx`.

## 0.7.4 — 2026-09-11

- **Rotalar (Adım 4):** Kayıtlı gün listesi (mesafe / nokta / aktif süre).
  Dokununca Günlük haritasında açılır; satırdaki dışa aktar ile tek gün
  GPX; üstteki Aralık GPX ile aralık seçimi.

## 0.7.3 — 2026-09-11

- **İstatistikler (Adım 3):** Bugün / 7 gün / 30 gün / Bu ay / Tümü
  aralığında toplam mesafe, aktif gün, maks/ort. hız, aktif süre, en uzun
  gün ve günlük mesafe çubukları.

## 0.7.2 — 2026-09-11

- **Günlük sekme (Adım 2):** Marka şeridi; 2×2 sürüklenen veri kartları
  (mesafe / son nokta / nokta / GPS alma hızı); üç renkli hız-süre şeridi
  (maks / aktif süre / ort.). Harita ve gün gezici aynı.

## 0.7.1 — 2026-09-11

- **Alt navigasyon (Adım 1):** Günlük / İstatistikler / Rotalar / Daha fazla.
  Mevcut ana ekran Günlük sekmesinde; diğer iki sekme yer tutucu; Daha
  fazla’da Ayarlar, Yardım ve sürüm bilgisi.

## 0.7.0 — 2026-09-10

- **Bordo renk paleti:** Uygulama genelindeki yeşil tema bordo ağırlıklı
  bir palete geçirildi (araç çubuğu, düğmeler, rota çizgisi, başlangıç
  işareti, uygulama simgesi).
- **Yeni gün istatistikleri:** Maksimum hız, ortalama hız ve aktif sürüş
  süresi eklendi (GPS sıçramaları ve >20 dk’lık duraklamalar hesaba
  katılmaz). Haritanın üstündeki kartlar artık uzun basıp sürükleyerek
  sıralanabiliyor; Ayarlar → **Harita gün istatistikleri**’nden
  hangilerinin görüneceği seçilebiliyor.
- **Akıllı günlük yedek:** İlk tam Drive yedeği tamamlandıktan sonra
  günlük otomatik yedek artık tüm geçmişi taramıyor, yalnızca bugünün
  dosyasını kontrol ediyor.
- **Yardım ekranı:** Araç çubuğu taşma menüsüne Türkçe/İngilizce/Almanca
  arasında geçiş yapılabilen kapsamlı bir yardım ekranı eklendi.
- **Küçük düzeltmeler:** Dışa aktar simgesinin rengi (araç çubuğuyla
  uyumsuzdu) düzeltildi; "Günlük mod açıkken…" açıklama metni kaldırıldı;
  Ayarlar ekranının altına GPS kontrol hızı ve geliştirici bilgisi
  eklendi.

## 0.6.13 — 2026-09-10

- **Yedek: tekrar yükleme yok:** "Şimdi yedekle" artık yalnızca yeni veya
  değişen gün dosyalarını yükler; boyutu aynı kalan (zaten yedeklenmiş)
  dosyalar tekrar yüklenmez.
- **Yedekten geri yükle:** Ayarlar'a yeni buton — seçili klasördeki gün
  kayıtlarını telefona geri kopyalar. Yeni telefonda veya uygulamayı
  silip yeniden kurduktan sonra, önce aynı klasörü seçip bu düğmeyle
  verileri geri getirebilirsiniz.

## 0.6.12 — 2026-09-10

- **Sürekli "güncelle" isteği düzeltildi:** başarıyla kurulan güncelleme
  APK'sı diskte silinmeden kalıyordu; uygulama her açıldığında bu dosyayı
  "bekleyen güncelleme" sanıp tekrar kurulum istiyordu (sonsuz döngü).
  Artık uygulama güncellendiğinde (`MY_PACKAGE_REPLACED`) indirilen APK
  dosyası da siliniyor.

## 0.6.11 — 2026-09-10

- **Açılışta çökme düzeltildi:** güncelleme bildirimi için oluşturulan
  `PendingIntent`, Android 14+ (targetSdk 34) hedefli uygulamalarda
  implicit `Intent` ile `FLAG_MUTABLE` kullanmayı yasaklıyor —
  `IllegalArgumentException` ile her `MainActivity.onResume()`'da (yani
  her açılışta) çöküyordu. `FLAG_IMMUTABLE`'a çevrildi.

## 0.6.10 — 2026-09-10

- **CI derleme hatası düzeltildi:** `DriveFolderBackup.kt` içindeki doc
  comment'te backtick içinde geçen `` `files/days/*` `` metni, Kotlin'de
  iç içe blok yorum açıp dosyanın geri kalanını yorum içine alıyordu
  (derleme "Unclosed comment" hatasıyla düşüyordu). Bu yüzden 0.6.9 hiç
  yayınlanamadı ve `android-latest` sürümü 0.6.8'de takılı kaldı —
  telefonlar kendini güncelleyemedi. Metin düzeltildi, derleme artık geçiyor.

## 0.6.9 — 2026-09-10

- **Günlük Google Drive yedek:** Ayarlar’da klasör seç (Drive önerilir) +
  otomatik yedek aç. Günde bir kez tüm `days/*` JSON+GPX seçilen klasöre
  kopyalanır; Drive istemcisi buluta senkronlar. “Şimdi yedekle” ile elle.

## 0.6.8 — 2026-09-10

- **GPS atlama filtresi:** yeni noktalar önceki noktaya göre ~160 km/sa veya
  30 km’den fazla sıçrıyorsa kayda yazılmaz.
- **Atlama temizliği:** haritada turuncu işaretler; “Atlamalar (N)” listesi —
  satıra veya işarete dokununca noktayı siler, mesafeyi yeniden hesaplar.

## 0.6.7 — 2026-09-10

- **Güncelleme kurulumu (sıkılaştırma):** indirme bitince hem broadcast hem
  poll; kurulum her zaman denenir + “kurmak için dokun” bildirimi.
  PendingIntent URI grant (OEM) düzeltmesi. Eski sürümün indirdiği ama
  kurmadığı APK uygulama açılınca hatırlatılır.
  Not: 0.6.5 ve öncesi kendini güncelleyemez — bir kez elle 0.6.7 kurun.

## 0.6.6 — 2026-09-10

- **Otomatik güncelleme kurulumu:** indirme bitince sistem kurulum ekranı /
  “kurmak için dokun” bildirimi geliyor (Android 13+ `DOWNLOAD_COMPLETE`
  receiver + süreç ölümü yüzünden sessiz kalıyordu). Bekleyen APK uygulama
  açılınca hatırlatılıyor.

## 0.6.5 — 2026-09-10

- **Sabit nokta seyreltme:** kullanıcı aralığı taban kalır; ~25 m içinde art
  arda 3 GPS ölçümü olunca etkili aralık bir üst kademeye çıkar
  (30 sn → 1 → 3 → 5 dk). Hareket edince tabana döner — gece otururken
  sık uyanma / pil tüketimini azaltır.

## 0.6.3 — 2026-09-09

- **Seçilen gün özeti:** harita gün gezicinin altında yumuşak yeşil tonlu
  üç hücre (mesafe / son nokta / nokta sayısı). Üst blok bugünün kaydı;
  oklarla gezerken alt şerit o günü gösterir.

## Web PWA — 2026-09-09

- **DayAtlas Web (PWA)** eklendi (`web/`): Safari’den açılıp Ana Ekrana Ekle
  ile kullanılabilir. Ön planda seyrek GPS, harita, gün gezme, GPX dışa
  aktarma. Canlı adres: `https://alid67-git.github.io/DayAtlas/web/`
  (kök URL uygulamaya yönlendirir). iPhone Safari arka plan GPS’e izin
  vermez — Android’in yerini tutmaz.

## 0.6.2 — 2026-09-09

- **Harita boş durumu:** “Bu gün için kayıt yok” yarı saydam kutuda, koyu
  yazı — harita üzerinde okunur.
- **Bugüne dön:** harita gün gezicisinde, bugün dışındayken takvim ikonu.
- **Otomatik güncelleme:** `isFinishing` yüzünden RecentsHider sonrası
  sessiz indirme iptal oluyordu — `applicationContext` ile devam ediyor.
  Arka planda kurulum için “Güncelleme hazır / dokunun” bildirimi.
  Arka plan kontrolü başarısız olunca 24 saat beklemeyi bırakıyor (stamp
  check sonrasına alındı). Üst çubuk inset güçlendirildi.

## 0.6.1 — 2026-09-09

- **GPX aralık dışa aktarma:** her gün ayrı `<trk>` (tek güne yığılma
  düzeltildi); her noktada gerçek UTC `<time>` (`yyyy-MM-dd'T'HH:mm:ss'Z'`).
- **Dosya adı:** kaydet/paylaşırken ismin sonuna `.gpx` otomatik eklenir
  (alanda da `.gpx` soneki görünür).
- **Üst çubuk:** status bar (saat) ile çakışmayı önlemek için toolbar
  sistem inset kadar aşağı kaydırıldı.
- **Örnekleme aralıkları:** 30 sn / 1 dk (önerilen, yeni varsayılan) /
  3 dk / 5 dk. Eski 3/4/5 dk tercihi saniyeye taşınıyor.

## 0.6.0 — 2026-09-09

- **Harita ana ekranın altında.** Ayrı Rota ekranı kaldırıldı; OpenStreetMap
  görünümü ana ekranın alt yarısında. Oklarla önceki günlere gidilebilir.
  Üstte bugünün özeti (mesafe, son nokta, başlat/durdur) duruyor.
- **GPX dışa aktarma.** Araç çubuğundaki paylaş simgesi tek gün veya tarih
  aralığı seçtirir, dosya adını sorar, sistem paylaşım ekranından
  kaydetmeye/göndermeye açar. Aralıkta her gün ayrı `<trkseg>` olur.

## 0.5.3 — 2026-09-09

- **Görev değiştiriciden çıkarma artık görev sonlandırmayla yapılıyor.**
  Manifest `excludeFromRecents` + çalışma zamanı `setExcludeFromRecents`
  bazı OEM arayüzlerinde (özellikle Samsung One UI) tutarsız kalıyordu —
  görev arka planda hayattayken kart yine de görünebiliyordu. "Çalışan
  uygulamalar listesinde görünmeyen" uygulamaların kullandığı yöntem:
  UI tamamen arka plana geçince `AppTask.finishAndRemoveTask()` ile görevi
  kaldırmak. `RecentsHider` bunu uygulama düzeyinde yapıyor (kısa gecikme:
  izin diyaloğu titremesinde görevi bozmamak için). Sistem Ayarları / izin /
  OEM otomatik-başlat ekranlarına çıkarken görev korunuyor ki Geri ile
  dönüş çalışsın; Ana ekran / uygulama değiştiriciden çıkışta kart kalkar.
  AlarmManager + `SampleService` activity'ye bağlı değil — günlük mod
  arka plan kaydı etkilenmez. Yeniden açmak için ana ekran simgesi gerekir
  (zaten `excludeFromRecents` ile de böyleydi).

## 0.5.2 — 2026-09-08

- **Görev değiştiriciden çıkarma (`excludeFromRecents`) güçlendirildi.**
  Kullanıcı, uygulamayı görev değiştiriciden tamamen kapatıp ana ekran
  simgesinden tekrar açtıktan sonra hâlâ ara sıra tam bir kart bıraktığını
  bildirdi — aynı derlemede daha önce bu sorun görülmemişti. Manifest'teki
  statik `android:excludeFromRecents="true"` bayrağının bazı OEM
  arayüzlerinde (bu durumda muhtemelen Samsung One UI) tutarsız
  uygulandığı biliniyor. `MainActivity` artık `onCreate`/`onResume`'da
  `ActivityManager.AppTask.setExcludeFromRecents(true)`'ı da çağırıyor —
  ayrı bir kod yolu, bazı OEM arayüzlerinin statik bayraktan daha
  güvenilir bulduğu bir çalışma zamanı çağrısı. Kesin garanti değil; bu
  bir platform/OEM tutarsızlığı, README'deki otomatik-başlat/pil
  optimizasyonu notlarıyla aynı kategoride.

## 0.5.1 — 2026-09-08

- **Güncelleme kurulumu, "Bilinmeyen uygulamalar yükle" izni verilmeden
  sessizce takılabiliyordu.** Manifest'teki `REQUEST_INSTALL_PACKAGES`
  izni Android 8+'ta tek başına yetmiyor — kullanıcının bu izni DayAtlas
  için ayrıca Ayarlar'dan açması gerekiyor, ama uygulama bunu hiç kontrol
  etmiyordu: indirme bitip kurulum denendiğinde izin yoksa bazı
  cihazlarda görünür bir hata/ekran çıkmadan hiçbir şey olmuyordu.
  `UpdateInstaller` artık kurmadan önce `canRequestPackageInstalls()`'ı
  kontrol ediyor; izin yoksa (yalnızca elle "Güncellemeleri kontrol et"
  akışında — sessiz arka plan kontrolü hâlâ hiçbir şey sormuyor)
  kullanıcıyı doğrudan o izin ekranına yönlendiriyor.

## 0.5.0 — 2026-09-08

- **Rota ekranı artık gerçek bir OpenStreetMap haritası kullanıyor**
  (osmdroid), 0.4.0'daki sade-çizgi görünümün yerine. Play Services yok,
  API key yok. Harita tamamen ön plan bileşeni — yalnızca Rota ekranı
  açıkken karo indirir/çizer (`MapView.onResume`/`onPause`e bağlı), arka
  planda hiçbir şey çalışmaz; DayAtlas'ın pil profiline etkisi yok. Canlı
  konum/pusula overlay'i bilerek eklenmedi (rota ekranı bitmiş bir günü
  gösterir, GPS'i tekrar açmaz). `RoutePathView` kaldırıldı, `DayAtlasApp`
  osmdroid'in User-Agent'ını ve karo önbellek yolunu (uygulama içi, izin
  gerektirmeyen bir dizin) bir kez yapılandırıyor.

## 0.4.0 — 2026-09-08

- **Rota ekranı eklendi.** Araç çubuğundaki yeni simge, günün kaydedilen
  noktalarını sade bir çizgi olarak (harita/tile arka planı yok, tamamen
  yerel çizim — `RoutePathView`, yeni bağımlılık veya internet gerekmez)
  ekrana sığdırılmış şekilde gösteriyor. Açılışta bugünü gösterir; ok
  düğmeleriyle önceki günlere gidilebilir (o gün için kayıt yoksa boş durum
  mesajı çıkar, geleceğe gidilemez). Başlangıç noktası yeşil, son nokta
  kırmızı ile işaretleniyor.

## 0.3.0 — 2026-09-08

- **Kalıcı imzalama anahtarı eklendi (`app/dayatlas-debug.keystore`).**
  Reponun public yapılması ve sürüm numarasının artırılması self-update'i
  hâlâ çalıştırmadı — asıl sebep şuydu: `release` build tipi Android'in
  varsayılan `debug` imzalama yapılandırmasını kullanıyordu, ve o
  varsayılan anahtar her CI runner'ında yoktan var edildiği için (her
  runner'da o dosya baştan oluşturuluyor) **her CI derlemesi farklı bir
  anahtarla imzalanıyordu**. Android, mevcut kurulu uygulamayla imzası
  eşleşmeyen bir APK'yı "güncelleme" olarak kabul etmiyor — indirme
  başarıyla bitiyor ama kurulum sessizce başarısız oluyor, eski sürüm
  yerinde kalıyordu. RideAtlas/MediaAtlas'takiyle aynı çözüm: sabit,
  repoya bilerek commit edilmiş bir sideload-only keystore (Play Store'a
  yayın için değil, üretim keystore'u ayrı bir konudur). **Tek seferlik
  bedel:** telefonda hâlâ eski (rastgele anahtarla imzalı) bir sürüm
  kuruluysa, bu geçişte de imza uyuşmayacak — o yüzden bu güncellemeye
  geçerken bir kez elle kaldırıp yeniden kurmak gerekiyor
  (`files/days/*.json`/`.gpx` uygulama iç deposunda olduğu için kaldırma
  sırasında silinir — önemsiyorsan önce `adb pull` ile yedekle). Bundan
  sonraki tüm güncellemeler bu sabit anahtarla imzalanacağı için sorunsuz
  kurulacak.
- **Sürüm numarası artırıldı (0.2.0 → 0.3.0).** Bu, sıradan bir bakım
  detayı değil: CI, rolling `android-latest` release'inin adına
  `versionName`'i gömüyor (`v0.2.0` gibi) ve `UpdateChecker` de "zaten
  güncel misin" kararını tam olarak bu isim karşılaştırmasıyla veriyor.
  Önceki birkaç commit (iOS uygulaması, OEM otomatik-başlat kısayolu,
  görev değiştiriciden çıkarma) `versionName`'i artırmadan main'e gitmişti
  — yani release'in APK içeriği değişmiş olsa da adı hâlâ `v0.2.0`
  kalıyordu ve kurulu 0.2.0 sürümü kendini hep "zaten güncel" sanıp hiç
  güncelleme göstermiyordu. Sürüm sabit kaldığı sürece bu döngü kırılmaz;
  bundan sonra gerçek bir davranış değişikliği içeren her commit'te
  `versionName`/`versionCode` de artırılmalı.
- Android: güncelleme kontrolü artık yalnızca uygulama açılışında değil,
  arka planda da çalışıyor. `SampleService`'in zaten her 3–5 dk'da bir
  çalışan döngüsüne günde en fazla bir kez sessiz bir kontrol eklendi
  (`AppPrefs.lastUpdateCheckMillis`) — yeni alarm/servis yok, mevcut
  wake-lock'a biniyor. Böylece günlerce hiç açılmadan çalışan bir kurulum
  da yeni sürümü fark edip indirebiliyor (yalnızca günlük mod/manuel kayıt
  açıkken; ikisi de kapalıysa hâlâ uygulamayı açmak gerekir).
- **iOS companion app eklendi** (`ios/`): Swift/SwiftUI, Android ile aynı
  gün dosyası formatı (`days/yyyy-MM-dd.json` + `.gpx`). Arka plan
  tetikleyicisi Android'den farklı — Apple sabit zamanlı arka plan
  örneklemeye izin vermediği için `CLLocationManager` significant-location-
  change (mesafe bazlı, ~500 m) kullanılıyor; ön planda ek bir zamanlayıcı
  ile 3/4/5 dk aralığı korunuyor. Reboot sonrası devam etme için üç şart
  (Her Zaman izni önceden verilmiş, cihazın bir kez kilidi açılmış,
  uygulama force-quit edilmemiş) `ios/README.md`'de ve Ayarlar ekranında
  açıklanıyor. Henüz Xcode projesi yok; `ios/project.yml`'den XcodeGen ile
  üretiliyor. Dağıtım şimdilik ücretsiz kişisel imzalama ile Xcode'dan
  cihaza kurulum (TestFlight/App Store yok).
- Android: cihaz üreticisi biliniyorsa (Xiaomi, Huawei/Honor, Oppo/Realme,
  Vivo, Samsung, OnePlus, Meizu, Asus) Ayarlar'a doğrudan o üreticinin
  otomatik başlatma/korumalı uygulamalar ekranına götüren bir kısayol
  düğmesi eklendi (`OemAutostart`). Reboot sonrası kaydın OEM tarafından
  kesilmesi riskini azaltmaya yardımcı olur; izni açmak yine kullanıcının
  elinde.
- Android: `MainActivity` görev değiştirici (son kullanılan uygulamalar)
  ekranında artık kart bırakmıyor (`android:excludeFromRecents="true"`).
  Bu yalnızca o kalabalık listeyi temizler — bildirim, sistem konum
  göstergesi, Ayarlar'daki uygulama kaydı gibi hiçbir şeffaflık öğesi
  etkilenmez, uygulama gizlenmiyor. Bedeli: uygulamayı tekrar açmak için
  görev değiştirici yerine ana ekran simgesi kullanılmalı.

## 0.2.0 — 2026-09-07

- Klasik RideAtlas/MediaAtlas versiyon-yükseltme kurgusu eklendi: CI artık her
  main push'unda tek bir rolling `android-latest` GitHub release'ini
  (`DayAtlas.apk` içerir) güncelliyor
- Uygulama açılışta bu release'i sessizce kontrol ediyor (yalnızca release
  build'de, best-effort); yeni sürüm varsa hiç sormadan/uyarı vermeden
  indirmeye başlıyor (DownloadManager + FileProvider + sistem yükleyici).
  Android'in kendi kurulum onay ekranı yine de çıkar - bu OS kısıtı, hiçbir
  normal uygulama atlayamaz
- Ayarlar'a "Güncelleme" bölümü eklendi: mevcut sürüm etiketi + elle
  "Güncellemeleri kontrol et" düğmesi (bu, manuel akışta bulunca sorar)
- Her yeni sürümde bir kere gösterilen "Yenilikler" diyaloğu eklendi
- (Bu sürümü main'e almadan önce main'de zaten kırık olan, bizim eklediğimiz
  koddan bağımsız bir test hatası da düzeltildi: DayJsonTest, Android'in
  local-unit-test stub'ındaki org.json üzerinde patlıyordu — gerçek org.json
  kütüphanesi test bağımlılığı olarak eklendi)

## 0.1.0 — 2026-08-29

- İlk iskelet: uygulama adı DayAtlas, paket `com.dayatlas.app`
- Seyrek konum örneği (3 / 4 / 5 dk, varsayılan 5) — AlarmManager + kısa ön plan servisi + `getCurrentLocation`
- Yerel takvim gününe göre JSON + GPX dosyası (`files/days/yyyy-MM-dd.*`)
- Opsiyonel günlük mod; BOOT_COMPLETED ile sessiz devam
- Ana ekran ve ayarlar (Türkçe)
- GitHub Actions: debug + release APK
