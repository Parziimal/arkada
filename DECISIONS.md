# Kararlar (DECISIONS)

Her önemli karar, gerekçesiyle. En yenisi en altta.

### D1 — Mevcut private repo kullanıldı
`Parziimal/arkada-takip` zaten private olarak mevcuttu; yeni repo açmak yerine bu kullanıldı.
Çalışma dalı: `ccr-08a1e7d4-np27ef`. (11.12.2026: adı `Parziimal/arkada` oldu ve herkese
açıldı, D78–D79.)

### D2 — Flutter SDK kaynağı
Geliştirme makinesinde `dl.google.com` erişime kapalı olduğu için Android SDK resmî yoldan indirilemedi.
Flutter 3.41.6 + Android SDK 36 içeren `instrumentisto/flutter:3.41.6` Docker imajından SDK dosyaları
çıkarıldı. Başka bir makinede normal `flutter` kurulumu kullanılır; bunun projeye etkisi yok. (D81: Flutter 3.50.3'e geçildi.)

### D3 — Uygulama kimliği
`applicationId` / bundle id: `com.arkadatakip.app` (**D79 ile `app.arkada` oldu**). Gerçek Firebase'e geçerken Firebase konsolunda bu
kimlikle Android/iOS uygulaması eklenmeli. minSdk 23 (Firebase ve geolocator gereksinimi).
(Bugün minSdk Flutter'ın varsayılanı 24, yani Android 7.0+; D81.)

### D4 — Üç arka uç modu, tek kod: `mock` | `emulator` | `firebase`
Tüm veri kodu `FirebaseFirestore` / `FirebaseAuth` API'leri üzerine yazıldı.
- `mock` (varsayılan): `fake_cloud_firestore` + `firebase_auth_mocks` ile uygulama içinde çalışır;
  seed kullanıcılar ve hareket eden sahte arkadaşlar uygulamanın içinde üretilir. Telefona APK'yı
  kurup hiçbir sunucu olmadan tüm özellikleri denemek mümkün.
- `emulator`: Firebase Emulator Suite (Auth + Firestore). Seed ve hareket simülatörü Node scriptleri.
- `firebase`: gerçek proje. Geçiş sadece `.env` değişikliği.
Gerekçe: "gerçek Firebase'e geçiş sadece config değişikliği olsun" şartı + emulatörü telefondan
erişilebilir kılmak (aynı ağ, IP ayarı) zahmetli olduğu için sıfır kurulumlu bir demo yolu da sunmak.

### D5 — Gizli/ortam ayarları: `.env` + `--dart-define-from-file`
`.env` dosyası `flutter run --dart-define-from-file=.env` ile okunur (Flutter 3.19+ `.env` biçimini
destekler). Asset olarak paketlenmez; `.env` gitignore'da, `.env.example` repoda. Değer yoksa
güvenli varsayılanlara (mock arka uç, düz çizgi rota) düşülür. Not: derleme zamanında gömülen her
anahtar APK'dan çıkarılabilir; ORS anahtarı ücretsiz/kota sınırlı olduğu için demo için kabul
edilebilir. Üretimde bir proxy (kendi OSRM sunucun ya da Cloud Function) önerilir.

### D6 — Firebase yapılandırması `.env`'den
`flutterfire configure` ile üretilen `firebase_options.dart` yerine `FirebaseOptions` değerleri
`.env`'den okunur (FIREBASE_API_KEY, FIREBASE_PROJECT_ID, ...). Böylece repo'da hiçbir proje
anahtarı bulunmaz ve geçiş gerçekten sadece config değişikliği olur. `google-services.json` /
`GoogleService-Info.plist` gerekmez (Dart tarafında `Firebase.initializeApp(options:)`).
Emulator modu `demo-arkada` proje kimliğini kullanır (demo- öneki emulatörün gerçek proje
gerektirmeden çalışmasını sağlar).

### D7 — Profil fotoğrafları Firestore'da base64
Firebase Storage, Ekim 2024'ten beri yeni projelerde Blaze (ücretli) plan istiyor. Spark planında
kalmak için fotoğraf 128 px'e küçültülüp JPEG/base64 olarak `users/{uid}.photo` alanında tutuluyor
(~10-20 KB). Fotoğraf yoksa isim baş harfli renkli avatar üretilir.

### D8 — Arkadaşlık modeli ve onay
İstek `friendRequests/{from}_{to}` belgesi. Arkadaşlık belgeleri (`users/{a}/friends/{b}` ve tersi)
SADECE alıcı tarafından ve SADECE bekleyen istek varken oluşturulabilir (kural ile zorunlu). Böylece
karşı taraf kabul etmeden hiçbir konum görünmez. Her arkadaşlık belgesinde `shareLocation`
alanı vardır: "bu kişi benim konumumu görsün mü" — ayarlardaki görünürlük ekranı bunu değiştirir.

### D9 — Konum okuma kuralı belge bazında
`locations/{uid}` okuması `exists(users/{uid}/friends/{okuyan}) && shareLocation == true`
koşuluna bağlı. Firestore sorguları bu tür kurallarla filtrelenemediği için istemci her arkadaşın
konum belgesini ayrı ayrı dinler (küçük arkadaş grupları için ucuz ve basit).

### D10 — Buluşmada ETA'yı herkes kendisi yayınlar
Buluşma katılımcıları birbirinin arkadaşı olmayabilir; bu yüzden birbirlerinin konumunu okuyamazlar.
Her katılımcı kendi mesafe/ETA bilgisini `meetups/{id}.progress.{uid}` alanına yazar; kural sadece
kendi anahtarını değiştirmesine izin verir. Gizlilik korunur, liste herkes için dolu olur.

### D11 — State management: Riverpod
Basit `Provider`/`StreamProvider`/`Notifier` kullanımı; kod üretimi (build_runner) yok.

### D12 — Navigasyon: Navigator (go_router yok)
Ekran sayısı az; ek bağımlılığa gerek görülmedi.

### D13 — Konum: geolocator, Android ön plan servisi ile arka plan
`geolocator`'ın Android foreground service bildirimi ile uygulama arka plandayken konum akışı
devam eder; iOS'ta `allowBackgroundLocationUpdates` + `UIBackgroundModes: location`. Uygulama
tamamen kapatılırsa (swipe-kill) paylaşım durur — demo için kabul edildi (README'de yazıyor).
İzinler iki adımda, her adımdan önce açıklama diyaloğu ile: önce "uygulama kullanılırken",
sonra (kullanıcı isterse) "her zaman". Android 11+ kuralı gereği arka plan izni ayrı istenir.

### D14 — Pil dostu yükleme politikası
`UploadPolicy` saf fonksiyon (test edilebilir): hareket varken ~15 sn / 20 m, araçta ~10 sn,
2 dk'dan uzun süredir hareketsizse 5 dk'da bir "hâlâ buradayım" yazımı. Konum akışında da
`distanceFilter` kullanılır. (D59: 10 dk'ya çıktı, hareketsizlik yarıçapı GPS doğruluğuna göre
büyüyor.)

### D15 — Harita stili kod içinde üretiliyor
Pastel stil JSON'u `MapStyleBuilder` ile üretiliyor. Karo kaynağı tek parametre
(`TileSource.openFreeMap()` veya `TileSource.pmtiles('file:///...')`). Bina yüksekliği OpenMapTiles
`render_height` alanından (OSM `height` veya `building:levels × ~3.66 m`), yoksa 6 m varsayılan.
Yürüyüş modunda `fill-extrusion` görünür ve kamera 60° eğik; normal/araç modunda 2D.

### D16 — Rota servisi soyut
`RouteService.route(from, to, mode)`. ORS (`foot-walking`, `driving-car`), OSRM (aynı arayüz, kendi
sunucun için), düz çizgi fallback (yürüyüş 5 km/s, araç 40 km/s ortalama). `FallbackRouteService`
birincil servis hata verirse düz çizgiye düşer ve arayüzde "yaklaşık" etiketi gösterilir.

### D17 — Kotlin 2.4.10 / AGP 8.13.2
`firebase-auth 25` Kotlin 2.4 meta verisiyle derlenmiş; Flutter şablonundaki Kotlin 2.2.20 ile derleme
hatası veriyordu. `kotlinOptions.jvmTarget` yerine `compilerOptions` DSL'ine geçildi (Kotlin 2.4'te zorunlu).

### D18 — Android'de cleartext trafiğe izin
> D39 ile değişti: release'de HTTP yalnız emulator adreslerine.

Firebase Emulator HTTP (şifresiz) konuştuğu için `android:usesCleartextTraffic="true"` açık.
Harita, ORS ve gerçek Firebase zaten HTTPS. Mağazaya çıkmadan önce kaldırılmalı ya da
`network_security_config` ile sadece emulator IP'sine daraltılmalı (BLOCKERS'ta).
**Güncelleme: D39 ile daraltıldı.**

### D19 — Mock modda sahte arkadaşlar kullanıcının yanına taşınır
Seed merkezi Kadıköy. Telefonun konumu merkezden 20 km'den uzaksa sahte arkadaşlar ve buluşma
pini bir kez kullanıcının konumunun etrafına taşınır; demo her şehirde denenebilir.
Emulator simülatöründe aynı iş `npm run simulate -- --lat .. --lng ..` ile yapılır.

### D20 — Avatarlar tek GeoJSON kaynağında sembol olarak
Her kişi için ayrı annotation yerine tek bir GeoJSON kaynağı + `icon-image: ["get","icon"]`
kullanılıyor. Avatar PNG'leri `dart:ui` ile çiziliyor (fotoğraf / emoji / baş harf, pastel arka
plan, beyaz kenarlık). Görsel sadece profil değişince yeniden üretilir; konum güncellemesi yalnızca
kaynağı günceller (performans ve pil).

### D21 — Arkadaş konum dinleyicisi paylaşım belgesine bağlı
`locations/{uid}` dinleyicisi, arkadaşın `users/{arkadaş}/friends/{ben}.shareLocation` alanı true
olduğu sürece açık tutulur. Firestore izin hatası dinleyiciyi kapattığı için, arkadaş paylaşımı
kapatıp açtığında dinlemenin kendiliğinden geri gelmesi bu şekilde sağlandı.

### D22 — Buluşma davetlilerinin arkadaş olup olmadığı kuralda doğrulanmıyor
Firestore kurallarında liste üzerinde döngü yok. Arkadaş olmayan birini davet etmek ona sadece
buluşma noktasını ve sahibinin adını gösterir; kimsenin konumu açığa çıkmaz. Kabul ettikten
sonra paylaşılan bilgi sadece kişinin kendi yazdığı mesafe/ETA'dır. Davetli sayısı 20 ile sınırlı.

### D23 — Kural testleri Node'da
`@firebase/rules-unit-testing` resmî olarak JS için. Testler `node:test` ile yazıldı (ek test
framework'ü yok) ve `firebase emulators:exec` ile Firestore emulator'ü içinde çalışıyor.

### D24 — Release APK debug anahtarıyla imzalı
> D26, D27 ve D48 ile değişti: demo APK kalıcı anahtarla, mağaza derlemesi yükleme anahtarıyla
> imzalanır (D61).

Yakın çevreye dağıtılacak test sürümü için yeterli. Play Store için kendi keystore'un gerekir
(README'de adımlar).

### D25 — `fake_cloud_firestore` yamalı kopya (third_party/)
İlk release APK telefonda "`MockPlatformInterfaceMixin` is not intended for use in release builds"
hatasıyla açılmadı: `FakeFirebaseFirestore()` kurucusu global `FieldValueFactoryPlatform.instance`
değerine test amaçlı mixin taşıyan bir sınıf atıyor ve Flutter buna release'de izin vermiyor
(testler debug modda çalıştığı için yakalanmadı). Paket `third_party/fake_cloud_firestore`
altına lisansıyla kopyalandı; o sınıf resmî `FieldValueFactoryPlatform`'dan türetildi
(ARKADA_PATCH.md). Regresyon testi: `test/demo/release_safety_test.dart`.
Uzun vadede mock modu Firestore'dan bağımsız bir bellek-içi repo katmanıyla değiştirmek de bir seçenek.

### D26 — CI demo APK'sı ayrı uygulama kimliğiyle: `com.arkadatakip.app.demo` ("Arkada Demo")
> D79 ile kimlik `app.arkada.demo` oldu.

İkinci APK telefonda "Uygulama yüklenmedi" dedi. Sebep: CI her çalıştırmada yeni bir makinede,
o makinenin rastgele ürettiği debug anahtarıyla imzalıyordu; Android aynı paket adına farklı
imzalı bir güncellemeyi reddeder (`INSTALL_FAILED_UPDATE_INCOMPATIBLE`). Telefondaki eski
"Arkada"nın anahtarı artık yeniden üretilemez. Bu yüzden CI'ın demo APK'sı
`ARKADA_DEMO_APP=true` ile ayrı bir kimlik ve "Arkada Demo" adıyla derleniyor: eski uygulama
silinmese bile yanına kurulur. Normal derlemeler (`flutter run/build`, gerçek Firebase) yine
`com.arkadatakip.app` kullanır; Firebase'e kayıtlı paket adı değişmez.
Ayrıca sürüm kodu = CI çalıştırma numarası (her APK bir öncekinin üstüne güncelleme olarak kurulur).

### D27 — Sabit imza anahtarı: CI önbelleği (+ isteğe bağlı gizli değişkenler)
> D48 ile kalıcı anahtar gizli değişkenlere taşındı; D78 ile önbellekteki anahtar kaldırıldı.

Anahtar repoya konmaz (kural: gizli bilgi commit edilmez). İlk çalıştırmada rastgele şifreli
bir anahtar (`keytool`, şifre `openssl rand`) üretilip GitHub Actions önbelleğinde
(`arkada-ci-keystore-v2`) saklanıyor; Gradle'a açıkça `ARKADA_KEYSTORE_*` ortam
değişkenleriyle veriliyor. İlk denemede AGP'nin varsayılan debug anahtarını önbelleğe almıştım;
APK imzaları yine de çalıştırmadan çalıştırmaya değişti (AGP o dosyayı kullanmadı). Bu yüzden
CI artık APK'nın imzasını seçilen anahtarın parmak iziyle karşılaştırıyor (eşleşmezse iş
kırılır) ve e2e işi bir önceki çalıştırmanın APK'sının üstüne yenisini kurmayı deniyor.
Önbellek 7 gün hiç kullanılmazsa silinebilir; kalıcı çözüm `ARKADA_KEYSTORE_BASE64`,
`ARKADA_KEYSTORE_PASSWORD`, `ARKADA_KEY_ALIAS`, `ARKADA_KEY_PASSWORD` gizli değişkenleri
(README'de adımlar). Bu oturumdan gizli değişken yazma API'sine erişilemediği için önbellek yolu seçildi.

### D28 — Gerçek Android emülatöründe uçtan uca test (CI) ve sonuçların loga yazılması
Haritanın gerçekten çizildiği birim testleriyle kanıtlanamaz. CI'a `e2e` işi eklendi:
KVM'li Android 14 emülatöründe (1) kurulum hatasının birebir tekrarı (eski CI #3 APK'sı
yüklüyken CI #5 ve yeni demo APK), (2) indirilecek RELEASE APK'nın gerçek GPS/izinlerle duman
testi + ekran görüntüsünün piksel analizi, (3) `integration_test/app_test.dart`: MapLibre'ye
"ekranda hangi katmandan kaç öğe çizili" diye sorarak karoların, avatarların, 3B binaların,
rota çizgisinin ve buluşma iğnesinin çizildiğini doğrular; tüm akışları gezer.
Ekran görüntüleri ve rapor hem artifact olarak hem de (küçültülmüş, base64) iş loguna yazılır;
bu oturumdan artifact indirilemediği için sonuçlar `scripts/ci/extract_from_log.py` ile logdan okunur.

### D29 — Android'de harita avatarları yerel CPU Canvas'ıyla çiziliyor
Emülatördeki ilk ekran görüntülerinde arkadaş avatarları ya hiç görünmüyordu ya da beyaz bir
daire + siyah halka olarak çıkıyordu. Sebep: avatar PNG'leri Flutter'ın GPU'daki ekran dışı
çizimiyle (`Picture.toImage`, Impeller/OpenGL ES) üretiliyordu; bazı GPU'larda yarı saydam
boyalar opak, pastel zemin ve emoji eksik çıkıyor. Telefonların bir kısmında da aynı sürücü
hataları olabileceği için Android'de avatar ve buluşma iğnesi artık `AvatarPainter.kt`
(Android `Bitmap` + `Canvas`, tamamen CPU) ile çiziliyor ve `arkada/avatar` kanalıyla PNG
olarak Dart'a veriliyor. iOS'ta ve testlerde Dart çizimi kalıyor (aynı görünüm). Entegrasyon
testi avatarı cihazda üretip PNG'yi saf Dart ile çözüyor (GPU'ya dokunmadan) ve köşe
saydamlığını, kenarlığı, pastel zemini, emoji/baş harfi ve siyah leke olmadığını denetliyor.

### D30 — Emülatör testleri iki paralel işte; imza önbelleği zamanlanmış işle canlı tutuluyor
> İmza önbelleği ve onu canlı tutan iş D78 ile kaldırıldı; paralel işler geçerli.

GitHub'ın ücretsiz Linux makinesi (2 çekirdek, 7 GB) Gradle'ın 8 GB'lık daemon'ı + emülatör +
Firebase emulator'ünü birlikte kaldıramadı ("runner received a shutdown signal"). Gradle
belleği CI'da 2 GB'a indirildi (daemon kapalı), 6 GB takas alanı eklendi ve Firebase emulator
akışı ayrı bir matris işine (`suite: [main, firebase]`) taşındı. İmza anahtarı önbelleği
7 gün kullanılmazsa silindiği için `keystore-keepalive.yml` iki günde bir önbelleği okuyor;
böylece uzun süre push olmasa da sonraki demo APK'lar telefondakinin üstüne kurulabiliyor.

### D31 — Harita güncellemeleri sıralı ve ekran kapanırken güvenli; uzun basma, klavye, geri tuşu
Emülatör testi gerçek bir hata yakaladı: navigasyon ekranı kapanırken yarım kalan rota
güncellemesi yerel haritaya ulaşıyor, eklenti `MAP_NOT_READY` fırlatıyor ve hata yakalanmıyordu.
`MapLayers` artık işlemleri sırayla çalıştırıyor (aynı anda gelen iki güncelleme birbirine
karışmıyor), ekran kapanınca (`dispose`) kalanları atlıyor ve yerel haritanın hatalarını
çökmeye dönüştürmüyor; kamera hareketleri `safeCamera` ile aynı şekilde korunuyor.
Ayrıca:
- Arkadaşın avatarına ya da buluşma iğnesine **uzun basmak onu açar**; yalnızca boş yere uzun
  basmak buluşma oluşturur (yavaş telefonda kısa dokunuş uzun basmaya dönebiliyordu).
- Harita ekranları klavye açılınca **küçülmüyor** (`resizeToAvoidBottomInset: false`); formlar
  klavye boşluğunu kendileri bırakıyor. Yerel haritayı her klavye açılışında yeniden boyutlamak
  pahalıydı ve emülatörde haritanın alt kısmını boş bırakıyordu.
- Kök ekranda **geri tuşu uygulamayı kapatmıyor, arka plana alıyor** (Android 12+'nın kendi
  davranışı); harita ve canlı akışlar korunuyor, geri dönüş anında oluyor.
- Avatarlar ~24 dp yerine ~37 dp (haritada belirgin, parmakla rahat dokunulur).

### D32 — Emülatör testinde iki GPU modu ve gerçek dokunuşlar
GitHub makinesinde GPU yok; emülatör yazılımsal GPU kullanıyor:
- `-gpu swangle` (SwiftShader + ANGLE): avatarlar ve sokak/mahalle adları dahil her şey
  ekranda çiziliyor.
- `-gpu swiftshader_indirect`: MapLibre'nin yazı/simge katmanları ekrana çizilmiyor (sorgu
  sonuçları doğru; gerçek telefonda bu kusur yok).
Bu yüzden ana iş (kurulum, izin akışı, mock akışlar, release APK) `swangle` ile, Firebase
emulator işi `swiftshader_indirect` ile koşuyor; iki farklı GPU yolu da sınanmış oluyor.
"Arka plandan dönünce harita yeniden çiziliyor mu" kontrolü her iki işte de ekran
görüntüsünün piksel analiziyle zorunlu. (Önceki sürümde dönüşteki boş haritayı swangle'ın
EGL kusuruna bağlamıştım; asıl sebep D33'teki MapLibre/sanal ekran etkileşimiymiş.)
Haritaya dokunma ve uzun basma testleri `adb shell input` ile gerçek Android dokunuşlarıyla
yapılıyor (sahte test dokunuşlarının zaman damgası 0 olduğu için yerel harita onları uzun
basma sanıyordu); gerçek dokunuş olmazsa zaman damgalı sahte dokunuşa düşülüyor.

### D33 — Android'de harita TextureView'a çiziliyor (`MapLibreMap.useHybridComposition = true`)
> D36 ile değişti: harita gerçek Hybrid Composition ile gömülüyor.

Sorun: uygulama arka plandan dönünce harita bazen boş kalıyordu; CI'da release APK'da da
görüldü (run 15). Sebep iki kütüphanenin birleşimi:
1. maplibre_gl'in varsayılanı SurfaceView. Flutter SurfaceView'ı doku olarak alamadığı için
   haritayı bir "sanal ekran"da (Virtual Display) tutuyor ve Android 14 ve öncesinde
   uygulama HER öne geldiğinde (izin diyaloğundan dönüş dahil) görünümü yeni bir sanal ekrana
   taşıyor (`PlatformViewsController.onResume` → `VirtualDisplayController.resetSurface`).
   Android 11 ve öncesinde klavye açılıp harita boyu değişince de aynı taşıma oluyor.
2. MapLibre (13.5) görünüm pencereden ayrılınca yerel çizicisini sıfırlıyor ve bu sırada
   "yeniden çiz" bildirim bağlantısını (renderer observer) da siliyor; yeni pencerede kurulan
   çizici bu bağlantı olmadan çalışıyor. Sonuç: dönüşte harita bir kez (çoğunlukla yalnız zemin
   rengiyle) çiziliyor, karolar yüklense de kendiliğinden yenilenmiyor; ancak kamera ya da
   veri değişince düzeliyor.
Çözüm: `main.dart`'ta `MapLibreMap.useHybridComposition = true`. Adına rağmen bu, haritayı
TextureView'a çizdiriyor; Flutter onu sanal ekran olmadan doku katmanı (TLHC) olarak
birleştiriyor, görünüm hiç taşınmıyor, MapLibre'nin çizicisi korunuyor. Bedeli biraz daha
fazla GPU işi; harita ekranları için kabul edilebilir. iOS'ta etkisi yok. Doğrulama: CI'da
hem mock akış testinde hem release APK'da "arka plana git → geri gel → ekran görüntüsünün
piksel analizi" ve yerel haritadan yol/avatar sorgusu.
**Güncelleme:** D36 ile yerini Hybrid Composition'a bıraktı (bu modda bir alt pencere
kapanınca harita görüntüsü donuyordu).

### D34 — Buluşma iğnesi başlığı sığmasa da görünür (`textOptional: true`)
Sorun (CI run 18, Firebase işi): yeni buluşma oluşturulunca haritada iki iğneden yalnız biri
kalıyordu. MapLibre'de ikon + yazı taşıyan bir sembolün yazısı başka bir sembolle çakışırsa,
`text-optional` kapalıyken (varsayılan) ikon da gizlenir (`placement.cpp`: "placeText =
placeIcon = placeText && placeIcon"). Yan yana iki buluşmada ya da bir arkadaşın adının
yanında iğne böylece kayboluyordu; kamera/konum biraz farklı olunca sorun da gelip gidiyordu.
Çözüm: buluşma katmanında `textOptional: true` (kişi katmanında zaten açıktı). İğne her zaman
çizilir, çakışırsa sadece başlığı saklanır; başlık iğneye dokununca açılan kartta zaten var.
Test artık yeni buluşmanın başlığını haritadaki iğneler arasında arıyor ve görünen iğnelerin
adlarını rapora yazıyor.

### D35 — Arka planda paylaşım kesilmez: konum akışı arka plandayken yeniden kurulmaz
Sorun (CI run 18, release APK): uygulama arka plandayken ~1 dk sonra konum paylaşımı
duruyordu. `LocationTracker` dakikada bir "hareketsiz mi" diye bakıp mesafe filtresini
değiştirmek için konum akışını kapatıp yeniden açıyordu. Akış kapanınca geolocator ön plan
servisini durduruyor, yeniden açarken `startForeground` çağırıyor; Android 12+ bunu arka
plandaki uygulama için reddediyor (`ForegroundServiceStartNotAllowedException`). Sonuç: servis
ve bildirim gidiyor, konum güncellemesi gelmiyor, arkadaşlar eski konumu görüyor.
Çözüm:
- Akış yalnız uygulama **ön plandayken** yeniden kurulur (`appInForeground()`). Arka planda
  mevcut akış (10 m ya da 30 m filtreyle) olduğu gibi sürer; filtre değişikliği ön plana
  dönünce ilk dakikada yapılır. Akış hata verirse de ön plana dönünce yeniden kurulur.
- iOS: arka planda paylaşırken `pauseLocationUpdatesAutomatically: false`. iOS hareketsizlikte
  güncellemeleri kendisi durdurursa arka plandaki uygulama onları yeniden başlatamıyor
  (kullanıcı uygulamayı açana kadar paylaşım donardı). Bedeli: iOS'ta arka planda biraz daha
  fazla pil; güvenilirlik öncelikli.
Test: `test/state/location_tracker_test.dart` (arka planda akış sayısı değişmiyor, ön plana
dönünce yeni filtreyle kuruluyor; eski kodla başarısız oluyor). CI'daki release APK duman testi
de "arka plana geçince konum servisi sürüyor mu" diye bakıyor.
CI'daki izin betiği de sağlamlaştırıldı: "Allow all the time" dokunuşu yavaş emülatörde
kaybolabiliyordu; artık seçimin gerçekten yapıldığı doğrulanıyor, gerekirse yeniden dokunuluyor.

### D36 — Android'de harita gerçek Hybrid Composition ile gömülüyor
Sorun (CI run 17–20 ekran görüntüleri): D33'teki TextureView modunda (Flutter "TLHC") bir
alt pencere kapandıktan sonra haritanın ekrandaki görüntüsü donuyordu. Örn. yeni buluşma
oluşturulunca harita sorgusu iğneyi buluyordu ama ekranda iğne yoktu, botlar da yerinde
sayıyordu; başka sayfaya gidip dönünce düzeliyordu. Önceki testler bunu yakalamıyordu, çünkü
haritanın "ne çizdiğini" MapLibre'ye soruyorlardı; ekranda ne göründüğüne bakmıyorlardı.
Seçenekler:
1. TextureView (D33): öne dönüş sorunu yok ama pencereden sonra görüntü donuyor.
2. Sanal ekran (eklentinin varsayılanı): iğne görünüyordu (run 16) ama öne dönüşte harita boş
   kalıyordu (D33).
3. **Hybrid Composition** (Flutter'ın `initExpensiveAndroidView`): MapLibre'nin SurfaceView'ı
   gerçek bir Android görünümü olarak ekranda durur; Flutter arayüzü üstüne ayrı katmanlarda
   çizilir. Görünüm hiçbir zaman taşınmaz ya da kopyalanmaz: ne öne dönüşte boş kalma ne de
   pencereden sonra donma oluşabilir. Bedeli: harita ekranı açıkken Flutter arayüzünün
   çizimi biraz daha pahalı (Google Haritalar eklentisinin de sunduğu mod).
Seçim: 3. maplibre_gl 0.27.1 bu modu sunmadığı (`useHybridComposition` adına rağmen 1'i
seçiyor) için `lib/features/map/android_map_view.dart`'ta eklentinin platform sınıfından
türeyen küçük bir sınıf (`HybridCompositionMapLibre`) yalnız Android'de görünümü bu modla
kuruyor; geri kalan her şey eklentinin kendi kodu. Yedek: `--dart-define=MAP_VIEW=texture`
(1) ya da `virtual` (2) ile derlenebilir.
(D84: maplibre_gl 0.28 bu modu `androidView` seçeneğiyle kendisi sunuyor; özel sınıf kalktı.)
Test: CI artık haritayı ekran görüntüsünden de doğruluyor. Test, yeni iğnenin ekranda
nereye çizilmesi gerektiğini hesaplayıp bildiriyor (`E2E_PIN`); `scripts/ci/pin_check.py` o
noktanın üstünde iğnenin pembe damlasını sayıyor (kendi avatarımın pembe halkası ve diğer
iğneler sayılmıyor). Run 20'nin donmuş karesinde 0 pembe piksel buluyor (hata), düzgün karede
~600 (geçti). "Arka plandan dönünce harita çiziliyor mu" kontrolleri de sürüyor.
Run 21 (bu modla ilk çalıştırma): yeni iğne pencere kapanır kapanmaz ekranda (897 pembe
piksel), harita canlı, arka plandan dönüş ve release APK testleri geçti. GPU'suz CI
emülatöründe bu mod ~1,5-2 kat yavaş (Flutter arayüzünü Android de çizdiği için; yazılımsal
çizimde bir kare 1-3 sn): izin akışı testinin 45 sn'lik beklemesi yetmedi, bekleme süreleri
genişletildi (gerçek telefonun GPU'sunda bu ek iş milisaniyeler sürer). Harita bu modda
kendi GPU iş parçacığından doğrudan ekrana çizildiği için kaydırma da daha akıcı olmalı.
Run 22: izin akışının bütün kontrolleri geçti; test yalnızca bitişte, CI'ın sistem
pencerelerine dokunan uiautomator betiğinin açtığı erişilebilirlik bağlantısı yüzünden Flutter
test çerçevesince düşürüldü ("SemanticsHandle açık kaldı"). Artık test sonunda betik
durduruluyor ve bağlantının kapanması bekleniyor. Aynı çalıştırmada GitHub makinesine NDK
arşivi bozuk indi; CI artık NDK'yı derlemeden önce kuruyor, bozulursa yeniden deniyor
(`scripts/ci/ensure_ndk.sh`).

### D37 — Arkadaş bulma gizli: e-posta/telefon profilde yok, kullanıcılar listelenemez
Güvenlik denetiminde (gece çalışması) üç ciddi sorun bulundu:
1. `users` koleksiyonunu giriş yapmış **herkes listeleyebiliyordu**; profilde e-posta ve telefon
   vardı. Yani tek bir sorguyla bütün kullanıcıların e-posta ve telefonları çekilebiliyordu.
2. Profildeki e-posta/telefonu istemci kendisi yazıyordu; kimse doğrulamıyordu. Biri profiline
   başkasının e-postasını yazıp, onu arayan arkadaşlarının karşısına onun yerine çıkabiliyordu.
3. Arama (`where email ==`) listelemeye dayandığı için kuralla kısıtlanamıyordu.

Seçenekler: (a) aramayı Cloud Function'a taşımak (Blaze planı gerekir, Spark'ta yok);
(b) ayrı, listelenemeyen bir arama dizini; (c) aramayı tamamen kaldırıp davet bağlantısı.
Seçim: **(b)**. Davet bağlantısı/QR yol haritasında (GELISTIRME_PLANI.md).
- `users/{uid}` artık yalnızca herkese açık profil: isim, fotoğraf, emoji, renk, hayalet.
  E-posta ve telefon **Firestore'da hiç tutulmuyor**. Kendi iletişim bilgim oturumdan
  (`AuthUser`) okunuyor. Profil uid ile tek tek okunabiliyor (`get`); `list` kapalı.
- `lookup/{anahtar}` = `{uid}`. Anahtar `e_` + sha256(küçük harf e-posta) ya da
  `p_` + sha256(E.164 telefon). Aynı hesap üç yerde aynı: `lib/data/models/contact_lookup.dart`,
  `firestore.rules`, `firebase/scripts/common.mjs`; testler aynı sabit değerleri doğruluyor.
- Kural, anahtarı **Firebase Auth jetonundaki** e-postadan/telefondan kendisi hesaplıyor
  (`hashing.sha256`). Yani yalnızca o e-postanın/telefonun gerçek sahibi kendi uid'ini
  yazabiliyor. E-posta için ayrıca `email_verified == true` şart: doğrulanmamış e-postayla kimse
  seni bulamaz. Telefon girişi zaten SMS ile doğrulanmış.
- Arama: tam e-posta/telefon → anahtar → `get` → uid → profil. Listeleme yok, tahminle tarama
  zor. Not: özet yalnızca açık metin saklamamak içindir. Telefon numaraları az olduğundan
  özetten geri bulunabilir. Asıl koruma listelemenin kapalı olması.
- E-postayla kayıtta doğrulama e-postası otomatik gidiyor. Ayarlarda "E-postan doğrulanmadı"
  satırı var: "Bağlantı gönder" ve "Doğruladım". İkincisi jetonu yeniler ve kaydı yazar.
- Eski profillerdeki e-posta/telefon alanları her profil yazımında siliniyor (kural artık bu
  alanları kabul etmiyor).
- Kalan risk: Firebase'de doğrulanmamış bir hesap başkasının e-postasıyla açılabiliyor. Bu kişi
  yine de aranamaz, ama asıl sahip o e-postayla kayıt olamaz. Çözümü Firebase konsolunda
  "e-posta numaralandırma korumasını" açık tutmak ve gerektiğinde destekle hesabı kapatmak.
  Bkz. GELISTIRME_PLANI.md.
Doğrulama: 35 kural testi (listeleme reddi, taklit reddi, doğrulanmamış e-posta reddi) ve gerçek
Auth emulator jetonlarıyla bir istemci betiği. Betik demo kullanıcısının kendi kaydını yazdığını,
başkasınınkini yazamadığını, aramanın e-postasız profil döndüğünü ve listelemenin reddedildiğini
gösterdi.

### D38 — Hesabı silme ve çıkışta konumun silinmesi
Uygulamada hesap silme yoktu; kural profil silmeyi tamamen kapatıyordu. Bu hem KVKK/GDPR'ın
"unutulma hakkı" hem de Google Play / App Store'un "uygulama içinden hesap silme" şartı için
zorunlu. Ayarlar → **Hesabımı sil**:
1. Onay penceresi silinecekleri tek tek sayıyor.
2. Firebase hesabı silmek için son birkaç dakikada giriş yapılmış olmasını istiyor. Bu, veriler
   silinmeden **önce** kontrol ediliyor; yoksa "Önce yeniden giriş yap" penceresi çıkıyor. Böylece
   veriler silinip Auth hesabının silinemediği yarım durum oluşmuyor.
3. `AccountRepository.deleteAllData` önce bütün listeleri **sunucudan** okuyor (çevrimdışıysa hemen
   hata verir, önbellekteki eksik listeyle yarım silme olmaz). Sonra sırayla siliyor: konum →
   arkadaşlıklar (iki taraf) → gelen/giden istekler → sahibi olduğum buluşmalar (davetli
   olduklarımdan ayrılıyorum) → arama kayıtları → profil. Sonunda Auth hesabı siliniyor.
4. Kurallar buna izin verecek şekilde genişletildi: profil sahibince silinebiliyor; davetli
   buluşmadan kendini (davetliler/katılımcılar/ETA) çıkarabiliyor, başkasını çıkaramıyor.
Çıkış yapınca da son konum siliniyor: arkadaşlar kişiyi eski bir yerde "donmuş" görmüyor.
Çevrimdışıysa çıkış 3 sn'den fazla beklemiyor; silme kuyrukta kalıyor.
Bilinen sınır: başkasının tarafında kalmış tek yönlü bir arkadaşlık belgesi (normalde oluşmaz)
silinemiyor. Tam temizlik için Cloud Function (Blaze) gerekiyor (GELISTIRME_PLANI.md).
Testler: kural testinde baştan sona silme senaryosu, Dart testinde `deleteAllData`, ekran testinde
onay → silme → çıkış.

### D39 — Android: HTTP yalnız emulator adreslerine, yedekleme kapalı
- `usesCleartextTraffic="true"` kaldırıldı. `res/xml/network_security_config.xml`: release'de
  bütün trafik HTTPS. Şifresiz bağlantıya yalnız 10.0.2.2, localhost ve 127.0.0.1 için izin var
  (bilgisayardaki Firebase Emulator). Debug derlemesi `src/debug/res/xml` altındaki dosyayla
  her yere HTTP'ye izin veriyor. Böylece gerçek telefon yerel ağdaki emulator'e
  (`EMULATOR_HOST=192.168.x.x`) bağlanabiliyor (README §4). Sertifika olarak yalnız sistem
  sertifikalarına güveniliyor; kullanıcının eklediği sertifikalara güvenilmiyor.
- `allowBackup="false"`, `fullBackupContent="false"`, `dataExtractionRules`: oturum jetonu ve
  ayarlar Google yedeğine ve cihazdan cihaza aktarıma gitmiyor. Ele geçirilen bir yedekten
  oturum çalınamıyor. Yeni telefonda yeniden giriş yapılıyor.

### D40 — Kural doğrulamaları sıkılaştırıldı; CI en az yetkiyle
- Arkadaşlık isteği: alan listesi, isim ≤ 60 karakter, `createdAt == request.time` (sunucu
  zamanı), hedef hesap gerçekten var olmalı.
- Buluşma oluşturma: alan listesi; başlık 1–80 karakter; konum aralığı;
  `createdAt == request.time`; bitiş şimdiden sonra ve en çok 7 gün sonra. Her davetlinin bir
  katılım girişi var; sahibi dışında herkes "davetli" başlıyor (kimse başkası adına "kabul etti"
  yazamaz); ETA listesi boş başlıyor.
- Profil alanlarının türleri (emoji, renk, hayalet, isim) ve konumdaki isteğe bağlı sayıların
  türleri denetleniyor.
- `ci.yml`'e en üstte `permissions: contents: read` eklendi. GitHub jetonu her işte varsayılan
  olarak yalnız okuyabiliyor; release işi `contents: write`'ı kendisi istiyor.
- Bilinçli olarak yapılmayanlar (GELISTIRME_PLANI.md):
  - Davetlilerin arkadaş olması şartı. Kurallar listede döngü kuramıyor; Cloud Function gerekir.
  - Konum zamanının sunucu zamanı olması. Çevrimdışı kuyruktaki konumların zamanı bozulurdu.
  - GitHub Action'larını commit SHA'sına sabitleme.


### D41 — Şifremi unuttum; alan sınırları ekranda da var
> Şifreyle kayıt ve "Şifremi unuttum" D47 ile kaldırıldı (şifresiz giriş). Alan sınırları ve
> hata yerleşimi geçerli.

- Giriş ekranında e-posta sekmesinde "Şifremi unuttum" var. Firebase `sendPasswordResetEmail`
  kullanılıyor. Hesap yoksa (`user-not-found`) de aynı "bir hesap varsa bağlantı gönderildi"
  mesajı gösteriliyor, böylece ekran "bu e-posta kayıtlı mı" sorusunu yanıtlamıyor (D37 ile
  aynı ilke). Firebase konsolunda e-posta numaralandırma koruması açıkken sunucu da zaten
  ayrım yapmıyor (BLOCKERS §7). Demo/mock modunda e-posta gönderilmiyor.
- İsim alanlarına (profil kurulumu, ayarlarda ismi düzenleme) 60, buluşma başlığına 80 karakter
  sınırı kondu. Sınırlar `AppUser.maxNameLength` ve `Meetup.maxTitleLength` sabitlerinde
  duruyor ve firestore.rules ile aynı. Kullanıcı artık kuralın reddedeceği bir şeyi yazamıyor.
- Kayıtta şifre en az 8 karakter olmalı ve harf + rakam içermeli (`isStrongEnoughPassword`;
  önce Firebase'in varsayılanı olan 6 karakterdi). Var olan hesapların girişi etkilenmiyor (demo
  şifresi `demo1234` zaten uyuyor). Sunucu tarafı için konsolda şifre politikası ayarlanmalı
  (BLOCKERS §7).
- Giriş hataları formun altına değil, ana düğmenin hemen üstüne taşındı. Küçük ekranda klavye
  açıkken de görünüyorlar.

### D42 — Açık rıza ekranı, 13+ beyanı, uygulama içi ve web'de gizlilik politikası
- **Neden:** Konum özel nitelikli olmasa da hassas bir veri ve Firebase sunucuları yurt dışında.
  KVKK md. 5 (açık rıza) ve md. 9 (yurt dışına aktarım) için kişinin özgür iradesiyle, bilerek
  onay vermesi gerekiyor. Play ve App Store da gizlilik politikası adresi ve hesap silme sayfası
  istiyor.
- **Akış:** giriş → **rıza ekranı** → profil kurulumu → harita (konum izni). Rıza ekranı kısa
  ve sade: ne paylaşılıyor, kim görüyor, verinin yurt dışında saklandığı, nasıl silineceği.
  İki ayrı kutu var: "13 yaşında ya da daha büyüğüm" ve açık rıza cümlesi. Kutular önceden
  işaretli gelmiyor (KVKK, örtülü rızayı kabul etmiyor). "Kabul etmiyorum" çıkış yaptırıyor.
- **Kayıt:** `users/{uid}/private/consent` = `{version, acceptedAt (sunucu zamanı), locale,
  ageConfirmed: true}`. Yalnız sahibi okur ve yazar. Kural sunucu zamanını ve 13+ onayını
  şart koşuyor. Hesap silinince bu kayıt da siliniyor (D38).
- **Sürüm:** `ConsentRepository.currentVersion`. Politika esaslı değişince artırılır; herkes
  yeni metni bir kez daha görüp onaylar. Bu sırada konum gönderimi durur.
- **Bilinçli olarak yapılmayan:** konum yazma kuralında "rıza kaydı var mı" kontrolü. Her konum
  yazımına bir okuma ekler (Spark kotasını ikiye katlar). Rıza, istemci akışında zorunlu;
  sunucu kaydı ispat için.
- **Gizlilik politikası:** `assets/legal/privacy_{tr,en}.md`. Uygulamada Ayarlar → Gizlilik
  politikası ve rıza ekranından açılıyor; internet gerekmiyor. Aynı dosyalardan
  `firebase/scripts/build-site.mjs` web sayfaları üretiyor (Firebase Hosting, Spark'ta ücretsiz;
  özel GitHub deposunda Pages ücretli). Hesap silme sayfası `firebase/site/hesap-silme.md`.
  Deploy sırasında kendiliğinden üretiliyor; çıktısı (`firebase/public/`) repoda değil.
- **İletişim adresi:** `PRIVACY_CONTACT` (`.env`). Kişisel bilgi olduğu için repoya yazılmadı.
  Boşsa metin "mağaza sayfasındaki geliştirici iletişim adresi" diyor.
- **Hukuki not:** Metin taslaktır. Yayından önce bir avukata gösterilmeli (BLOCKERS §7).

### D43 — Engelleme ve şikâyet; istek gönderirken ters istek sorguyla aranıyor
- **Neden:** Google Play'in kullanıcı içeriği politikası, kişilerin birbirinin adını ve
  fotoğrafını gördüğü uygulamalarda şikâyet ve engelleme yolu istiyor. Tanımadığın biri e-posta
  adresini bilip sürekli istek gönderebiliyordu.
- **Engelle:** `users/{uid}/blocked/{other}` (yalnız sahibi görür). Engellerken sırayla: engel
  kaydı → arkadaşlık iki taraftan → aradaki istekler. Kural: engellenen kişi engelleyene istek
  gönderemez, engelleyen de engellediğine gönderemez. Arkadaşlık silindiği için konum anında
  görünmez olur. Engellediğim birinin buluşmaları bende gizleniyor (kurallar davetli listesinde
  döngü kuramadığı için bu istemci tarafında).
- **Şikâyet et:** `reports/{id}` = `{from, target, reason (spam | inappropriate | harassment |
  other), note? (≤ 500), createdAt}`. Şikâyet edilen ve başkaları okuyamaz. Geliştirici Firebase
  konsolundan bakar. Şikâyet penceresinde "Bu kişiyi de engelle" varsayılan olarak işaretli.
- **Nerede:** arkadaş listesinde "⋮" menüsü, haritadaki arkadaş kartı, gelen istek kartı.
  Ayarlar → Engellenenler'den engel kaldırılıyor.
- **Hesap silme:** engel listem ve gönderdiğim şikâyetler siliniyor. Başkalarının benim hakkımdaki
  şikâyetleri inceleme için kalıyor; politika metninde yazıyor.
- **Bulunan hata:** `sendRequest`, ters isteği (`friendRequests/{to}_{from}`) belge kimliğiyle
  okuyordu. Belge yoksa okuma kuralı `resource.data`'ya bakamadığı için **reddediyor**. Gerçek
  Firebase'de arkadaş eklemek hata verirdi (mock'ta kural olmadığı için görünmüyordu, uçtan uca
  test de istek göndermiyordu). Artık `where(from == to).where(to == ben)` sorgusu kullanılıyor;
  kural testi bu akışı birebir deniyor. Engellerken istekler de aynı yolla bulunuyor.
- **Yapılmayan:** hız sınırı (istek/şikâyet seli). Plan: GELISTIRME_PLANI §2.4 (`getAfter` ile).

### D44 — Eski veriler kendiliğinden silinsin (Firestore TTL alanları)
- **Neden:** Çıkış yapmadan uygulamayı silen birinin son konumu sonsuza dek kalıyor ve
  arkadaşlarına (soluk da olsa) görünüyordu. Biten buluşmalar ve yanıtsız istekler de birikiyordu.
  KVKK'nın "gerektiği kadar saklama" ilkesine aykırı.
- **Ne:** Yazımlara `expireAt` alanı eklendi:
  - `locations`: son güncelleme + 7 gün (her yeni konumda ileri kayar).
  - `meetups`: bitiş + 1 gün.
  - `friendRequests`: oluşturma + 30 gün.
- **Silen kim:** Firestore'un **TTL politikası**. `firestore.indexes.json`'daki `fieldOverrides`
  (`"ttl": true`) sayesinde `npx firebase deploy --only firestore` ile kendiliğinden açılır;
  konsolda elle bir şey yapmak ya da sunucu kodu gerekmez. Alan indekslenmiyor (Firestore'un
  TTL alanları için önerisi). firebase-tools'un doğrulayıcısıyla denetlendi. Silmeler günlük silme kotasından sayılır, genelde süre dolduktan sonraki
  24 saat içinde olur.
- **Kural:** `expireAt` isteğe bağlı ve yalnız türü (zaman damgası) denetleniyor. Saati yanlış bir
  telefonun konum yazımı reddedilmesin diye aralık denetimi bilinçli olarak yok. Kötüye
  kullanılırsa yalnız kişinin kendi belgesinin silinme zamanı değişir.
- Gizlilik politikası bu süreleri yazıyor: **yayından önce TTL politikaları açılmalı.**

### D45 — Gizli bilgi taraması (CI + isteğe bağlı commit öncesi)
- `scripts/ci/secret_scan.sh`: izlenen dosyalarda imza/anahtar dosyası adlarını (`.env`, `*.jks`,
  `key.properties`, `google-services.json` ...) ve anahtar biçimlerini (Google/Firebase `AIza…`,
  ORS, GitHub jetonu, özel anahtar başlığı, imza şifresi ...) arar. Bulursa yalnız dosya ve satırı
  yazar, değeri yazdırmaz.
- CI'da her push'ta çalışıyor (rules işinin ilk adımı). `--history` bütün git geçmişini tarar
  (8 Aralık'ta çalıştırıldı: 40 commit, temiz; 11 Aralık'ta 94 commit, temiz, D78). `--staged` commit öncesi kanca için:
  `git config core.hooksPath scripts/hooks` ile açılır.
- Neden hazır bir araç (gitleaks) değil: CI'a dış ikili dosya eklemeden aynı işin büyük kısmı
  yapılabiliyor. (Repo açılmadan önce tüm geçmiş bir kez gitleaks ile de tarandı, D78.) Daha kapsamlı
  tarama için GitHub'ın kendi "Secret scanning" özelliği açılabilir (özel depoda ücretli plan
  gerekebilir) (GELISTIRME_PLANI §2.6).


### D46 — Gece CI bulguları: imza anahtarı kaybı, yayın 403'ü, geç çizilen iğne, hesap değişimi
- **İmza anahtarı önbellekten silindi (10 Aralık gecesi, CI #25).** Sebep bizim önbellek
  kullanımımız: emülatör işindeki Gradle önbelleğinin kayıt anahtarı, derleme `android/` altında
  yeni `.gradle` dosyaları ürettiği için geri yükleme anahtarından farklı çıkıyordu. Her
  çalıştırma 2 × 2,4 GB yeni önbellek bıraktı, 10 GB sınırı aşıldı ve GitHub 3 KB'lık imza
  anahtarı önbelleğini de sildi. CI #25 yeni bir anahtar üretti.
  - Sonuç: CI #25'ten sonraki demo APK'lar, telefondaki **Arkada Demo**'nun üstüne kurulmaz. Bir
    kerelik eskisini silip kurmak gerekiyor; demo verisi zaten bellekte, kaybolan bir şey yok.
  - Düzeltme:
    - Önbellek anahtarı yalnız elle yazılan dosyalardan hesaplanıyor.
    - Kaydederken geri yüklemedeki anahtar (`cache-primary-key`) kullanılıyor.
    - Yalnız bir test kolu kaydediyor.
    - Bu sayede kararlı durumda toplam önbellek ≈ 6,5 GB.
  - Kalıcı çözüm hâlâ README'deki kalıcı anahtar gizli değişkenleri (BLOCKERS).
  - Anahtarı yedek olarak bir iş çıktısına (artifact) koymayı düşündük, ama **yapmadık**: bu,
    özel anahtarı repoyu okuyabilen herkesin indirebileceği bir yere koymak olurdu.
- **"demo" sürümü yayınlanamadı (HTTP 403) ve indirme bağlantısı kayboldu.** Yayın işi önce eski
  sürümü siliyor, sonra yenisini test edilen commit'e etiket açarak oluşturuyordu.
  - GITHUB_TOKEN'ın `workflows` yetkisi yok. Bu yüzden iş akışı dosyaları varsayılan daldakinden
    farklı olan bir commit'e etiket açamıyor. İş çalışırken dalın ucu ilerlemiş ve `ci.yml`
    değişmişse silme başarılı, oluşturma başarısız oluyordu.
  - Yeni akış:
    - Sürüm varsa APK yerinde değiştiriliyor (`upload --clobber`) ve notlar güncelleniyor; etiket
      yerinde kalıyor, test edilen commit notlarda yazıyor.
    - Sürüm yoksa önce commit'e, olmazsa dalın ucuna etiket açılıyor.
    - Hiçbir durumda önce silinmiyor.
    - Notlar imza sertifikasını yazıyor. Önceki sürümün APK'sından farklıysa en üste "önce eskisini
      sil" uyarısı ekleniyor.
- **Yeni buluşma iğnesi haritada geç çiziliyordu** (emülatörde 6 → 14 → 16 → 20+ saniye; CI #26
  testi bu yüzden düştü).
  - Her harita eşitlemesi, o anki verinin kopyasıyla sıraya giriyordu. Arkadaşlar hareket
    ettikçe yavaş cihazda kuyruk büyüyordu ve yeni iğne en sonda bekliyordu.
  - `CoalescingRunner` (`lib/core/async/`): aynı anda tek eşitleme çalışıyor. O sürerken gelenler
    tek bir ek turda, güncel veriyle birleşiyor. Birim testli.
- **Hesap değişiminde açılış:** çıkış yapıp başka hesapla girişte AuthGate'te Riverpod "build
  sırasında setState" hatası veriyordu.
  - Sebep: rıza/profil sağlayıcıları çıkışta duraklatılıyordu ve yeniden girişte build
    sırasında uyanıyordu.
  - Bu sağlayıcılar artık her zaman dinleniyor. Yeniden yüklenirken (uid değişti) açılış
    ekranı gösteriliyor: yeni kişiye bir kare bile önceki kişinin rızası/profili kullanılmıyor.
  - Widget testi var.
- **CI #27, emülatör altyapı hatası:** izin testinde emülatörün Android sistemi çöktü
  (`DeadSystemException`). Ardından akış testi bir saat takılı kaldı ve iş 80 dk sınırında iptal
  edildi. Düzeltme:
  - Her `flutter test` çağrısı 25 dk süre sınırıyla çalışıyor.
  - Logcat'te sistem çökmesi görülürse rapora "altyapı hatası, yeniden çalıştır" notu düşülüyor.
  - Sonraki bölümden önce sistemin ayağa kalkması bekleniyor.
- Eşitleme sırası her harita katmanı nesnesine (her stil yüklemesine) ayrı. Eski haritada yanıtı
  gelmeyen bir çağrı, yeni haritanın eşitlemesini kilitleyemez.

### D47 — Şifresiz giriş: telefona SMS kodu, e-postaya giriş bağlantısı
- **İstek:** kullanıcı adı/şifre yok. Kullanıcı telefon numarasını ya da e-postasını yazıyor,
  doğrulama gidiyor, onunla giriyor. "Şifremi unuttum" derdi kalmıyor. Hesap yoksa ilk girişte
  açılıyor (ayrı "kayıt ol" ekranı yok).
- **Tek alan:** `LoginIdentifier.parse` (`lib/core/auth/login_identifier.dart`) girdinin e-posta mı
  telefon mu olduğuna karar veriyor.
  - Türkiye biçimleri (`0532…`, `532…`, `90532…`, `0090…`, `+90…`, boşluklu/tireli) `+90XXXXXXXXXX`
    biçimine çevriliyor.
  - Başka ülke numarası `+` ile yazılırsa (8–15 hane) olduğu gibi kabul ediliyor.
  - E-posta küçük harfe çevriliyor. 25 birim testi var.
- **Telefon → SMS kodu (Firebase Phone Auth).**
  - Firebase SMS'i yalnız **Blaze** (kullandıkça öde) planında gönderiyor. Türkiye için yaklaşık
    **0,03 $/SMS**. Spark'ta konsoldaki test numaraları SMS göndermeden çalışıyor.
  - Plan yükseltilmemişse Firebase'in hatası (`billing-not-enabled`, `operation-not-allowed`,
    `quota-exceeded`) "SMS ile giriş şu an açık değil, e-postanı dene" mesajına çevriliyor.
  - SMS pompalama dolandırıcılığına karşı: konsolda SMS bölge politikası yalnız +90, bütçe
    uyarısı (README §5, GELISTIRME_PLANI §2.3).
  - Kod 6 haneye ulaşınca kendiliğinden onaylanıyor. Yeniden gönderme 60 sn bekletiyor.
- **E-posta → tek kullanımlık giriş bağlantısı (Firebase "Email link").**
  - Firebase ücretsiz planda e-postaya **kod** gönderemiyor, yalnız bağlantı gönderebiliyor. Kod
    göndermek kendi e-posta servisimizi ve Cloud Functions'ı (Blaze) gerektirirdi. Bağlantı Spark'ta
    ücretsiz, bu yüzden seçildi.
  - Bağlantı, projenin Hosting alan adına (`<proje>.firebaseapp.com/__/auth/links…`) gidiyor.
    Firebase Dynamic Links Ağustos 2025'te kapandığı için yol bu.
  - Android'de bu adres uygulamayı açıyor:
    - Manifestte `https` + `<proje>.firebaseapp.com` / `<proje>.web.app` + `/__/auth/` için
      `autoVerify` intent filtresi var.
    - Alan adları derleme sırasında `--dart-define`'dan geliyor (`build.gradle.kts`).
    - Doğrulama için Hosting'de `.well-known/assetlinks.json` gerekiyor. `build-site.mjs`,
      `.env`'deki `ANDROID_CERT_SHA256` doluysa bu dosyayı üretiyor.
  - `app_links` paketi hem soğuk açılıştaki hem çalışırken gelen bağlantıyı dinliyor.
    Flutter'ın kendi derin bağlantı yönlendirmesi kapatıldı (Android meta-data, iOS Info.plist).
  - Bağlantı başka cihazda/tarayıcıda açılırsa (iOS'ta Universal Links henüz yok, assetlinks
    yoksa Android'de de) yedek yol var:
    - `giris.html` sayfası "bu bağlantıyı kopyala, uygulamada *Bağlantıyı yapıştır*'a bas" diyor.
    - Uygulama panodan okuyup girişi tamamlıyor.
  - E-posta adresi bağlantı istenirken cihazda (SharedPreferences `signInEmail`) tutuluyor.
    Bağlantı başka cihazda açılırsa veya uygulama silinip kurulduysa e-posta yeniden soruluyor:
    Firebase'in önerdiği, bağlantıyı yakalayan birinin başka adrese giriş yapmasını önleyen kontrol.
    Uymazsa `link-email-mismatch`.
  - Sarmalanmış bağlantılar (`…/__/auth/links?link=…`, `deep_link_id`) açılıyor. Oturum zaten
    açıksa gelen bağlantı yok sayılıyor. Kullanılmış/süresi geçmiş bağlantı "geçersiz" diyor.
- **Mock ve emülatör:**
  - Gerçek SMS/e-posta yok. Kod/bağlantı ekranında **Demo: kodu doldur / bağlantıyı aç** düğmesi var
    (yalnız `mock` ve `emulator` modunda).
  - Mock'ta SMS kodu her zaman `123456`. Bağlantılar tek kullanımlık.
  - Emülatörde düğme, Auth emülatörünün REST ucundan (`/emulator/v1/projects/<id>/oobCodes` ve
    `verificationCodes`) gerçek kodu/bağlantıyı çekiyor. Bu sayede CI'daki Firebase emülatör E2E
    testi gerçek Firebase akışını (gönder → bağlantı → giriş → yeni hesap → rıza) baştan sona
    deniyor.
  - Demo hesap çipleri hâlâ arka planda `demo1234` şifresiyle giriyor (yalnız tohum hesaplar için).
    Kullanıcıya şifre gösterilmiyor ve sorulmuyor.
- **Kaldırılanlar:** şifreyle kayıt, şifre kuralı (`isStrongEnoughPassword`) ve "Şifremi unuttum"
  (D41). `signInWithEmail` yalnız demo/tohum hesaplar için duruyor.
- **Gizlilik:** politika metinleri güncellendi. Şifre tutulmuyor. Numara/adres doğrulama için
  Google'a, SMS için operatörlere gidiyor.
- **Testler:**
  - 25 tanımlayıcı birim testi ve 9 giriş ekranı widget testi:
    - yanlış kod, numarayı değiştirme;
    - bağlantıyla yeni hesap → rıza ekranı;
    - soğuk açılışta e-posta sorma;
    - panodan yapıştırma, kullanılmış bağlantı, yeniden gönderme bekleme süresi.
  - E2E'de yeni bölüm (mock + Firebase emülatör): e-posta yaz → bağlantı gönderildi → demo gelen
    kutusu → yeni hesap → rıza ekranı → reddet → giriş ekranı.
- **Sonraki adımlar (GELISTIRME_PLANI §2.3):**
  - iOS Universal Links (`apple-app-site-association` + Associated Domains);
  - Google ile giriş (+ App Store kuralı gereği Apple ile giriş);
  - hesaba ikinci yöntem bağlama (telefon + e-posta).

### D48 — Kalıcı imza anahtarı: yapıştırma hatalarına dayanıklı seçim, okunamazsa CI anahtarı
> D78 ile değişti: kalıcı anahtar okunamazsa APK geçici anahtarla derlenir ama yayınlanmaz;
> "Kalıcı imza anahtarı üret" iş akışı açık repoda çalışmaz.

- **Olay:** kalıcı anahtar gizli değişkenleri eklendikten sonraki ilk derleme (CI #31)
  `base64: error: invalid input` ile düştü. Demo APK yayımlanamadı.
  - `ARKADA_KEYSTORE_BASE64` değeri olduğu gibi `base64 -d`'ye veriliyordu.
  - GNU `base64` satır sonunu yok sayar, ama Windows satır sonunu (`\r`), boşluğu ya da
    `certutil -encode` başlıklarını kabul etmez.
- **Yeni seçim** (`scripts/ci/choose_signing_key.sh`):
  - Yapıştırma hataları temizleniyor: boşluk/satır sonu/CR, tırnak, `-----BEGIN/END-----`
    satırları, URL-güvenli base64, eksik `=` dolgusu.
  - Sonra adım adım doğrulanıyor: base64 mi, yeterince uzun mu, çözülüyor mu, depo şifresi
    dosyayı açıyor mu, takma ad var mı, anahtar imza için açılıyor mu.
  - Takma ad boş/yanlışsa ve dosyada tek anahtar varsa o kullanılıyor.
  - PKCS12'de anahtar şifresi depo şifresidir. JKS'de anahtar şifresi yanlışsa depo şifresi
    deneniyor.
- **Kalıcı anahtar kullanılamıyorsa iş durmuyor.**
  - APK önceki gibi CI önbelleğindeki anahtarla imzalanıyor, telefondakinin üstüne kurulmaya
    devam ediyor.
  - Hangi değerin yanlış olduğu CI uyarısında ve sürüm notunun başında yazıyor.
  - Gerekçe: yanlış girilmiş bir gizli değişken, test edilmiş APK'nın yayınını durdurmamalı.
    Anahtarlar arasında gidip gelme olmuyor: kalıcı anahtar ya hep okunuyor ya hiç.
- Gizli değerlerin kendisi asla yazdırılmıyor; yalnızca uzunluk ve geçersiz karakter sayısı.
- Sürüm notunda **İmza:** satırı kullanılan anahtarı yazıyor: kalıcı / CI / CI (kalıcı okunamadı).
- Testler: `scripts/ci/test_choose_signing_key.sh`, 17 senaryo (doğru giriş, satırlara bölünmüş,
  CRLF, certutil, dolgusuz, tırnaklı, takma ad boş/yanlış, PKCS12/JKS şifreleri, dosya yolu
  yapıştırılmış, eksik kopya, yanlış/boş şifre, anahtar deposu olmayan veri). CI her
  derlemede çalıştırıyor.
- **İkinci teşhis (CI #32):** gizli değişkene README'deki iki komutun metni yapıştırılmıştı,
  komutların çıktısı değil. 173 karakter ve 15 geçersiz karakter iki satırla birebir tutuyor.
  - Bu hata artık ayrıca tanınıyor ve ne yapılacağı yazılıyor.
  - Komutları çalıştırmak bilgisayarda Java gerektirdiği için yeni iş akışı eklendi:
    `.github/workflows/signing-key.yml` ("Kalıcı imza anahtarı üret", elle başlatılır).
    - GitHub sunucusunda rastgele 24 karakterlik şifreyle PKCS12 anahtar üretiyor.
    - Değerler CI'daki seçimden geçirilerek doğrulanıyor.
    - Dört gizli değişkenin değeri ayrı dosyalarda, `OKU-BENI.txt` talimatlarla birlikte (SHA-1/256
      parmak izleri dahil) yalnız repoya erişimi olanların indirebileceği, 1 gün sonra silinen bir
      artifact olarak veriliyor.
    - Değerler loglara yazılmıyor (maskeleniyor) ve repoya girmiyor.
  - Gizli değişkenleri iş akışının kendisi yazamıyor (GITHUB_TOKEN'ın yetkisi yok), o adım
    kullanıcıda.
- CI'ı elle başlatmak ("Run workflow") artık iOS işini çalıştırmıyor; bunun için "ios" kutusu
  işaretlenmeli (macOS dakikası 10 kat sayılıyor).
- **Üçüncü bulgu (CI #32):** izin akışı testi rıza ekranında "did not complete" ile koptu.
  - Uygulama çökmemişti, sistem penceresi betiği de hiçbir şeye dokunmamıştı. Emülatörle
    bağlantı kopmuştu.
  - Aynı test #29, #30 ve #33'te geçti.
  - Böyle yarıda kopma ("did not complete" var, hiç E2E_FAIL yok) artık temiz kurulumla bir kez
    yeniden deneniyor. İlk denemenin logu `permissions_try1.log` olarak saklanıyor.
  - Gerçek bir doğrulama hatası yeniden denenmiyor.

### D49 — Yol tarifi: yeni ORS adresi, demo APK'da gizli değişkenden anahtar
- OpenRouteService eski `api.openrouteservice.org` adresini 2026'da kaldırdı (Nisan'da kullanımdan
  kalktı, Ağustos'ta kota %10'a indi, Eylül sonunda kapatıldı).
  - Varsayılan adres artık `https://api.heigit.org/openrouteservice`; yol değişmedi
    (`/v2/directions/...`).
  - Adres sondaki `/` ile verilse de doğru birleşiyor. Birim testi var.
- Anahtar `account.heigit.org` → API Key → **Basic Key** (ücretsiz: günde 2.000 tarif, dakikada 40).
- **Demo APK:** GitHub gizli değişkeni `ORS_API_KEY` varsa derlemeye `--dart-define` ile giriyor.
  - Repoya hiçbir zaman girmiyor. Kopyalarken gelen boşluk/satır sonu temizleniyor.
  - Derlemeden önce tek bir deneme isteği (İstanbul'da 700 m yürüyüş) atılıyor. Sonuç sürüm
    notundaki **Yol tarifi:** satırında yazıyor: çalışıyor / HTTP kodu / tanımlı değil.
  - Anahtar çalışmasa da derleme durmuyor: uygulama zaten düz çizgi + tahmini süreye düşüyor
    (`FallbackRouteService`).
- Uçtan uca testler anahtarsız derleniyor (düz çizgi). Sonuçlar ağdaki bir servise bağlı olmasın
  diye bilerek böyle.
- Anahtar APK'dan çıkarılabilir (BLOCKERS §7). Demo için kabul edilebilir. Mağaza sürümü için ara
  sunucu ya da kendi OSRM sunucu yol haritasında.

### D50 — Harita modları sadeleşti; bina yükseklikleri: ölçüm, ilk düzeltme, sonraki aşamalar
- **"Normal" modu kaldırıldı.** Araç moduyla neredeyse aynıydı (ikisi de 2B kuş bakışı, yalnız
  yakınlık farklı). Modlar artık Yürüyüş (3B, eğik) ve Araç (2B). Kayıtlı "normal" ayarı Araç'a
  dönüyor.
  - **CI #36 bulgusu:** Araç modu ilk sürümde mevcut yakınlığı koruyordu. Yürüyüşten (17,2)
    geçince harita 160 m genişlikte kalıyor, 200–300 m ötedeki arkadaşlar ve buluşma iğneleri
    ekran dışına düşüyordu. Artık yürüyüşten gelince eski Araç görünümüne (14,5) dönüyor; kişinin
    kendi seçtiği yakınlık (≤ 15,5) korunuyor (`drivingZoom`, birim testi var).
- **Ölçüm (OpenFreeMap, 22.11.2026 karoları, z14):** OSM'de yükseklik/kat bilgisi olmayan binaya
  OpenMapTiles `render_height = 5` yazıyor. Merkezlerde bunların oranı:

  | Yer | Bina | Bilgisi yok (5 m) | ≥ 30 m |
  |---|---|---|---|
  | Kadıköy | 5.949 | 5.312 (%89) | 44 |
  | Mecidiyeköy/Şişli | 3.462 | 3.252 (%94) | 53 |
  | Levent | 1.825 | 1.774 (%97) | 40 |
  | Ataşehir | 1.676 | 1.498 (%89) | 104 |
  | Kızılay (Ankara) | 3.256 | 2.448 (%75) | 69 |
  | Alsancak (İzmir) | 2.862 | 2.834 (%99) | 11 |

  - Yüksekliği girilmiş kuleler doğru: Ataşehir'de 301 m, Levent'te 235 m var.
  - "Uzun bina kısa görünüyor" şikâyetinin sebebi bilgisi olmayan binaların tek kat çizilmesi.
    Bilgisi olmayan bir kule de 5 m görünüyor.
  - Karolar aynı özellikteki binaları tek bir çoklu çokgende birleştiriyor (Levent: 36 özellik,
    1.825 bina). Bu yüzden stilde bina bina farklı tahmin yapılamıyor.
- **İlk düzeltme (bu sürüm):**
  - Bilgisi olmayan bina (render_height 5 ve taban 0) tipik şehir apartmanı yüksekliğinde,
    12 m (≈ 4 kat) çiziliyor. Bilgisi olanlar gerçek değeriyle.
  - `hide_3d` işaretli dış hatlar 3B'de çizilmiyor. Parçaları ayrıca çizilen binada dış hat
    parçaların içinden geçiyordu.
- **Değerlendirilen veri kaynakları:**
  - Microsoft ML bina izleri: Türkiye'de 5,8 milyon bina, ama yükseklik tahmini yalnız
    ABD/Batı Avrupa'da.
  - Overture: yükseklikler OSM, Esri ve Microsoft'tan; Türkiye'de ek yarar beklenmiyor.
  - Google Open Buildings 2.5D: Türkiye kapsamda değil.
- **Sonraki aşama (GELISTIRME_PLANI §4.11, P2):** JRC GHSL GHS-BUILT-H (2018, 100 m hücre başına
  ortalama bina yüksekliği; uydu + yükseklik modeli; CC BY 4.0, küresel).
  - Bilgisi olmayan binaya bulunduğu hücrenin ortalaması veriliyor.
  - İki yol var:
    - (a) Büyük şehirler için kendi bina karolarımızı (PMTiles) üretip barındırmak. Gerekenler:
      Geofabrik Türkiye özeti, tippecanoe, Firebase Hosting veya Cloudflare R2.
    - (b) Yürüyüş modunda görünen binaları uygulamada çokgen çokgen ayırıp şehir başına küçük bir
      GHSL ızgarasıyla (İstanbul ≈ 600 KB) yükseltmek.
- **Kalıcı çözüm OSM'de:** eksik `height` / `building:levels` etiketleri eklenince OpenFreeMap'in
  haftalık güncellemesiyle herkes için düzelir.


### D51 — Haritada yer arama ("mcdonalds" → yakındakiler)
- Haritanın üstünde arama çubuğu var. Yazınca 450 ms bekleyip arıyor. Sonuçlar mesafeye göre
  sıralı: en yakın en üstte, mesafesi yazıyor.
- **Servis: Photon** (komoot, OpenStreetMap verisi, anahtarsız, adil kullanım koşuluyla ücretsiz).
  - Önce konumun çevresinde arıyor (±0,35° boylam, ±0,25° enlem ≈ 30 × 28 km kutu).
  - 3'ten az sonuç gelirse sınırsız tekrar arıyor. Başka şehirdeki bir yer de bulunuyor.
  - İsteklerde kendi `User-Agent`'ımız var, 8 sn zaman aşımı.
- **Yedek: ORS Pelias** (aynı ORS anahtarı, günde 1.000 arama). Photon hata verirse devreye
  giriyor.
  - Eski `api.openrouteservice.org` kapandı ve yeni geocode adresi belgelerde kesin değil.
    Üç aday adres sırayla deneniyor: 404 gelirse sonrakine geçiyor, çalışan hatırlanıyor.
  - `PLACE_SEARCH=ors` ile ORS önce, Photon yedek.
- Aynı adlı ve 40 m'den yakın tekrarlar tekleşiyor. Büyük/küçük harf, Türkçe harf ve noktalama
  farkı yok sayılıyor (`mcdonalds` = `McDonald's`).
- Sonuca dokununca haritada mor iğne çıkıyor ve yer kartı açılıyor. Karttaki seçenekler:
  **Yol tarifi** (D52), **Burada buluşma ayarla** (başlık yerin adıyla dolu gelir),
  **Google Maps'te aç**.
- Son aramalar yalnız telefonda tutuluyor (en çok 6, `SharedPreferences`), "Temizle" ile
  siliniyor. Sunucuya gitmiyor.
- Testlerde ve uçtan uca testte `PLACE_SEARCH=demo` kullanılıyor: ağsız, konuma göre sabit 10 yer
  (3 McDonald's dahil). Sonuç ağdaki bir servise bağlı olmasın diye.
- Gizlilik: aranan metin ve yaklaşık bölge Photon'a gidiyor, kimlik gitmiyor. Gizlilik metni ve
  rıza metni buna göre güncellendi (rıza sürümü 2, D53 sonu).
- **Sonradan düzeltildi (D56):** kutu doğruydu ama odak noktası 5 ondalıkla (≈ 1 m) gidiyordu.
  Artık ~1 km'ye yuvarlanıyor; demo verisi artık 12 yer.

### D52 — Yol tarifi: her yere, rota seçenekleri, adımlar; toplu taşıma Google Maps'te
- Navigasyon artık arkadaşa ve buluşmaya ek olarak aranan her yere açılıyor.
- **Rota seçenekleri:** ORS'den en çok 3 alternatif isteniyor (`alternative_routes`).
  - Yalnız 90 km altında isteniyor; ORS'nin sınırı 100 km. Alternatif isteği hata verirse tek
    rotaya düşülüyor.
  - Seçenekler çip olarak görünüyor; en hızlısının başında ⚡ var.
  - Seçilen rota sabit kalıyor: 30 sn'lik yeniden hesaplama seçimi bozmuyor. Rotadan sapınca
    yeniden hesaplanıp seçim sıfırlanıyor.
- Yürüyüş/araç değişince seçenekler yeniden hesaplanıyor.
- **Adımlar:** ORS talimatları liste halinde. Anahtar yoksa ya da rota düz çizgiyse "adım yok"
  yazıyor.
- **Toplu taşıma uygulama içinde yapılmadı:**
  - Google'ın rota verisi Google haritası dışında gösterilemez (Maps Platform şartları) ve
    ücretli.
  - Açık veriyle çalışan Transitous (MOTIS) İstanbul'da yalnız İETT otobüslerini biliyor. Metro,
    Marmaray ve vapur yok (Kadıköy → Taksim denemesi yalnız otobüs önerdi). Eksik bir tarif,
    hiç tarif vermemekten kötü.
  - Bu yüzden **"🚇 Toplu taşıma · Google Maps"** düğmesi Google Maps'i toplu taşıma tarifiyle
    açıyor (`google.com/maps/dir/?api=1&travelmode=transit`). Maps yüklü değilse tarayıcıda
    açılıyor.
  - Android 11+ için manifestte `https` VIEW `<queries>` kaydı var.
- Sonraki adım: İBB'nin GTFS açık verisi ile kendi MOTIS/OpenTripPlanner sunucumuz
  (GELISTIRME_PLANI §5.13). Bu sunucu gerektiriyor; Spark'ta olmaz.

### D53 — Durum: "ne yapıyorum" (Kitap okuyorum, Müsaitim, Yalnız kalmak istiyorum…)
- **Nereden:** arama çubuğunun sağındaki kendi avatarım, haritada kendi avatarıma dokunmak ya da
  üstteki durum çipi. Hepsi "Şu an ne yapıyorsun?" kartını açıyor.
- **Seçenekler:**
  - 8 hazır durum: 📖 kitap, 📚 ders, 🍔 yemek, ☕ kahve, 💼 iş, 🏃 spor, 🙋 müsaitim/gelin,
    🎧 yalnız kalmak istiyorum.
  - İsteğe bağlı kendi metni (en çok 80 karakter).
  - Süre 1/3/8 saat. Kural 1–24 saate izin veriyor.
- **Arkadaşlar nerede görüyor:**
  - Haritada avatarın sağ üstünde emoji rozeti. Rozet Android'de yerel Canvas'ta, diğerlerinde
    Dart'ta çiziliyor (AvatarPainter.kt / avatar_renderer.dart, aynı ölçüler).
  - Kişi kartında "📖 Kitap okuyorum · 18:30 saatine kadar".
  - Arkadaş listesinde de görünüyor.
- **Veri:** `statuses/{uid}`, alanlar `emoji`, `preset`, `text`, `hours`, `updatedAt`, `expireAt`.
  - Belgede hazır durumun kimliği saklanıyor, metni değil. Böylece her arkadaş kendi dilinde
    görüyor.
  - Bitiş sunucu saatinden hesaplanıyor: `updatedAt == request.time`, bitiş = updatedAt + hours.
    Telefonun saati yanlışsa bile süre doğru.
  - `expireAt` (bitiş + 1 saat) yalnız Firestore TTL içindir.
- **Kim görüyor:** konumumu görebilen arkadaşlar. `sharesLocationWith` kuralı konumla aynı; bir
  kişiye konumu kapatınca durumu da göremiyor.
  - Hayalet mod durumu gizlemiyor. "🎧 Yalnız kalmak istiyorum" tam da o zaman işe yarıyor.
- **Silinme:** süresi dolunca görünmez olur, TTL sunucudan siler. Kaldırınca, çıkışta ve hesap
  silmede hemen silinir.
- **Kurallar:** alan listesi, hazır durum listesi, emoji 1–16, metin 1–80, süre tam sayı 1–24,
  sunucu zamanı. Kural testleri: okuma, yazma, alanlar ve hesap silme.
- **Demo:** Zeynep 📖, Mehmet 🙋, Ayşe ☕ "Moda'da kahve, gelen olur mu?".
- **Rıza sürümü 2:** yer arama (Photon), Google Maps'e aktarım ve durum gizlilik metnine ve rıza
  ekranına eklendi. Eski sürümü onaylamış herkes yeni metni bir kez görüp onaylıyor.
- **Yan bulgu:** telefon genişliğinde (≈ 430 dp) gelen istek kartındaki Kabul/Reddet satırı
  taşıyordu. `Row` yerine `Wrap` kullanıldı.
- **CI #36 bulgusu (yalnız test):** uçtan uca test, alt sayfa yukarı kayarken çiplere dokunuyordu.
  Düğmeler o anda ekranın altında kaldığı için dokunuş boşa gidiyordu. Test artık düğme ekrana
  tam girene kadar bekliyor (`onScreen`). Uygulamada bir hata yoktu.
- **Rozet büyütüldü (CI #36 ekran görüntüsünden):** haritada avatar 0,75 ölçekle (~37 dp)
  çiziliyor. İlk rozet (128'lik tuvalde yarıçap 21, emoji 24) haritada ~7 dp'lik bir emojiye
  düşüyor, okunmuyordu.
  - Yeni ölçü: merkez (100, 27), yarıçap 27, emoji 34. Haritada emoji ~10 dp oluyor.
  - Rozet avatarın sağ üst köşesine biraz daha biniyor; yüz (emoji ya da harf) açık kalıyor.
  - Dart'ta rozet metninin rengi açıkça veriliyor. dart:ui'da varsayılan metin rengi beyaz; emoji
    yazı tipi olmayan bir cihazda yedek glif beyaz dairede kaybolurdu.
  - Birim testi artık pikselleri de denetliyor: kenar beyaz, ortada glif var.

### D54 — Bina yükseklikleri 2. aşama: uydu verisiyle hücre ortalaması (yürüyüş modu)
- **Sorun (D50):** büyük şehir merkezlerinde binaların %75–99'unun OSM'de yüksekliği yok. 12 m
  varsayılanı apartmanlar için iyi, ama bilgisi olmayan bir kule de 12 m görünüyor.
- **Veri:** uydudan türetilmiş, 90–100 m hücre başına ortalama bina yüksekliği (CC BY 4.0).
  - Öncelik JRC GHSL GHS-BUILT-H (2018, ANBH).
  - JRC sunucusuna ulaşılamazsa DLR World Settlement Footprint 3D (90 m).
  - Kullanılan kaynak ve atıf `assets/heights/index.json` içinde.
  - Haritanın ⓘ atfında ve Ayarlar → Hakkında'da da yazıyor.
- **Izgaralar:**
  - 5 büyük şehir için üretiliyor: İstanbul, Ankara, İzmir, Bursa, Antalya.
  - Hücre 3 açı saniyesi (≈ 90 m); değer metre (uint8), zlib ile sıkıştırılmış kendi biçimimiz
    `AGH1`.
  - Varlık olarak APK'ya giriyor.
  - Elle başlatılan bir iş üretiyor (`building-heights.yml` → `scripts/data/build_height_grids.py`).
    Geliştirme ortamından bu sunuculara erişilemiyor; GitHub makinelerinden erişiliyor.
  - İş, ürettiğini dala kendisi commit'liyor (yalnız bu işe `contents: write`). Veri yılda bir
    değiştiği için yeniden çalıştırmak nadiren gerekiyor.
- **Uygulamada (yürüyüş modu, yakınlık ≥ 15):**
  - Kamera durunca ekrandaki yüksekliği bilinmeyen binalar sorgulanıyor (stildeki koşulun aynısı).
  - Çokgenlere ayrılıyor; her binanın merkezi için ızgaradaki hücre ortalamasına bakılıyor.
  - Ortalama 12 m'den en az 3 m yüksekse bina, ayrı bir GeoJSON 3B katmanında aynı taban üzerinde
    o yükseklikte yeniden çiziliyor.
  - 3B katmanlar aynı derinlik tamponunu paylaştığı için uzun kutu 12 m'lik çizimi örtüyor, önde
    duran binalar da önde kalıyor.
- **Sınırlar:**
  - 80 m²'den küçük tabanlar (büfe, kulübe) atlanıyor.
  - En çok 300 m, ekranda en çok 4.000 bina.
  - 300'den fazla bina varsa hesap ayrı isolate'te yapılıyor, arayüz takılmıyor.
  - Izgara yoksa (şehir dışı) ya da bir hata olursa hiçbir şey değişmiyor: OSM yüksekliği ve
    12 m kalıyor.
- **Ölçüm (GHSL ANBH 2018, 3 açı saniyesi, 10.12.2026):** JRC sunucusu yavaş (dizin listesi
  40–60 sn) ama çalışıyor. Bu yüzden WSF3D yedeğine gerek kalmadı.

  | Yer | Hücre ortalaması |
  |---|---|
  | Levent | 41 m (çevre 5×5 ort. 33 m) |
  | Maslak | 23 m (en çok 41 m) |
  | Ataşehir finans merkezi | 22 m |
  | Mecidiyeköy | 21 m (en çok 35 m) |
  | Kızılay (Ankara) | 25 m |
  | Alsancak (İzmir) | 14 m |
  | Sultanahmet | 13 m |
  | Kadıköy Moda | 12 m |

  - İstanbul'da yapılaşmış hücrelerin ortancası 8 m, %90'ı 16 m altında.
  - Izgara dosyaları: İstanbul 90 KB, Ankara 35 KB, İzmir 21 KB, Bursa 13 KB, Antalya 12 KB.
    Toplam ≈ 180 KB.
  - Sonuç: tipik mahallelerde (Kadıköy ≈ 12 m) varsayılan zaten doğru, değişiklik olmuyor.
    İş ve kule bölgelerinde binalar 20–40 m'ye çıkıyor; "uzun binalar kısa görünüyor" şikâyeti en
    çok buralarda.
  - Hücre ortalaması tek tek kuleleri yine kısa gösteriyor (ör. 150 m'lik bir kule ≈ 40 m).
    Gerçek boy için OSM etiketi ya da bina bina veri gerekiyor (aşağıda).
- **Neden bina bina değil hücre ortalaması:** karolar aynı özellikteki binaları birleştiriyor
  (D50). Bina bina yükseklik için kendi bina karolarımızı barındırmak gerekiyor.
  GELISTIRME_PLANI §4.11 (a); 3D-GloBFP ya da Global Building Atlas verisiyle, sunucu gerekiyor.
- **Bilinen yan etki:** hücre ortalaması bir kulenin gerçek boyundan kısa, yanındaki alçak
  binadan uzun olabilir. Yine de kule bölgelerinde (Levent, Maslak, Ataşehir) siluet 12 m'lik düz
  görüntüden belirgin biçimde daha gerçekçi.

### D55 — GitHub Actions dakikaları: kota doldu, CI daha az dakika harcıyor
- **Olay (10.12.2026):** CI #37 hiç başlamadı. GitHub, aylık ücretsiz Actions dakikasının bittiğini
  bildirdi.
  - Repo özel. GitHub Free'de özel repolar için ayda 2.000 Actions dakikası var; macOS dakikası
    10 kat sayılıyor.
  - 8–10 Aralık'ta ≈ 1.500 Linux dakikası ve iOS işinin ≈ 33 macOS dakikası (≈ 330 dakika
    yerine geçiyor) harcandı. Sonuç: kota doldu.
  - Bir tam CI çalıştırması ≈ 80 Linux dakikası: analiz, test, APK, kural testi ve iki emülatör
    kolu.
- **Kodla çözülemez:** faturalama ayarı hesap sahibinde. Seçenekler BLOCKERS §9'daydı; repo
  herkese açılmaya karar verildi (D78; açık repoda standart koşucular ücretsiz).
- **Kota yetene kadar doğrulama yerelde yapılıyor:**
  - Yerelde çalışan: `flutter analyze`, `flutter test`, kural testleri (Firestore emülatörü),
    `flutter build apk --debug` (Kotlin dahil derleniyor).
  - Yerelde çalışmayan: Android emülatörü. Geliştirme makinesinde KVM yok, gerçek uçtan uca
    testler ancak CI'da koşuyor.
- **CI artık daha az dakika harcıyor:**
  - **İş düzeyinde iptal:** aynı dala yeni bir push gelince eski çalıştırmanın analiz/test,
    kural ve emülatör işleri iptal ediliyor. Arka arkaya iki push artık ≈ 160 değil ≈ 80+ dakika.
  - **Yayın işi iptal edilmiyor, sırayla çalışıyor (`release-demo` grubu).** Sebebi: `gh release
    upload --clobber` eski APK'yı silip yenisini yüklüyor. Tam o anda kesilirse indirme
    bağlantısı APK'sız kalırdı.
  - Bu yüzden iptal tüm çalıştırma yerine iş düzeyinde. Çalıştırma düzeyindeki iptal yayın işini
    de keserdi.
  - **CI'yı tetiklemeyen değişiklikler:** uygulamaya girmeyen veri betiği
    (`scripts/data/**`) ve yardımcı iş dosyaları (bina ızgarası, imza anahtarı, anahtar
    tazeleme). Bunlar zaten kendi işleriyle çalışıyor. `*.md` daha önce de hariçti.
- **Çalışma alışkanlığı:**
  - Değişiklikler birikip tek push'ta CI'ya gidiyor; ara commit'ler `[skip ci]`.
  - iOS işi yalnız `[ios]` ile ya da elle çalışıyor.
- **Kota gelince yapılacak:** Actions → CI → **Run workflow** (dal: `ccr-08a1e7d4-np27ef`). Son
  commit'i doğrulayıp sürümü yayınlar.
- **Sonuç (12.12.2026):** repo açıldı (D78), dakika sorunu kalmadı. CI #38–#40'ın bulguları
  düzeltildi (D82). CI #41'de Android'in tamamı geçti ve 10 Aralık'tan beri bekleyen işler
  demo sürümü 0.1.41 olarak yayınlandı.

### D56 — Yer aramada kategori kısayolları ve "Haritadaki bölgede"
- **İstek:** uzakta bir buluşma planlarken haritayı uzun uzun kaydırmamak. Yazmadan da "yakında
  kafe var mı" diye bakabilmek.
- **Kategori çipleri:** arama ekranının üstünde ☕ Kafe, 🍔 Yemek, 🧁 Tatlı, 🍻 Bar, 🌳 Park,
  🎬 Sinema.
  - Dokununca yazmadan o türdeki yakın yerler listeleniyor. Tekrar dokununca kapanıyor;
    yazmaya başlayınca bırakılıyor.
  - Photon'un kategori filtresi kullanılıyor (`include=osm.amenity.cafe`, sorgu metni yok). Yeni
    bir servis ya da anahtar eklenmedi.
  - Önce ~1,5 km'lik kare, 3'ten az sonuç çıkarsa ~5 km. Adsız yerler atlanıyor.
  - Gerçek Photon'la Kadıköy'de denendi: her kategoride 14–20 sonuç, en yakını 30–110 m.
  - Etiketler dar tutuldu: `leisure.garden` kilise ve saray bahçelerini, `amenity.theatre` de
    "Sinema"da tiyatroları getiriyordu. AVM eklenmedi; OSM'de pasajlar da AVM olarak etiketli.
- **"Yakınımda / Haritadaki bölgede":** harita merkezi konumumdan 1 km'den uzaksa ikisi de
  gösteriliyor.
  - Varsayılan "Haritadaki bölgede": haritayı başka semte kaydırıp aramayı açan kişi büyük
    olasılıkla orada yer arıyor.
  - Metin aramasında da seçili merkez kullanılıyor. Mesafe her zaman benden yazılıyor.
  - Bölge, haritanın gösterdiği alandan alınıyor: kameranın baktığı nokta çevresinde, en yakın
    ekran kenarına kadar, 750 m–6 km. Eğik haritada (yürüyüş, 60°) görünen alan ufka doğru
    kilometrelerce uzadığı için tüm görünen alan kullanılmıyor.
- **Gizlilik düzeltmesi:**
  - Photon'a ve ORS'ye giden odak noktası 5 ondalıkla (≈ 1 m) gidiyordu. Metin ise "yaklaşık
    bölge" diyordu.
  - Artık 2 ondalığa (≈ 1,1 km) yuvarlanıyor; arama kutusu da bu noktadan hesaplanıyor.
  - Harita bölgesi 3 ondalığa dışarı doğru yuvarlanıyor.
  - Sıralama telefonda tam konumla yapılıyor; sonuç kalitesi değişmiyor.
  - Gizlilik metni (TR/EN) buna göre yazıldı. Rıza sürümü 2 henüz hiçbir yayınlanmış APK'da
    olmadığı için (CI #35'ten sonra yayın yok, D55) sürüm artırılmadı.
- **Testler:**
  - Servis: istek parametreleri, genişleme, adsızları atlama, harita bölgesi, ORS ve yedek, demo.
  - Coğrafya: bölge boyutu, kabalaştırma, eğik harita odağı.
  - Ekran: çip seçme/kapama, yazınca bırakma, bölge seçimi, son aramalara karışmama.
  - Uçtan uca: ☕ Kafe çipi.

### D57 — Erişilebilirlik taraması: %200 yazı, dokunma hedefi, etiket, kontrast
- **Neden:** GELISTIRME_PLANI §6'daki P1 maddeleri. Emülatör olmadan da tam test edilebiliyordu.
- **Test (`test/widgets/accessibility_test.dart`):**
  - 19 ekran ve alt sayfa, telefon boyutunda (411 × 914 dp), normal ve %200 yazıyla: harita,
    navigasyon, giriş, rıza, ayarlar, arkadaşlar, buluşmalar, yer arama, durum…
  - Her birinde:
    - taşma ya da hata yok;
    - dokunma hedefi en az 48 × 48 dp;
    - her düğmenin ekran okuyucu etiketi var;
    - normal yazıda metin kontrastı yeterli (WCAG AA).
  - Harita yerine düz renk konuyor; haritanın üstündeki düğmeler ve paneller denetleniyor.
  - Test yazı tipi her harfi tam kare çiziyor, gerçek yazı tipinden geniş. Burada sığan satır
    telefonda da sığar.
- **Bulunan ve düzeltilenler:**
  - **Harita alt çubuğu** (Arkadaşlar, Buluşmalar, Ayarlar, Konumum):
    - %200 yazıda ekrandan 250 px taşıyordu.
    - Harita üstü kontrollerde yazı ölçeği en çok 1,3 (`mapChromeMaxTextScale`). Ekran okuyucu
      etiketin tamamını yine okur.
    - Düğmeler esnek; dar ekranda etiket "…" ile kısalıyor. Önceki hali 360 dp'lik bir
      telefonda 1,3 yazıda da taşardı.
  - **Ayarlar:** izin satırının sağındaki "Ayarları aç" düğmesi büyük yazıda satırın tamamını
    kaplıyor, liste hata veriyordu. Düğme metnin altına alındı.
  - **Açık rıza:** alttaki sabit panel (iki onay kutusu ve düğmeler) %200'de ekrana sığmıyordu.
    Panel en çok ekranın %60'ı, gerekirse kendi içinde kayıyor. Normal boyutta görünüm aynı.
  - **Arkadaş kartı** (Şikâyet et / Engelle) ve **buluşma daveti** (Kabul / Reddet):
    düğmeler `Row` yerine `Wrap`, sığmazsa alt alta.
  - **Etiketsiz düğmeler** (ekran okuyucu yalnız "düğme" diyordu):
    - navigasyonda geri, "Tüm rotayı göster" ve "Konumum";
    - arkadaş eklemede ara;
    - profil kurulumunda çıkış.
  - **Yer aramadaki kategori çipleri** (D56): 40 dp yüksekti, 48 dp yapıldı.
  - **Gizlilik politikası:** metin her yeniden çizimde (dil, yazı boyutu) yeniden okunuyor,
    bir an kaybolup yükleme göstergesi dönüyordu. Artık dil başına bir kez okunup tutuluyor.
- **Kalan (§6):**
  - Ekran okuyucu için harita yerine liste görünümü (P1 · M).
  - Hareket azaltma.
  - Renk körlüğü için şekil + renk.

### D58 — Arkadaş listesi yakından uzağa, uzaklık ve yönle
- **Neden:** harita bir platform görünümü. Ekran okuyucu avatarları okuyamıyor (GELISTIRME_PLANI
  §6, P1). Ayrıca "kim yakınımda" sorusunun en hızlı cevabı bir liste.
- **Ne değişti:** Arkadaşlar ekranı.
  - Sıralama: yakından uzağa. Konumu görünmeyenler (hayalet, paylaşmıyor) sonda, ada göre.
    Kendi konumum bilinmiyorsa hepsi ada göre.
  - Satırda uzaklık ve 8 yönlü pusula yönü: "1,2 km kuzeydoğuda · 3 dk önce güncellendi"
    ("1.2 km northeast · Updated 3 min ago").
  - Kişiye dokununca kart açılıyor, karttan "Yanına git".
  - Ekran okuyucu satırı ad, durum, uzaklık, yön ve güncellik olarak okuyor.
- **Veri:** yeni bir şey okunmuyor ya da gönderilmiyor. Uzaklık telefonda, zaten görünen
  konumlardan hesaplanıyor.
- **Testler:** pusula yönleri ve sınırlar, sıralama (konumum var/yok), ekranda satırların
  yakından uzağa dizildiği.

### D59 — Pil: arka planda arkadaş dinleyicileri kapalı, hareketsizlik GPS sapmasına dayanıklı
- **Neden:** "Daha az şarj yesin" isteği. Kod incelemesinde üç gereksiz harcama bulundu.
  1. Uygulama arka plandayken de her arkadaş için 4 canlı dinleyici açık kalıyordu (profil,
     paylaşım, konum, durum) ve 30 sn'lik bir sayaç çalışıyordu. Arkadaşlar yürürken ~15 sn'de
     bir gelen güncellemeler cepteki telefonun ağını ve işlemcisini uyandırıyordu. Ekranda kimse
     görmüyordu.
  2. Bina içinde GPS 20–60 m oynar. "Hareketsiz" yarıçapı sabit 30 m olduğu için masada duran
     telefon "yürüyor" sayılıyor ve 15 sn'de bir yüklüyordu (saatte ~240 yazım yerine 6).
  3. Hareketsizken 5 dk'da bir "buradayım" yazımı gerekenden sık: konum zaten 15 dk'da
     soluklaşıyor.
- **Ne değişti:**
  - `AppForeground` (`lib/state/app_lifecycle.dart`): uygulama görünür mü. Arka plana geçince
    **30 sn sonra** `false` olur. Fotoğraf seçmek, bağlantı açıp dönmek gibi kısa çıkışlarda
    dinleyiciler kapanıp açılmaz. `inactive` (bildirim perdesi, izin penceresi) görünür sayılır.
    Dönünce anında `true`.
  - `whileVisible(ref, ...)`: arka plandayken akışı hiç olay üretmeyen bir akışla değiştirir.
    Riverpod önceki değeri korur, yani ekran (ve geri dönüşte ilk kare) son bilinen hali
    gösterir. Bununla sarılanlar:
    - arkadaşın konumu, durumu, paylaşım bayrağı, profili;
    - buluşmalarım;
    - 30 sn'lik dakika sayacı (dönünce hemen bir kez tetiklenir).
  - **Sarılmayanlar:**
    - Benim konumumu yükleyen izleyici: arka planda paylaşımın kendisi o.
    - Oturum, rıza, engellenenler, arkadaş listesi, istekler: seyrek değişir; engel ve
      arkadaşlık kaldırma hemen uygulanmalı.
  - Paylaşım bayrağı `select` ile izleniyor: yalnız değer değişince konum/durum dinleyicisi
    yeniden kurulur, "yükleniyor" ara hali dinlemeyi boşuna kapatıp açmaz.
  - `UploadPolicy`:
    - Hareketsizken yükleme aralığı **10 dk** (kalp atışı dahil). En kötü durumda konum ~11 dk
      eski, 15 dk'daki soluklaşma eşiğinin altında.
    - "Aynı yerde" yarıçapı = iki ölçümün doğruluk toplamı. Alt sınır 30 m (iyi GPS'te gerçek
      40 m'lik hareket hâlâ hareket sayılır), üst sınır 100 m (500 m'lik baz istasyonu
      konumu yürüyüşü gizlemez). 200 m sıçrama kuralı aynen geçerli.
- **Etkisi:**
  - Arka planda yürüyen arkadaşlardan gelen trafik sıfır.
  - Bina içinde saatte ~240 yerine ~6 yazım. Firestore Spark kotası da rahatlar (her dinleyici
    güncellemesi bir okuma, her yükleme bir yazım).
  - Arka planda bir arkadaşa navigasyon yapılırken hedef donar, uygulamaya dönünce güncellenir.
    Sesli yönlendirme olmadığı için kabul edildi; sesli navigasyon (§5.13) gelince yeniden bakılmalı.
- **Ertelenen (gerçek cihaz/CI gerekiyor):**
  - **Uyarlamalı GPS:** cihaz şu an her zaman yüksek doğrulukla 5 sn'de bir konum üretiyor.
    Hareketsizken "dengeli güç" önceliğine ve 30–60 sn aralığa inmek pilde en büyük kazanç.
  - Ancak bu, akışı yeniden kurmak demek. Android 12+ ön plan servisini arka planda yeniden
    başlatmaya izin vermiyor (D35).
  - Güvenli yol: yerli `FusedLocationProviderClient` ile servisi durdurmadan isteği değiştirmek,
    ya da Activity Recognition ile "durgun" kesinleşince GPS'i tamamen kapatmak
    (GELISTIRME_PLANI §7.3).
  - İkisi de emülatörde/gerçek telefonda denenmeden yayına alınmamalı. Pil ölçümü (Battery
    Historian) de gerçek telefon ister.
- **Testler:**
  - Kısa çıkışlar (10 sn, bildirim perdesi) ön planı bozmuyor; 30 sn sonra kapanıyor, dönünce
    açılıyor.
  - Demo verisiyle: arka planda arkadaşın yeni konumu gelmiyor, eskisi ve profiller kaybolmuyor;
    dönünce en güncel konum geliyor, dinleme yeniden başlıyor. `whileVisible` kaldırılınca
    test kırılıyor (denendi).
  - Bina içi sapma (±60 m, 30 dk): hareketsiz sayılıyor, ≤12 yükleme (eskisi ~120). Sabit
    30 m yarıçapla test kırılıyor (denendi).
  - Yarıçap sınırları; 10 dk kalp atışı.

### D60 — Performans/pil ikinci tur: görünmeyen haritaya yazım yok, seyrek rota ve ilerleme
- **Neden:** "Performansı bozmadan optimizasyon" isteği. D59'dan sonra kod yeniden tarandı;
  kullanıcıya görünen hiçbir şeyi değiştirmeyen kazançlar seçildi.
- **Ne değişti:**
  - **Görünmeyen harita** (ana harita ve navigasyon): uygulama arka plandayken haritaya
    hiçbir şey gönderilmiyor. Eskiden cepte yürürken her konum örneğinde avatar GeoJSON'u ve
    (navigasyonda) rota + kamera hareketi yerel haritaya taşınıyordu. Ön plana dönünce tek
    eşitlemeyle en güncel hal geliyor. Rota hesabı ve buluşma ilerlemesi arka planda sürüyor.
  - **Navigasyonda yeniden hesaplama:** gerçek rotada 30 sn yerine **2 dk**'da bir.
    - Kalan mesafe/süre zaten her konumda telefonda, rota üzerinden hesaplanıyor.
    - Rotadan sapınca (60 m) ya da hedef 50 m kayınca yine hemen yeniden hesaplanıyor.
    - Yaklaşık (düz çizgi) rotada 30 sn kaldı: rota servisi geri gelince hemen geçilsin.
    - Kazanç: navigasyon başına saatte ~120 yerine ~30 rota isteği (ağ, pil, ORS'nin günlük
      2.000 isteklik kotası).
  - **Buluşma ilerlemesi:** 30 sn'de bir koşulsuz yazmak yerine yalnız anlamlı değişince
    yazılıyor: 25 m+ ilerleme, 1 dk+ süre farkı, varış, en geç 5 dk'da bir. Her yazım
    buluşmadaki herkese bir güncelleme (okuma) olarak gidiyor; ışıkta beklerken boşuna
    yazılmıyor. Ekranda değerler yuvarlanmış gösterildiği için fark görünmez.
  - **Daha dar yeniden çizim:** arkadaş kartı ve buluşma ekranı konum izleyicisinin tamamını
    değil yalnız konumu izliyor (her yüklemede boşuna yeniden çizilmiyordu).
  - **Açılış:** ayarlar diskten okunurken Firebase aynı anda başlatılıyor (sırayla değil).
- **Bakılıp değiştirilmeyenler (zaten verimli ya da risk/kazanç oranı kötü):**
  - Harita eşitlemesi zaten birleştiriliyor (D46), avatarlar yalnız görünüşleri değişince
    çiziliyor, GeoJSON aynıysa gönderilmiyor.
  - GHSL bina yüksekliği: ızgara önbellekte, 300+ binada ayrı isolate (D54).
  - Konum akışının doğruluk/aralık ayarı: arka planda yeniden kurulamadığı için (D35)
    telefonda denenmeden değiştirilmedi (D59 "Ertelenen").
  - APK'yı mimariye göre bölmek: yayın işini değiştiriyor, CI'da denenmeden yapılmadı; Play'e
    AAB yüklenince kendiliğinden çözülüyor (§13.1 Mağaza hazırlığı).
- **Testler:**
  - Sahte harita kanalıyla ana harita: ön planda değişiklik haritaya gidiyor; arka planda
    cepte yürürken hiçbir yazım yok; dönünce tek eşitlemede kendi son konumum ve arkadaşın
    son konumu. Koruma kaldırılınca test kırılıyor (denendi: 3 gereksiz yazım).
  - Navigasyon: yaklaşık rotada 30 sn, gerçek rotada 2 dk; rotadan sapınca beklemeden.
  - Buluşma ilerlemesi: ilk/varış her zaman, yerinde beklerken yazılmıyor, 25 m / 1 dk / 5 dk.

### D61 — Mağaza giriş noktası: demo kodu üretim derlemesine girmez
- **Neden:** GELISTIRME_PLANI §12.2 (P1). Bugüne kadar tek giriş noktası vardı ve
  `BACKEND` boşsa **mock**'a düşüyordu.
  - Yanlış bir `.env` ile mağazaya, sahte Firestore'la çalışan bir uygulama gidebilirdi.
  - Sahte Firestore, demo dünyası ve demo hesapları her derlemede vardı.
- **Ne değişti:**
  - `lib/bootstrap.dart`: ortak açılış. Demo koduna bağımlı değil.
  - `lib/main.dart`: geliştirme/demo, eskisi gibi üç mod. Demo APK, uçtan uca testler ve
    `flutter run` bunu kullanıyor; davranış değişmedi.
  - `lib/main_prod.dart`: **mağaza**. `Backend.initFirebase` dışında bir yol yok; `BACKEND`
    ne yazarsa yazsın gerçek Firebase (`AppConfig.withBackend`). Firebase ayarları eksikse
    açılış hatası.
  - Mock arka ucu kuran kod `lib/demo/demo_backend.dart`'a taşındı. `Backend` artık demo
    dünyasını yalnız bir arayüz (`DemoSimulation`) üzerinden tanıyor.
  - Demo işlevi verilmeyen bir derlemede `BACKEND=mock` açılış hatası veriyor (sessizce
    sahte veriye düşmüyor).
- **Doğrulama:**
  - Test: `main_prod.dart`'ın içe aktarma zinciri sahte Firestore'a, demo dünyasına, demo
    arka ucuna ve sahte oturuma ulaşmıyor. `main.dart`'ın zinciri ulaşıyor (tarayıcının
    sağlaması).
  - Gerçek derleme (arm64 release, yerelde):

    | | `main.dart` (demo) | `main_prod.dart` (mağaza) |
    |---|---|---|
    | Dart kodu (`libapp.so`) | 8,26 MB | **7,54 MB** (−720 KB, −%9) |
    | APK | 53,2 MB | 52,5 MB |
    | İkili dosyada `FakeFirebaseFirestore` / `DemoWorld` / `MockAuthService` izi | 23 | **0** |

  - APK'nın büyük kısmı harita motorunun yerel kütüphanesi; mağazada AAB ile her telefon
    yalnız kendi mimarisini indiriyor.

### D62 — Mağaza hazırlığı: derleme betiği, mağaza metinleri, Play formlarının cevapları
- **Neden:** GELISTIRME_PLANI §13.1 madde 2. Play'de en uzun süren iş kapalı test (12 kişi ×
  14 gün); hesap açılınca beklemeden başlanabilsin.
- **Ne eklendi:**
  - `scripts/release/build_store.sh`: mağaza AAB'si.
    - `main_prod.dart` ile derler.
    - `.env`'de Firebase ayarı eksikse, yükleme anahtarı yoksa ya da demo uygulama kimliği
      (`ARKADA_DEMO_APP`) açıksa durur. Hata ayıklama anahtarıyla imzalı paket Play'e
      yüklenemez; yalnız derlemeyi denemek için `ALLOW_DEBUG_SIGNING=1`.
    - Sürüm kodu daldaki commit sayısı (hep artar), sürüm adı `pubspec.yaml`'dan.
    - Kod karıştırılıyor (`--obfuscate`); çökme kayıtlarını çözmek için semboller ayrı
      klasörde. Uygulamada tür adına dayanan kod yok (kontrol edildi), karıştırma davranışı
      değiştirmez.
  - `fastlane/metadata/android/{tr-TR,en-US}/`: başlık, kısa ve uzun açıklama. fastlane
    düzeninde, ileride `fastlane supply` ile otomatik yüklenebilir.
    - Yalnız uygulamada gerçekten olan özellikler yazıldı.
    - Başka marka adı, "en iyi / #1 / ücretsiz" gibi Play'in yasakladığı ifadeler yok; bir
      test hem bunu hem uzunluk sınırlarını (30/80/4000) denetliyor.
  - `docs/play/README.md`: Play Console'a yapıştırılacak cevaplar.
    - Adım sırası.
    - İnceleme erişimi: Firebase test telefon numarasıyla.
    - **Data safety:** gizlilik politikasıyla birebir. Hizmet sağlayıcılar (Firebase, ORS,
      Photon) ve kullanıcının başlattığı Google Maps aktarımı Play'in tanımına göre "paylaşma"
      sayılmıyor.
    - Arka planda konum ve ön plan servisi beyan metni, 30 sn'lik video senaryosu.
    - İçerik derecelendirmesi, hedef kitle (13+), reklam yok.
- **Elle yapılacaklar (🧑):** Play hesabı, yükleme anahtarı, gerçek Firebase, AAB'yi kapalı teste
  yükleme, video çekimi, ekran görüntüleri.
- **Ertelenen:** CI'dan Play'e otomatik yükleme (`fastlane supply` + servis hesabı anahtarı):
  Play hesabı ve kota açılınca.

### D63 — Davet bağlantısı ve QR kod: e-posta/telefon paylaşmadan arkadaş ekleme
- **Neden:** GELISTIRME_PLANI §5.2 ve §13.1 madde 3.
  - Bugüne kadar arkadaş eklemenin tek yolu karşı tarafın tam e-postasını ya da telefonunu
    bilmekti.
  - Kapalı testte 12 kişiyi eklemek için de en kolay yol bu.
- **Nasıl çalışır:**
  - Arkadaşlar → Ekle → **Davet bağlantısı / QR kod**. Uygulama `invites/{kod}` belgesini
    oluşturur: sahibinin kimliği ve görünen adı, 48 saat geçerli.
  - Kod 10 karakter, kriptografik rastgele, karıştırılan harfler (0/O, 1/l/I) yok: 57^10
    olasılık.
  - Bağlantı `https://<proje>.web.app/i/<kod>`, QR aynı bağlantı. Kopyala ve sistemin paylaş
    menüsü (`share_plus`) var.
  - Açılış yolları:
    - Bağlantı Android'de uygulamayı açar (App Links; e-posta giriş bağlantısıyla aynı alan adı
      ve `assetlinks.json`).
    - Uygulama yoksa ya da doğrulama yoksa Hosting'deki davet sayfası açılır: "Arkada'da aç"
      (`arkada://i/<kod>`) ve Google Play bağlantısı.
  - Açan kişiye "X seni davet ediyor, istek gönderilsin mi?" diye sorulur. Onaylarsa sahibine
    normal bir **arkadaşlık isteği** gider; sahibi kabul edince arkadaş olurlar.
  - Bağlantı giriş yapılmadan açılırsa bekletilir; giriş ve rıza bitince ana ekran sorar.
  - Tekrar açılan sayfada aynı bağlantı görünür. Bitmesine 6 saatten az kaldıysa yenisi
    oluşturulur. **Yeni bağlantı** eskisini hemen siler (yanlış yere gittiyse).
- **Gizlilik ve güvenlik kararları:**
  - **Bağlantı kendiliğinden arkadaş yapmaz**, yalnız istek gönderdirir. Sızan bir bağlantıyla
    yabancı biri haritada göremez; sahibi her isteği görüp reddedebilir. Daha hızlı "otomatik
    arkadaş" seçeneği bu yüzden seçilmedi; kuralları da karmaşıklaştırırdı.
  - Kurallar:
    - Okuma koduyla tek tek, giriş yapmış herkes.
    - Listeleme yalnız sahibine (kendi bağlantısını bulmak, hesabı silerken temizlemek).
    - Oluşturma yalnız kendi adına; kod biçimi, alanlar, ad uzunluğu, en çok 48 (+1) saat
      geçerlilik denetleniyor.
    - Değiştirme yok, silme yalnız sahibinden.
  - Engellenen biri bağlantıyı açsa da istek kuralı reddeder (D43); uygulama "İstek
    gönderilemedi" der.
  - Süresi dolan bağlantı Firestore TTL ile silinir (`invites.expiresAt`). Hesap silinince
    bütün davetler silinir. Gizlilik politikasına (TR/EN) eklendi.
  - Uygulama içi QR okuyucu yok: telefonun kamerası bağlantıyı açıyor. Böylece kamera izni ve
    yerel tarayıcı kütüphanesi gerekmiyor.
- **Bulunan hata:** "Yeni bağlantı" düğmesi `setState`'e Future döndüren bir kısa işlev
  veriyordu. Hata ayıklama derlemesinde bu bir istisna, düğme hiçbir şey yapmıyordu. Widget
  testi yakaladı, düzeltildi.
- **Testler:**
  - Model: kod biçimi, rastgelelik ve karıştırılan harfler; bağlantı oluşturma ve geri okuma;
    sahte yollar.
  - Depo: aynı bağlantının yeniden kullanımı, 6 saat kala yenisi, "yeni bağlantı" eskisini
    siler, süre dolumu, ad kırpma, hesap silme.
  - Ekran: QR ve bağlantı, kopyalama, yenileme; erişilebilirlik denetimi (%100 ve %200 yazı).
  - Ana ekranda gelen davet: soruluyor; onaylanınca istek gidiyor (arkadaşlık oluşmuyor),
    vazgeçince gitmiyor. Geçersiz bağlantı, kendi bağlantım ve zaten arkadaş olduğum kişi
    için uyarı.
  - Kurallar (+3, toplam 50): oluşturma sınırları, okuma/listeleme/silme, açanın istek
    gönderebilmesi ama arkadaş listesine yazamaması, engellenenin gönderememesi, hesap
    silmede davetlerin temizlenmesi.
  - Android derlemesinde (birleştirilmiş manifest) `/i/` yolu ve `arkada://i` şeması
    doğrulandı.
- **Yalnız telefonda/CI'da doğrulanabilen:** bağlantıya dokununca uygulamanın gerçekten
  açılması (BLOCKERS §5b).

### D64 — Boş ve hata durumları; karşılama ekranları ertelendi

- **Bağlam:** GELISTIRME_PLANI §4.9–§4.10, §13.1 4. sıra. Kapalı testteki kişilerin ilk
  dakikası: arkadaşı yok, konum izni vermemiş olabilir, bağlantısı kopuk olabilir. Önceden
  ekran bunları söylemiyordu; boş harita "uygulama çalışmıyor" gibi görünüyordu.
- **Karar: ana ekranda üç bilgi şeridi** (arama çubuğunun altında, hayalet/durum şeritlerinin
  yanında):
  - **"Henüz arkadaşın yok · Davet et":** arkadaş ve bekleyen giden istek yoksa. Dokununca
    davet sayfası (QR + bağlantı, D63) açılır.
  - **"Konum izni kapalı · Aç":** dokununca neye göre davranır:
    - izin hiç sorulmadıysa: açıklamalı izin akışı;
    - kalıcı olarak reddedildiyse: uygulamanın ayarları;
    - telefonun konumu kapalıysa: telefonun **konum** ayarları. Önceden açılıştaki bildirim
      bu durumda da uygulama ayarlarını açıyordu; orada konum servisi açılamaz. Düzeltildi
      (`LocationSource.openLocationSettings`).
  - **"Çevrimdışı · değişiklikler bağlantı gelince gönderilecek":** Firestore'un kendi
    bağlantı bilgisinden (`users/<ben>` dinleyicisinde `isFromCache`); ayrı istek ya da paket
    yok.
    - Yalnız 5 sn'den uzun kopmalarda görünür. Açılıştaki ilk önbellek görüntüsünde ve kısa
      kopmalarda yanıp sönmez (`settledOnline`).
    - Uygulama arka plandayken dinlenmez (D59).
- **Ayarlardan dönünce:** kullanıcı izni verip uygulamaya dönünce izin yeniden okunur ve
  paylaşım kendiliğinden başlar. Önceden uygulamayı kapatıp açmak gerekiyordu. İzin penceresi
  açıkken gelen "ön plana döndü" olayına karışılmaz.
- **Arkadaşlar ekranı boşken:** tek satırlık yazı yerine başlık, açıklama ve iki düğme:
  **Davet bağlantısı / QR kod** ve **E-posta ya da telefonla ara**.
- **Erişilebilirlik taramasında bulunan eski hatalar:**
  - Taramadaki "harita" kaydı ilk açılıştaki izin penceresinin altında kalıyordu. Pencerenin
    altındaki düğmeler ekran okuyucudan gizli olduğu için hiç ölçülmüyordu (D57'deki eksik).
    Artık harita pencere kapalıyken taranıyor; pencere ayrı bir kayıt.
  - Bu tarama üç gerçek sorun buldu, düzeltildi:
    - Yürüyüş/araç seçicinin dokunma alanı 40 dp'ydi; artık 48 dp. Görünen yükseklik aynı.
    - Hayalet mod düğmesi test yazı tipinde 46 dp genişliğindeydi; artık en az 48 dp.
    - Arama çubuğundaki ipucu yazısının kontrastı 3,3:1'di; artık 4,8:1 (WCAG AA).
  - %200 yazıda "Ayarları aç" bildirim düğmesi taşıyordu. Etiket "Ayarlar" oldu.
- **Ertelenen: karşılama (onboarding) sayfaları (§4.9).** Girişten önce 3–4 sayfalık tanıtım,
  emülatördeki uçtan uca testin ilk adımlarını değiştirir. Bu test 13 Aralık'a kadar
  çalıştırılamıyor (D55). Yeni şeritler ve boş durumlar ilk dakikanın asıl ihtiyacını
  karşılıyor. Tanıtım sayfaları CI döndükten sonra, E2E ile birlikte yapılacak.
- **Ertelenen: "harita yüklenemedi" kartı (§4.10).** Harita stili uygulamanın içinden
  yükleniyor, yani pratikte hata vermiyor. Karolar ağdan gelmezse çevrimdışı şeridi zaten
  görünüyor. Karo hatalarını ayırt etmek telefonda denenmeli.
- **Testler:**
  - `settledOnline`: hemen çevrimiçi; çevrimdışı ancak süre dolunca; tekrar yok; kapanınca
    bekleyen zamanlayıcı yazmıyor.
  - Ana ekran:
    - arkadaşsızken şerit davet sayfasını açıyor, arkadaşı varken şerit yok;
    - kalıcı retteyse şerit uygulama ayarlarını açıyor; izin verilip dönülünce şerit
      kayboluyor ve paylaşım başlıyor (bu kod kapatılınca test başarısız oluyor);
    - telefonun konumu kapalıyken hem bildirim hem şerit konum ayarlarını açıyor;
    - çevrimdışı şeridi.
  - Arkadaşlar ekranı boşken iki düğme doğru sayfaları açıyor.
  - Erişilebilirlik (%100 ve %200 yazı): üç şeridin birlikte göründüğü harita, boş arkadaş
    listesi, ilk açılış penceresi.
  - Toplam 234 Dart testi.
- **Yalnız telefonda/CI'da doğrulanabilen:**
  - gerçek bağlantı kopmasında şeridin görünmesi;
  - Android ayarlarından dönüşte paylaşımın başlaması.

### D65 — "Geliyorum 👋": arkadaşın "Müsaitim" durumuna tek dokunuşla yanıt

- **Bağlam:** GELISTIRME_PLANI §5.17, §13.1 5. sıra. "🙋 Müsaitim" durumunun amacı buluşmayı
  başlatmak. Önceden durumu gören arkadaşın uygulama içinde verebileceği bir cevap yoktu;
  başka bir uygulamadan yazmak gerekiyordu.
- **Kullanım:**
  - Arkadaşın durumu "🙋 Müsaitim" ise kartında **Geliyorum 👋** düğmesi çıkar.
  - Dokununca "Gönderildi ✓ Mehmet uygulamada görecek." yazar; **Geri al** ile yanıt silinir.
  - Durum sahibi haritadaki kendi durum şeridinde "👋 Ayşe geliyor", "Ayşe ve Can geliyor",
    "Ayşe ve 2 kişi daha geliyor" görür. Uygulama açıkken yeni bir yanıt gelince alt kısımda
    kısa bir bildirim (SnackBar) çıkar.
  - **Anlık bildirim (FCM) yok:** Spark planında sunucu kodu yok (§5.1). Kartta "uygulamada
    görecek" yazması bu yüzden.
- **Veri:** `statuses/{sahip}/replies/{yanıtlayan}`:
  `{kind: 'coming', statusAt, createdAt (sunucu), expireAt (TTL)}`.
  - Belge kimliği yanıtlayanın uid'si: kişi başına tek yanıt, çift dokunuş çift kayıt
    yapmaz.
  - `statusAt` = yanıtlanan durumun `updatedAt`'i. Sahibi yeni bir durum koyunca eski yanıtlar
    o duruma sayılmaz; ayrıca silmek gerekmiyor.
  - `expireAt` = durumun bitişi + 1 saat; Firestore TTL siler (`replies` alanı
    `firestore.indexes.json`'da).
  - Metin, konum ya da ad yok. Ad, sahibin zaten okuyabildiği arkadaş profilinden gelir.
    Arkadaşı olmayan birinin (silinmiş, engellenmiş) yanıtı gösterilmez.
- **Kurallar:**
  - Yazma yalnız yanıtlayanın kendi belgesine, kendi durumuna değil.
  - Durumu görebilen arkadaş yazabilir (sahibi konumunu onunla paylaşıyor; durumu okuma
    kuralıyla aynı koşul).
  - Durum süresi dolmamış "Müsaitim" olmalı: sunucu saatiyle `updatedAt + hours`.
  - `statusAt` durumunkiyle aynı olmalı; `kind` yalnız `coming`; alan listesi sabit;
    `createdAt` sunucu zamanı.
  - Okuma: sahibi hepsini, yanıtlayan yalnız kendininkini. Silme: ikisi de.
- **Temizlik:**
  - Durum kaldırılınca (elle, çıkışta) önce yanıtlar, sonra durum silinir. Ters sırada bazı
    istemciler silinen belgenin alt koleksiyonunu listelemiyor; test bu hatayı yakaladı.
  - Hesap silinince: durumuma gelen yanıtlar ve arkadaşların durumuna verdiğim yanıtlar.
  - Gizlilik politikası (TR/EN) ve Play Data safety notu güncellendi. Rıza sürümü
    artırılmadı: yeni bir veri türü değil, durumun küçük bir uzantısı, yalnız iki kişi
    arasında görünüyor.
- **Performans:** Sahibi yanıtları yalnız etkin bir "Müsaitim" durumu varken dinler
  (uygulama arka plandayken dinlemez, D59). Gelenler listesi değer eşitliğiyle karşılaştırılır:
  arkadaşların konumu her güncellendiğinde ana ekran yeniden çizilmez.
- **Demo:** demo kullanıcısı "Müsaitim" koyarsa Ayşe 20 sn sonra "Geliyorum" der (durum o
  arada değişmediyse). Süre uzun tutuldu: uçtan uca test durumu birkaç saniyede kaldırıyor,
  bildirim o teste karışmasın. Seed'de Mehmet zaten "Müsaitim": demo kullanıcısı yanıtı
  hemen deneyebilir.
- **Testler:**
  - Kurallar (+3, toplam 53):
    - kim yazar ve okur;
    - yalnız etkin "Müsaitim" durumuna ve o duruma bağlı yanıt; alan denetimleri;
    - geri alma ve temizleme;
    - hesap silme akışına yanıtlar eklendi.
    - "Müsaitim" denetimi kaldırılınca kural testi başarısız oluyor.
  - Depo: yaz, dinle, eski duruma sayılmama, geri alma, durum kaldırılınca silme; hesap
    silme.
  - Demo botu: yalnız "Müsaitim"e yanıt; durum arada kalkarsa yanıt yok.
  - Ekran:
    - arkadaş kartında gönder, geri al;
    - yeni durumda düğme geri gelir;
    - başka durumda düğme yok.
  - Ana ekran:
    - gelenlerin adları ve yalnız yeni gelen için bildirim;
    - arkadaş olmayanın ve eski duruma verilen yanıtın sayılmaması;
    - durum kalkınca satırın gitmesi.
  - İki filtre (eski duruma ait yanıt, eski yanıtla "gönderildi" görünümü) bozulunca ekran
    testleri başarısız oluyor.
  - Erişilebilirlik (%100 ve %200 yazı): "Müsaitim" arkadaş kartı.
  - Toplam 240 Dart testi.
- **Sonraya:**
  - Anlık bildirim (FCM ya da Blaze'de Cloud Functions, §5.1).
  - Başka durumlara tepki ("☕ Ben de").
  - Uçtan uca testte yanıt akışı.

### D66 — Gerçek yazı tipiyle ekran görüntüsü testleri ve buldukları

- **Bağlam:** GELISTIRME_PLANI §13.1 6. sıra. Widget testleri Flutter'ın test yazı tipiyle
  çiziliyor: her harf tam kare, emoji yok. Taşmayı yakalamak için iyi (gerçekten geniş), ama
  ekranın gerçekte nasıl göründüğünü göstermiyor. CI 13 Aralık'a kadar kapalı olduğu için
  emülatör görüntüsü de yok.
- **Karar:** `test/screenshots/real_font_test.dart`:
  - Flutter SDK'nın içindeki yazı tipleri yüklenir: Roboto (Android'in yazı tipi), Material
    simgeleri, Noto Color Emoji. Makinede DejaVu varsa ok, onay işareti gibi simgeler için o
    da yüklenir. Telefonda bunlar sistemin yedek yazı tiplerinden gelir.
  - Yazı tipi bulunamazsa testler düşmez, atlanır; neden konsola yazılır.
  - 12 ekran Türkçe ve İngilizce, telefon boyutunda çizilir:
    - giriş, harita, arkadaşlar, arkadaş kartı, davet, durum, buluşmalar;
    - buluşma ayrıntısı, yer arama, ayarlar, açık rıza, boş arkadaş listesi.
  - Gölgeler gerçek çizilir (test ortamı yerine siyah çizgi çiziyor); klavye odak çerçevesi
    ve "DEBUG" şeridi kapalı.
  - Denetim: hata ya da taşma yok. Normal yazı boyutunda hiçbir metin "…" ile kesilmiyor
    (gerçek harf genişlikleriyle). Bilerek kısaltılanlar gerekçeleriyle listede.
  - Görüntüler `build/screenshots/<dil>/` altına PNG yazılır (repoya girmez). CI bunları
    "ekran-goruntuleri" adıyla yükler. Görsel kontrol ve mağaza görselleri için taslak.
  - Altın (golden) karşılaştırma yapılmadı: her arayüz değişikliğinde görüntüleri
    güncellemek gerekir, farklı makinelerde piksel farkı çıkar. Asıl değer, görüntüleri
    gözle incelemek ve otomatik "kesilen metin" denetimi.
  - Harita bir platform görünümü olduğu için çizilmez; yerinde düz zemin var. Haritalı
    görüntüler emülatör testinden gelir.
- **Görüntüleri inceleyerek bulunan ve düzeltilen sorunlar:**
  - **Davet bağlantısıyla soğuk açılışta davet yok sayılıyordu.** İşleyici profili bir kez
    okuyordu; oturum henüz yüklenmediyse boş geliyor ve davet sessizce atılıyordu. Davet
    sayfası da aynı durumda kullanıcıya ham hata gösteriyordu ("Bad state: profil yok").
    - Artık ikisi de profil gelene kadar bekliyor (`waitForMyProfile`, en çok 10 sn).
    - Hata durumunda ne yapılacağını söyleyen bir cümle gösteriliyor.
    - İki widget testi eski kodla başarısız oluyor.
  - **Erişilebilirlik taraması davet sayfasının yalnız hata durumunu ölçüyordu** (aynı
    nedenle). Asıl sayfa ölçülünce seçilebilir bağlantı metninin 40 dp'lik bir uzun basma
    hedefi olduğu çıktı. Düz metin yapıldı; kopyalama ve paylaşma zaten düğmelerle.
    Tarama artık QR kodun göründüğünü de doğruluyor.
  - **🧁 (Tatlı çipi) Android 7–8'de kutucuk görünürdü:** Emoji 11'de geldi, uygulama
    Android 7.0'dan itibaren çalışıyor. 🍰 ile değiştirildi. Uygulamadaki bütün emojiler
    tarandı; geri kalanların hepsi Unicode 9 ya da öncesi.
  - **İngilizce giriş ipucu kesiliyordu** ("0532 123 45 67 or name@example.com"):
    "me@example.com" yapıldı.
  - **Arkadaş kartında "Geliyorum 👋"** durum ile "az önce güncellendi" satırının arasına
    sıkışmıştı. "Yanına git"in hemen üstüne taşındı: önce haber ver, sonra git.
- **Testler:** 24 ekran görüntüsü testi ve 2 davet testi (oturum yüklenirken açılan sayfa,
  bağlantıyla soğuk açılış). Toplam 266 Dart testi.

### D67 — Buluşmaya varış sırası ve 🏁 yarış modu

- **Bağlam:** Kullanıcının sorusu: 5 arkadaş aynı noktaya arabayla gidiyor. Birbirlerini anlık
  görüyorlar mı? Kim kaçta vardı, ilk varandan son varana sıralanabilir mi ("yarış modu")?
- **Önceki durum:**
  - **Haritada birbirini görme:** araçtayken her telefon 5–10 sn'de bir (≥50 m) konum yazar
    (D59). Diğerlerinin haritası Firestore dinleyicisiyle yaklaşık 1 sn içinde güncellenir.
    İşaretçiler arada kaydırılmıyor, atlıyor.
  - Haritada yalnız arkadaş olan ve konumunu paylaşanlar görünür; hayalet moddaki kişi
    görünmez. Arkadaş olmayan katılımcılar birbirinin konumunu görmez, yalnız mesafe/ETA'sını
    görür.
  - **Mesafe/ETA** yalnız yol tarifi ya da buluşma ayrıntısı ekranı açıkken (30 sn'de bir)
    yazılıyordu. Google Haritalar'la giden kişi listede "bilgi yok" kalıyordu.
- **Karar — varış zamanı (her buluşmada):**
  - `meetups/{id}.arrivals.{uid}` = sunucu saati. Kabul ettiğim ve süren bir buluşmanın
    noktasına kuş uçuşu 75 m (`Meetup.arrivalRadiusM`) yaklaşınca **bir kez** yazılır.
  - Yarıçap navigasyondaki 30 m'den geniş: park yeri ve GPS sapması için. Konum doğruluğu
    50 m'den kötüyse (baz istasyonu konumu) varış sayılmaz.
  - Yazan, uygulama genelindeki `MeetupReporter` (ana ekran izler). Konum takibinin her
    örneğini dinler: hangi ekran açık olursa olsun çalışır, arka planda konum alınıyorsa arka
    planda da.
  - Normal buluşmada da katılımcılar varış sırasıyla dizilir ve "Varış 18:42" görünür.
    Madalya, fark ve arka plan yayını yok.
- **Karar — yarış modu (isteğe bağlı):** oluştururken "🏁 Yarış modu" anahtarı, `race: true`.
  - Kabul eden katılımcı yoldayken mesafe/ETA'sını **arka planda da** yayınlar:
    - Tahmin: kuş uçuşu ×1,3, ortalama hıza bölünür.
    - Hız: bir kez ≥18 km/sa görülünce ya da harita modu "araba" ise araba hızı. Kırmızı
      ışıkta durunca ETA yürüyüşe dönüp fırlamaz.
    - Sıklık: en çok 15 sn'de bir, yalnız anlamlı değişince (D60 kuralı).
  - Yol tarifi ekranı açıksa o ekran rotaya göre daha doğru yayınlıyor; arka plan tahmini o
    buluşma için susar (`ActiveMeetupNavigation`).
  - Buluşma ayrıntısında:
    - "🏁 Yarış modu · 4 kişiden 2 kişi vardı" ve "🥇 İlk Ayşe geldi · 18:42".
    - 🥇🥈🥉, sonra "4.". Her varanın saati ve ilkinden farkı saniyesiyle ("+3 dk 20 sn").
    - Yoldakiler tahmini varışa göre dizilir.
  - Ana ekranda biri varınca kısa bildirim: "🏁 Can vardı — 3.", "🏁 Vardın — 2. sıradasın".
    Uygulama açıkken çalışır; anlık bildirim yok (Spark, §5.1).
- **Sıralama** (`Meetup.standings`):
  1. Varanlar, varış saatine göre.
  2. Son 10 dk'da bilgi yayınlamış yoldakiler: ETA'ya, eşitse mesafeye göre.
  3. Kabul edip bilgisi olmayanlar.
  4. Davetliler.
  5. Gelmeyenler.
  - Varış kaydı yoksa "vardı" diye yayınlanmış ilerleme de varış sayılır (ekrandan gelen eski
    bilgi).
- **Güvenlik:** yarış "hızlı gelen kazanır" demek. Trafikte hızı teşvik etmemek için:
  - Oluştururken ve yarış kartında "Güvenli sür: hız yapma, kurallara uy." yazar.
  - Navigasyon ekranında canlı sıra ya da rakip gösterilmez; sürerken bakılacak bir şey yok.
    Sıralama yalnız buluşma ayrıntısında ve varınca çıkan bildirimde.
- **Hayalet mod:** otomatik hiçbir şey yazılmaz; ne varış ne yarış mesafesi. Ekranı açıp yol
  tarifi almak bilinçli bir eylem; o ekranlar eskisi gibi yayın yapar.
- **Kurallar:**
  - Oluştururken `arrivals` boş olmalı; `race` isteğe bağlı bir bool. Sonradan
    değiştirilemez.
  - `ownArrivalOnly()`:
    - Kişi yalnız kendi girişini ekleyebilir, bir kez: üzerine yazamaz, silemez.
    - Değer `request.time` olmalı; kendi saatini yazıp öne geçemez.
    - Buluşmayı kabul etmiş olmalı ve buluşma sürüyor olmalı.
  - Hesap silinince (ayrılma yolu) kendi varışı da silinir; başkasınınkine dokunamaz.
  - Kural testi ilk denemede bir açık yakaladı: `addedKeys().hasOnly([me])` boş küme için de
    doğru olduğundan var olan varışın üzerine yazılabiliyordu. Küme eşitliğiyle düzeltildi.
- **Demo:** yarış buluşmasına davet edilen botlar bulundukları yerden noktaya düz çizgide
  "sürer". Süre 60 sn'nin 1–3 katı ve uid'e göre sabit, yani sıra hep aynı. Botlar haritada
  hareket eder, yolda ETA yayınlar, varınca varışı yazar. Buluşma bitince her zamanki
  hareketlerine döner.
- **Bilinen sınırlar (BLOCKERS §5c):**
  - Varış zamanını kişinin telefonu bildirir; sahte GPS ile hile mümkün. Arkadaşlar arası
    eğlence için kabul edildi.
  - Uygulama tamamen kapalıysa (§4) varış, uygulama noktada açıldığında yazılır.
- **Maliyet:** yarışta katılımcı başına en çok yaklaşık 4 yazım/dk. 5 kişilik 30 dakikalık
  bir yarış birkaç bin okuma tutar; Spark kotasının (50 bin/gün) içinde.
- **Gizlilik:** metin (TR/EN) ve Play Data safety notu güncellendi. Rıza sürümü artırılmadı:
  buluşma verisinin uzantısı, koordinat paylaşılmıyor. Rıza sürümü 2 zaten henüz yayınlanmış
  bir APK'da yok (D55).
- **Ayrıca düzeltildi:** "Buluşma oluştur" sayfası artık profili kendisi dinliyor. Ana ekran
  dışından açılırsa "Oluştur" sessizce hiçbir şey yapmıyordu (yeni test yakaladı).
- **Testler:**
  - 5 model/sıralama testi.
  - 5 yayıncı testi: bir kez varış, kötü doğruluk, hayalet mod, 15 sn sınırı ve kırmızı ışık,
    navigasyon açıkken susma, kabul etmeden yazmama.
  - 5 arayüz testi: oluşturma, TR/EN sıralama, normal buluşma, liste etiketi ve bildirim.
  - 1 demo yarışı testi ve 4 yeni kural testi (toplam 57).
  - Erişilebilirlik ve ekran görüntüsü listelerine yarış ekranı ile oluşturma sayfası eklendi.
  - Toplam 288 Dart testi.
  - Koruyucu kontroller tek tek bozularak denendi. Testler şunları yakaladı: bir kez varış,
    doğruluk sınırı, hayalet mod, navigasyon açıkken susma, kırmızı ışık, 15 sn sınırı, eski
    bilgiyi "yolda" saymama.
    - "Kırmızı ışık" önce kaçtı: varsayılan harita modu "araba" olduğu için test her durumda
      geçiyordu. Test "yürüyüş" moduna alındı.
    - Yayıncıdaki "kabul etmiş mi" kontrolü bozulunca test düşmüyor: yayıncı zaten yalnız
      kabul edilmiş buluşmaları alıyor (`acceptedMeetupsProvider`), kurallar da reddediyor.
      Bu kontrol üçüncü katman olarak kaldı.
    - "Bir kez varış" bozulunca yazım sonsuz döngüye giriyor (her yazım belgeyi değiştirip
      yeniden tetikliyor). Bu kontrolün önemini gösteriyor.

### D68 — Kullanım koşulları

- **Bağlam:** GELISTIRME_PLANI §15.1. Uygulamada kullanıcı içeriği var (durum metni, buluşma
  başlığı, ad, fotoğraf). Play'in kullanıcı içeriği politikası, yasak içeriği tanımlayan
  koşullar istiyor. Şimdiye kadar yalnız gizlilik politikası vardı.
- **Metin** (`assets/legal/terms_{tr,en}.md`, sürüm 1):
  - Hizmet "olduğu gibi"; konum ve ETA yanılabilir; **acil durum uygulaması değil** (112).
  - 13+ yaş; hesap kişisel, başkası gibi davranmak yasak.
  - **Israrlı takip yasağı:** birinin telefonunda onun bilgisi ve özgür isteği olmadan
    paylaşım açmak ya da paylaşıma zorlamak yasak; fark edilirse hesap kapatılır.
  - Yasak içerik: taciz, tehdit, nefret, cinsel içerik, çocuk istismarı (yetkililere
    bildirilir), şiddeti özendirme, başkasının kişisel bilgisini paylaşma, dolandırıcılık,
    spam, sistemi kötüye kullanma.
  - Şikâyet, engelleme, içerik kaldırma ve hesap askıya alma; hesabı silme hakkı.
  - **Trafik:** sürerken telefonla uğraşma; yarış modu eğlence içindir, hız sınırlarına uymak
    kullanıcının sorumluluğu (D67).
  - Üçüncü taraf hizmetler (OpenFreeMap/OSM, ORS, Photon, Google Maps), içerik hakları
    (içerik kullanıcının; yalnız hizmeti sunmak için kullanım izni), sorumluluk sınırı
    (tüketici hakları saklı), değişiklikler, Türk hukuku ve iletişim.
- **Uygulamada:**
  - Rıza ekranında "Kullanım koşullarını oku" bağlantısı ve **ayrı bir onay kutusu**. Açık rıza
    (KVKK) sözleşme kabulüyle tek kutuda birleştirilmedi: rıza, sözleşme şartına bağlanmış gibi
    görünmesin.
  - Ayarlar → Kullanım koşulları. Gizlilik ekranıyla aynı bileşen (`LegalTextScreen`), metin
    uygulamaya gömülü, internetsiz açılır.
  - Rıza kaydına `termsAccepted: true` eklendi. Kurallar bu alan olmadan kaydı reddediyor.
  - **Rıza sürümü 3:** koşullar eklendiği için herkes ekranı bir kez daha görüp onaylıyor.
    Rıza sürümü 2 hiçbir yayınlanmış APK'da olmadığından bu yalnız test kurulumlarını etkiler.
- **Web:** site derleyicisi `/kosullar` ve `/terms` sayfalarını aynı metinden üretiyor; menüde
  ve ana sayfada bağlantı var.
- **Uçtan uca test:** iki akış testi ve yayın duman testindeki adb dokunuşları üçüncü kutuyu da
  işaretliyor. Kutunun koordinatı akış testinden raporlanıyor; yedek olarak metinle
  aranıyor.
- **Testler:**
  - Rıza akışı: üç kutu işaretlenmeden devam edilemiyor; kayıtta `termsAccepted`.
  - Rıza ekranından koşullar açılıyor; koşullar ekranı ve yer tutucu.
  - TR ve EN metinlerinin bölümleri birebir aynı; yalnız `{{contact}}` yer tutucusu var.
  - Erişilebilirlik listesine koşullar ekranı; 2 yeni kural testi.
- 🧑 **Avukat okuması** gerekiyor (BLOCKERS §7).

### D69 — Zorunlu güncelleme: `config/app.minBuild`

- **Bağlam:** GELISTIRME_PLANI §15.2. Yayından sonra güvenlik kuralları ya da veri biçimi
  değiştiğinde eski sürümler sessizce bozulur: yazımları reddedilir, kullanıcı nedenini
  bilmez. İlk yayından önce eski sürümleri durdurmanın bir yolu olmalı (planda §10.4'te P2
  idi, öne alındı).
- **Karar:**
  - Firestore'da `config/app` belgesi: `minBuild` (sayı) ve isteğe bağlı `storeUrl` (https).
  - Kurallar: herkes okur (giriş ekranından önce de gerekiyor), kimse yazamaz; yalnız konsoldan
    ya da yönetici araçlarıyla değişir.
  - Uygulama kendi sürüm kodunu `APP_BUILD` derleme tanımından bilir. Mağaza betiği bunu
    `--build-number` ile aynı değerle veriyor.
  - Remote Config ya da `package_info_plus` eklenmedi: ek bağımlılık ve yerel kod yok. Bedeli,
    sürüm kodunun iki yerde verilmesi; tek betikte olduğu için kabul edildi.
  - `APP_BUILD` verilmemişse (0: geliştirme, demo, CI) denetim hiç yapılmaz, belge okunmaz.
    Böylece CI'ın her çalıştırmada farklı sürüm kodu kullanması karışıklık çıkarmaz.
  - `appBuild < minBuild` ise `AuthGate` her şeyden (girişten bile) önce
    `UpdateRequiredScreen` gösterir:
    - "Güncelleme gerekiyor", "Mağazada güncelle" düğmesi ve konum gönderimi durur.
    - Düğme `storeUrl` varsa onu, yoksa Android'de Play sayfasını açar. iPhone'da App Store
      kimliği yayından sonra belli olacağı için adres verilmemişse düğme gizlenir.
  - Belge canlı dinlenir: `minBuild` yükseltilince açık uygulamalar da hemen durur. Okunamazsa
    (çevrimdışı ilk açılış, hata) engellenmez.
  - Maliyet: uygulama açılışı başına 1 okuma.
- **Kullanım:** uyumsuz değişiklikten önce yeni sürümü yayınla, sonra `minBuild`'i yükselt
  (README §5 adım 9, docs/play §7).
- **Testler:**
  - Girişten önce engelleme ve mağaza adresi.
  - Uygulama açıkken yükseltme; aynı sürüm desteklenir; Android dışında adres yoksa düğme yok.
  - Geliştirme derlemesi engellenmez; http adres yok sayılır.
  - Konum gönderimi durur.
  - 1 kural testi (toplam 58).
  - Geliştirme derlemesinin muafiyeti iki katmanlı (belge hiç okunmuyor ve karşılaştırmada
    0 dışlanıyor); biri bozulunca test düşmüyor, ikisi birden bozulunca düşüyor.

### D70 — Yatay ekran düzeni

- **Bağlam:** GELISTIRME_PLANI §15.3. Android ve iOS yatay dönmeye açık ama hiç
  denenmemişti. Araç tutucusunda telefon çoğu zaman yatay duruyor; yarış modu (D67) ile bu
  daha da önemli oldu.
- **Yöntem:** gerçek yazı tipli ekran görüntüsü testi (D66) her ekranı dikey (1080×2400) ve
  yatay (2400×1080) çekiyor. Yataylar `build/screenshots/<dil>/yatay/` altında. Yatayda
  taşma olursa test düşüyor.
  - Yeni çekimler: navigasyon (konum bekleniyor), bütün şeritlerin açık olduğu ana harita
    (hayalet mod, durum, konum izni kapalı, çevrimdışı) ve rotası çizilmiş navigasyon.
  - Toplam 17 ekran × 2 dil × 2 yön = 68 çekim (önce 28).
- **Bulunan ve düzeltilen sorunlar:**
  - **Navigasyon** yatayda 26 pt taşıyordu: üst çubuk, alt panel ve düğmeler üst üste
    binmişti.
    - Genişlik yükseklikten büyük ve en az 600 pt ise üst çubuk ve harita düğmeleri solda,
      bilgi paneli sağ altta (en çok 440 pt ya da ekranın yarısı; gerekirse kendi içinde
      kayar).
    - Harita ortada açık kalıyor. Dikey düzen değişmedi.
  - **Ana harita**, bütün şeritler açıkken yatayda taşıyordu.
    - Şeritler artık alt düğmelerin üstünde kalan alanda kendi içinde kayıyor.
    - Bu alan içerik kadar yer kaplıyor; boş kısmı haritaya dokunmayı engellemiyor.
  - **Açık rıza** ekranında dikeyde %60'a kadar çıkan alt panel, yatayda bilgiyi neredeyse
    tamamen kapatıyordu. Yatayda iki sütun: bilgi solda, kutular ve düğmeler sağda tam
    yükseklikte.
  - **Giriş** formu yatayda ekran boyunca uzuyordu. En çok 560 pt; kenar boşluğu listenin
    içinde, kaydırma her yerden çalışıyor.
- **Değişmeyenler:**
  - Dönme kilitlenmedi: tablet ve araç tutucusu kullanıcıları yatay istiyor.
  - Ayarlar, arkadaşlar, buluşmalar gibi liste ekranları yatayda zaten düzgündü; dokunulmadı.
  - E2E koordinatlı dokunuşlar dikeyde ölçülüyor, etkilenmedi.
- **Testler:** 336 Dart testi (68'i gerçek yazı tipiyle ekran görüntüsü).
- **Sınır:** yatay düzen yalnız testte görüldü; 🧑 gerçek telefonda araç tutucusunda bakılacak
  (§15.7 saha testi).

### D71 — Israrlı takibe karşı uyarılar: yeni izleyici ve dönemsel hatırlatma

- **Bağlam:** GELISTIRME_PLANI §15.4. Konum paylaşan uygulamaların en büyük riski şu: biri
  telefonu bir anlığına alıp kendini arkadaş ekler, ya da gizlediğin birine paylaşımı yeniden
  açar. Sahibi bunu fark etmez.
- **Karar:**
  - **Yeni izleyici şeridi.** Konumunu görebilen biri eklendiğinde haritanın en üstünde bir
    şerit çıkar: "👀 Ayşe artık konumunu görebilir" (birden çok kişiyse "… ve 2 kişi daha").
    - Kapsam: yeni arkadaş, ya da kapatılmış paylaşımın yeniden açılması.
    - Şerit kendiliğinden kaybolmaz.
    - Şeride dokununca "Konumumu kimler görüyor" açılır ve yeni kişiler orada "Yeni"
      etiketiyle görünür. ✕ yalnızca kapatır.
  - **Kapatılan uyarının takibi.** Yeni izleyici şeridi kapatılınca en geç 7 gün sonra bir
    hatırlatma daha gelir. Şeridi telefonu alan kişi kapatmış olsa bile sahibinin haberi
    olur.
  - **Dönemsel hatırlatma.** 30 günde bir şerit çıkar: "🔒 Konumunu N kişi görebiliyor ·
    gözden geçir".
    - Hayalet modda beklemeye alınır, çünkü o sırada kimse görmüyor.
    - Uygulama haftalarca açık kalsa da ön plana her dönüşte yeniden bakılır.
  - **Ayarlar ve liste.**
    - Ayarlar'da "Konumumu kimler görüyor" satırı kaç kişinin gördüğünü yazar. Hayalet modda
      "Kimse" yazar.
    - Listede her arkadaşın eklenme tarihi görünür.
  - **Saklama.** Bilinen izleyiciler hesaba göre yalnızca cihazda (SharedPreferences)
    saklanır. Sunucuya hiçbir şey yazılmaz, kural değişmedi, okuma maliyeti yok.
    - Hesap silinince bu kayıtlar da silinir.
    - Gizlilik politikasının "cihazdaki ayarlar" maddesine eklendi.
  - **İlk açılış.** Bir cihazda bir hesapla ilk açılışta mevcut arkadaşlar sessizce bilinir
    sayılır; ilk dönemsel hatırlatma bir ay sonra gelir.
    - İlk yüklemede önbellekten eksik gelmiş eski bir arkadaşlık sonradan görünebilir. İlk
      açılıştan en az 1 gün önce kurulmuşsa yeni sayılmaz.
    - Bir günlük pay, telefon saati ileri olsa da yeni izleyicinin kaçmaması için.
  - **Anlık bildirim yok.** Bu, yerel bildirim eklentisi, Android 13 bildirim izni ve yeni
    yerel kod demek. Ayrıca arka planda arkadaş listesi zaten dinlenmiyor (D59). Bunun yerine
    uyarı uygulama açılınca, kapatılana kadar görünür.
- **Test sırasında bulunan hata:** girişte arkadaş listesi önce çıkış yapılmış halin boş
  listesiyle geliyordu. Bu yüzden bütün arkadaşlar "yeni" görünüyordu. Çözüm:
  - liste yeniden yüklenirken karar verilmez;
  - başka hesabın listesi yok sayılır.
- **Testler:**
  - 9 birim testi: ilk açılış, yeni izleyici, sıralama, yeniden açılan paylaşım, eski
    arkadaşlık, hayalet mod, kimse görmüyor, hesap ayrımı ve silme.
  - 4 ekran testi: şerit, "Yeni" etiketi, ✕ ve bir hafta sonra hatırlatma, Ayarlar'daki
    sayı.
  - Erişilebilirlik: 2 yeni ekran, %100 ve %200 yazı.
  - Gerçek yazı tipli yeni görüntü: `18_yeni_izleyici`, dikey ve yatay.
  - E2E: Deniz kabul edilince şerit haritada görünüyor ve kapatılıyor.
  - Mutasyon denemeleri yakalandı: yükleme koruması, budama, 7 günlük takip, hayalet mod.
- **Sınır:** telefonu alan kişi şeridi kapatıp 7 gün içinde arkadaşlığı da silerse iz
  kalmaz. Sunucuda kayıt tutan bir "son eklenenler" geçmişi Spark'ta Cloud Functions
  olmadan güvenilir yazılamaz; ileride bakılabilir.

### D72 — Yarış ilerlemesinde sunucu saati; iOS gizlilik bildirimi

- **Bağlam:** GELISTIRME_PLANI §15.5 ve §15.6.
- **Sunucu saati:**
  - Buluşmadaki mesafe/ETA kaydının `updatedAt` alanı telefon saatinden yazılıyordu. Saati
    yanlış bir telefonun bilgisi başkalarında "eski" görünebiliyor ya da 10 dakikalık
    tazelik eşiğini (D67) şaşırtıyordu.
  - Artık sunucu saatiyle yazılıyor; varış zamanı zaten öyleydi.
  - Telefondaki `updatedAt` yalnız yerelde, ne zaman yeniden yazılacağına karar vermek için
    kullanılıyor (D60).
  - Kurallar artık kendi ilerleme kaydını denetliyor: yalnız `distanceM`, `etaS`,
    `updatedAt`, `arrived`; negatif olmayan sayılar; `updatedAt == request.time`. Önceden
    içerik hiç denetlenmiyordu (keyfi alan, büyük metin yazılabiliyordu).
  - Değişmeyen ya da silinen kayda bakılmıyor.
  - Mesafe ve ETA hâlâ kişinin kendi beyanı (BLOCKERS §5c).
- **iOS gizlilik bildirimi:** `ios/Runner/PrivacyInfo.xcprivacy` eklendi ve Runner hedefinin
  kaynaklarına bağlandı.
  - İzleme yok.
  - Toplanan türler Play "Veri güvenliği" beyanıyla aynı: kesin ve yaklaşık konum, ad,
    e-posta, telefon, kullanıcı kimliği, fotoğraf, diğer kullanıcı içeriği. Hepsi hesaba
    bağlı ve yalnız uygulama işlevi için.
  - Gerekçe isteyen API: UserDefaults, CA92.1 (uygulamanın kendi ayarları). Eklentiler ve
    Flutter kendi bildirimlerini getiriyor.
  - Burada macOS olmadığı için iOS derlemesi yapılamadı. Dosyanın pakete girdiği ve
    türlerin Play beyanıyla uyumu metinden test ediliyor; derleme CI'ın iOS işinde (`[ios]`)
    doğrulanacak.
- **Testler:**
  - 1 kural testi (toplam 59): telefon saati, negatif mesafe, yanlış tür, fazladan alan.
  - 1 model testi, 3 bildirim testi.
  - Mutasyon denemeleri yakalandı: kuralda saat koşulu, projede kaynak satırı.

### D73 — Çökme raporları: Firebase Crashlytics, rızaya bağlı

- **Bağlam:** GELISTIRME_PLANI §2.10 ve §15.1. Canlıdaki çökmeleri görmenin bir yolu yoktu.
  Crashlytics ücretsiz ve Spark'ta çalışıyor.
- **Karar:**
  - `firebase_crashlytics` eklendi. Yalnız gerçek Firebase modunda kullanılıyor: mock ve
    emulator modunda, testlerde boş raporlayıcı (`NoopCrashReporter`) var. Crashlytics yalnız
    `lib/core/monitoring/firebase_crash_reporter.dart` içinde.
  - **Varsayılan kapalı.** AndroidManifest'te `firebase_crashlytics_collection_enabled=false`,
    Info.plist'te `FirebaseCrashlyticsCollectionEnabled=false`. Hiçbir derleme kendiliğinden
    göndermiyor; demo, emulator ve E2E çalıştırmaları hiç rapor göndermez.
  - **Ne zaman açılır:** oturum açık, güncel rıza (sürüm 4) onaylanmış ve Ayarlar → **Çökme
    raporları** açık (varsayılan açık).
    - Rıza yoksa toplama durur. O sırada olan çökme cihazda bekler ve rıza gelince gönderilir.
    - Kişi Ayarlar'dan kapatırsa toplama durur ve cihazda bekleyen raporlar gönderilmeden
      silinir.
    - Oturum ya da rıza yüklenirken karar verilmez. SDK son kararı kendisi sakladığı için
      açılıştaki çökme de doğru yere gider.
  - **Hata ayıklama derlemesi hiç göndermez:** geliştirici çökmeleri karışmasın.
  - **Yakalanan hatalar:** Flutter çerçevesinin yakaladığı hatalar (`FlutterError.onError`)
    ve yakalanmamış zaman uyumsuz hatalar (`PlatformDispatcher.onError`), ölümcül olarak.
    Önceki davranış korunuyor: hata yine konsola ve günlüğe yazılıyor.
  - **Kişisel veri yok:** kullanıcı kimliği (`setUserIdentifier`), özel anahtar ve günlük
    satırı yazılmıyor. Bir test bunu ve Crashlytics'in tek dosyada kalmasını denetliyor.
    Bu yüzden rapor hesaba bağlı değil: destek isteğinde kişinin raporunu bulmak zor, kabul
    edildi.
  - **Rıza metni sürüm 4.** Rıza ekranına çökme raporları maddesi eklendi; herkes yeni metni
    bir kez daha onaylar. Gizlilik politikası sürüm 3: veri, amaç (açık rıza), hizmet
    sağlayıcı, saklama (Google'da 90 gün) ve geri alma.
  - **Bildirimler:**
    - iOS gizlilik bildirimine kilitlenme ve tanılama verisi eklendi; kimliğe bağlı değil,
      uygulama işlevi için. Crashlytics'in kendi bildirimiyle aynı (firebase-ios-sdk deposundan
      bakıldı).
    - Play "Veri güvenliği" notlarına kilitlenme günlükleri, tanılama ve cihaz/diğer kimlikler
      eklendi (isteğe bağlı). Mağaza açıklamasındaki "analitik yok" cümlesi buna göre
      düzeltildi.
  - **Crashlytics Gradle eklentisi eklenmedi.**
    - FlutterFire eklentisi `com.crashlytics.RequireBuildId=false` kaynağını kendisi
      getiriyor; derleme kimliği olmadan da açılışta çökme yok. Release APK'da
      doğrulandı: kaynak ve kapalı toplama ayarı pakette.
    - Bedeli: yerel Android (Java/Kotlin) yığınları Crashlytics'te karışık görünür.
      `mapping.txt` her mağaza sürümünde sembollerle birlikte saklanıyor; gerekirse elle
      çözülür.
  - **Dart sembolleri:** `UPLOAD_CRASHLYTICS_SYMBOLS=1 scripts/release/build_store.sh`
    sembolleri Firebase CLI ile yüklüyor (`crashlytics:symbols:upload`). Karıştırılmış bir
    derlemenin sembolleriyle `--dry-run` denendi ve çalıştı; gerçek yükleme Firebase girişi
    ister.
- **Doğrulanamayanlar:**
  - Gerçek Firebase projesi ve cihaz henüz yok; raporun konsola gerçekten düştüğü ilk
    mağaza/iç test derlemesinde görülecek.
  - Emulator modundaki E2E (ilk tam CI çalıştırması) uygulamanın Crashlytics'le açıldığını doğrulayacak.
  - iOS derlemesi CI'ın iOS işinde doğrulanacak.
  - Firebase'in Play beyan sayfası ve 90 günlük saklama süresi henüz kontrol edilmedi;
    🧑 formu doldururken karşılaştırılacak (BLOCKERS §7).
- **Testler:**
  - 11 birim testi: rıza/oturum/Ayarlar kararı, Crashlytics çağrı sırası (önce bekleyenleri
    gönder, vazgeçince sil, hata ayıklamada gönderme), hata yakalayıcılar.
  - 2 ekran testi: rıza ekranı ve Ayarlar anahtarı.
  - 3 yapılandırma testi: iki platformda varsayılan kapalı; tek dosya, kimlik yok.
  - iOS bildirim testi genişletildi.

### D74 — Uygulama simgesi, açılış ekranı ve mağaza görselleri

- **Bağlam:** GELISTIRME_PLANI §4.8 (P1, aşama 1 "Mağaza temeli"). Simge ve açılış ekranı
  Flutter'ın varsayılanıydı; Play için 512 simge ve tanıtım görseli yoktu. Ayrıca arka plan
  konum bildirimi varsayılan uygulama simgesini kullanıyordu; durum çubuğunda beyaz bir kare
  olarak görünür.
- **Karar:**
  - **Özgün simge:** pembeden lavantaya geçişli zeminde iki yumuşak "harita yolu", ortada
    beyaz konum iğnesi, içinde koyu pembe kalp; sağ altta nane renkli ikinci bir nokta
    (arkadaş). Renkler uygulamanın paletinden (`AppColors`).
  - **Tek kaynak bir betik:** `scripts/brand/make_icons.py` (Pillow + numpy) her görseli koddan
    çizer ve repoya yazar. Plandaki `flutter_launcher_icons` / `flutter_native_splash`
    eklenmedi: bağımlılık olmadan aynı çıktı, demo şeridi ve bildirim simgesi de aynı
    yerden. Simge değişecekse betik düzenlenip yeniden çalıştırılır.
  - **Android:**
    - Eski simge (48dp) + uyarlanır simge (108dp ön/arka katman) + Android 13 temalı simge
      için tek renk katman. Ön katman güvenli alanın (66dp daire) içinde; daire, yuvarlak
      kare ve kare maskelerle bakıldı.
    - **Demo derlemesi** (`ARKADA_DEMO_APP=true`) iğnenin altında koyu "DEMO" şeritli
      simgeyle gelir: telefonda mağaza sürümüyle karışmasın. Simge `src/demo/res`'te; Gradle
      o klasörü yalnız demo derlemesinde ekliyor, manifest simgeyi yer tutucudan (`appIcon`)
      alıyor. Mağaza paketinde demo simgesi yok (aapt2 ile bakıldı).
    - **Bildirim simgesi:** `ic_stat_arkada`, saydam zeminde beyaz iğne, kalp oyuk; vurgu
      rengi pembe. Dart'tan ada göre istendiği için sürüm derlemesinin kaynak küçültmesi
      silebilirdi; `res/raw/arkada_keep.xml` koruyor (küçültülmüş release APK'da var).
    - **Açılış ekranı:** krem zemin (`#FBF6EF`), ortada yuvarlak köşeli simge (Android 7–11).
      Android 12+ sistem açılışı krem zemin + uyarlanır simge (`values-v31`); demoda DEMO
      şeritli simge kendiliğinden gelir. Flutter ilk kareyi çizene kadar pencere de krem.
  - **Koyu açılış yok:** uygulamanın koyu teması olmadığı için gece modunda da krem açılış
    kullanılıyor (eski `values-night` siyah temaydı: açılışta siyah bir kare, sonra açık
    arayüz). Koyu tema (§4) gelince gece açılışı da eklenmeli.
  - **iOS:** AppIcon'un bütün boyutları saydamlıksız (App Store şartı); açılış ekranı krem
    zemin, ortada 96pt simge. iOS'ta da yalnız açık açılış; storyboard'a adlandırılmış renk
    eklemek Xcode'suz doğrulanamayacağı için yapılmadı.
  - **Play:** `fastlane/metadata/android/<dil>/images/icon.png` (512) ve
    `featureGraphic.png` (1024×500; "Arkada" + "Arkadaşların haritada" / "Your friends on
    the map"). Yazı tipi Flutter SDK'daki Roboto (Apache 2.0).
- **Doğrulama:**
  - Release APK (küçültmeli) ve demo APK derlendi.
  - aapt2'de görülenler:
    - simge uyarlanır XML ve tek renk katmanı içeriyor;
    - demoda `ic_launcher_demo`, mağaza paketinde yok;
    - bildirim simgesi ve açılış kaynakları yerinde;
    - `LaunchTheme`'in v31 sürümü var.
  - **Not:** silinen `drawable-v21` dosyası Gradle'ın artımlı kaynak birleştirmesini bir kez
    bozdu ("launch_background not found"). `build/app/intermediates`'teki release birleştirme
    önbelleği silinince geçti. CI temiz başladığı için orada olmaz.
- **Testler:** `test/store/brand_assets_test.dart` (11).
  - Denetlenenler:
    - her yoğunlukta boyutlar;
    - tek renk katman;
    - demo simgesinin yalnız demo klasöründe olması;
    - bildirim simgesinin saydamlığı ve korunması;
    - açılış renkleri, siyah tema ya da beyaz zemin kalmaması;
    - iOS boyutları ve saydamlıksızlık;
    - Play görsellerinin ölçüleri.
  - Bozma denemeleri yakalandı: saydam 1024 iOS simgesi, tek renk katmanın silinmesi.
- **Doğrulanamayanlar:** gerçek cihazdaki görünüm; temalı simge, açılış animasyonu ve
  bildirim. E2E (13 Aralık) uygulamayı yeni simgeyle kurup açacak. iOS görselleri CI'ın iOS
  işinde derlenecek.

### D75 — Firebase App Check (kod tarafı)

- **Bağlam:** GELISTIRME_PLANI §2.1 (P0). APK'daki Firebase ayarları gizli olamaz. Onlarla
  yazılmış bir istemci kuralları aşamaz ama Spark kotasını tüketebilir, sahte hesap açabilir.
  Hız sınırı (§2.4) da App Check'ten sonra anlamlı.
- **Karar:**
  - `firebase_app_check` eklendi. Yalnız gerçek Firebase'de (`Backend.initFirebase`),
    `Firebase.initializeApp`'ten hemen sonra ve Firestore/Auth ilk isteği atmadan önce
    başlatılıyor. Emulator ve mock modu App Check'e hiç girmiyor; CI'daki E2E etkilenmiyor.
  - **Sağlayıcılar** (`lib/core/backend/app_check_setup.dart`, `APP_CHECK` ayarı):
    - `auto` (varsayılan):
      - mağaza derlemesinde Android'de Play Integrity, iOS'ta DeviceCheck;
      - hata ayıklama derlemesinde debug sağlayıcı (Play'den gelmediği için Play Integrity
        geçemez).
    - `debug`: her derlemede debug sağlayıcı. Play dışından kurulan gerçek Firebase
      derlemeleri için.
    - `off`: başlatılmaz. Acil durum içindir; asıl geri alma konsolda Enforce'u kapatmak.
    - Tanınmayan değer `auto` sayılır: yazım hatası korumasız bırakmaz.
  - **iOS'ta App Attest değil DeviceCheck:** App Attest, Apple geliştirici hesabında bir
    yetki (entitlement) ve Xcode ayarı ister; hesap henüz yok ve iOS derlemesi yerelde
    doğrulanamıyor (Xcode yok). DeviceCheck yetki istemez, konsola bir `.p8` anahtarı yeter. Hesap
    açılınca `AppleAppAttestWithDeviceCheckFallbackProvider`'a geçilir.
  - **Debug jetonu derlemeye gömülmüyor.** Debug sağlayıcı jetonu ilk açılışta günlüğe
    yazar; geliştirici onu konsola elle ekler (README §5 adım 11). Plandaki "CI gizli
    değişkeni" gerekmedi: CI gerçek Firebase'e bağlanmıyor.
  - **Başlatma hatası uygulamayı durdurmuyor:** zorunluluk kapalıyken istekler jetonsuz da
    geçer. Açıkken Firestore "izin yok" der; bu durum App Check ölçümlerinde görünür.
  - **Gizlilik politikası sürüm 4:** hizmet sağlayıcılarda ve Güvenlik bölümünde App Check:
    Play Integrity / DeviceCheck sonucu, kişiyi tanımlamaz, kötüye kullanımı önlemek için.
    Yeni bir kişisel veri türü toplanmadığı için rıza sürümü (4) değişmedi. Hukuki dayanak
    politikadaki "güvenlik ve kötüye kullanımı önleme: meşru menfaat" maddesi.
  - **iOS gizlilik bildirimi değişmedi:** FirebaseAppCheck ve AppCheckCore podspec'leri
    gizlilik bildirimi getirmiyor (GitHub'daki podspec'lerden bakıldı).
  - **Play "Veri güvenliği":** 🧑 Firebase'in beyan sayfasındaki App Check satırıyla
    karşılaştırılacak (docs/play/README.md); henüz kontrol edilmedi.
- **Konsol adımları 🧑** (README §5 adım 11, BLOCKERS §7):
  - uygulamaları kaydet;
  - Play Integrity API'yi bağla;
  - DeviceCheck anahtarını yükle;
  - 1–2 hafta yalnız izle, sonra Firestore ve Authentication için Enforce.
- **Bilinen yan etki:** iOS eklentisi DeviceCheck sağlayıcısını açılışta kendiliğinden kuruyor,
  emulator modunda da. Simülatörde DeviceCheck desteklenmediği için yer tutucu jeton gider;
  emulator App Check'e bakmaz. iOS işi (13 Aralık) doğrulayacak.
- **Testler** (`test/core/app_check_test.dart`, 11):
  - sağlayıcı seçimi (auto/debug/off/tanınmayan, platform, derleme türü);
  - Firebase'e giden sağlayıcı türleri; `off` iken hiç çağrı yok; hata yutulur;
  - ayarın varsayılanı ve arka uç değişince korunması;
  - başlatmanın yalnız `initFirebase`'te ve `initializeApp` ile `return Backend(` arasında
    olduğu; paketin tek dosyada kaldığı.
  - Bozma denemeleri yakalandı: debug derlemede Play Integrity seçilmesi, emulator moduna
    App Check eklenmesi.
- **Doğrulanamayanlar:** gerçek projede jeton alınması ve Enforce sonrası davranış; iOS
  derlemesi (CI iOS işi).

### D76 — Olay müdahale planı ve yönetici silme betiği

- **Bağlam:** GELISTIRME_PLANI §2.12. Bir sızıntıda, kötüye kullanımda ya da hatalı kuralda
  ne yapılacağı yazılı değildi. Kötüye kullanan bir hesabı kapatıp verisini silmenin tek
  yolu da konsolda belge belge uğraşmaktı.
- **Karar:**
  - **`docs/OLAY_MUDAHALE.md`:**
    - ilk 15 dakika ve hızlı frenler: hesap kapatma, `minBuild`, Play yayınını durdurma,
      App Check Enforce, ORS anahtarı, son çare kilit;
    - senaryolar: gizli bilgi sızması (her anahtar için döndürme yolu), kötüye kullanım
      ve resmî talepler, hatalı kural geri alma, kota saldırısı, bozuk sürüm, dış hizmet
      kesintisi, hesap ele geçirilmesi, KVKK başvurusu (30 gün);
    - kullanıcılara ulaşma;
    - olay sonrası değerlendirme;
    - KVKK ihlal bildirimi: md. 12/5, Kurul'un 2019/10 sayılı kararı, en geç 72 saat;
      kişilere bildirim şablonu TR/EN;
    - hazırlık listesi ve olay kaydı şablonu.
    - Hukuki kısımlar taslak, avukata gösterilecek.
  - **Yönetici silme betiği** `firebase/scripts/delete-user.mjs` (çekirdeği
    `scripts/user-data.mjs`):
    - Uygulamadaki "Hesabımı sil"in (D38) yönetici karşılığı.
    - Kişi `--uid`, `--email` ya da `--phone` ile bulunur.
    - **Varsayılan yalnız plan:** ne silineceğini sayar, hiçbir şeyi değiştirmez. Uygulamak
      için `--yes`.
    - `--disable-only`: hesabı kapatır, oturumları iptal eder; veri kalır.
    - Silmede önce hesap kapatılır (kişi arada yazamasın), sonra veri silinir, sonra Auth
      hesabı.
    - `--keep-auth`: hesap kapalı kalır; Firebase'de yasak listesi olmadığı için aynı
      e-posta/telefonla yeniden kayıt engellenir. Kötüye kullananlar için önerilen yol.
    - Silme sonrası yeniden plan çıkarıp hiçbir şey kalmadığını doğrular.
    - Varsayılan hedef emulator. Gerçek proje yalnız `--project <id>` ile ve emulator
      değişkenleri ayarlıyken reddedilir: yanlış yere silme olmasın.
    - Yönetici SDK'sı kuralları aştığı için uygulamanın silemediği tek yönlü arkadaşlık
      kalıntılarını da temizler (BLOCKERS §7, D38). Bunun için bütün profilleri gezer;
      Spark ölçeğinde (≈30 etkin kullanıcı) sorun değil.
    - **Bilerek saklananlar:** başkalarının bu kişi hakkındaki şikâyetleri ve engel kayıtları
      (kötüye kullanım kaydı, olası hukuki talepler; politikadaki meşru menfaat maddesi).
    - uid yalnız harf, rakam, `_` ve `-` içerebilir: belge yolu enjeksiyonu yok.
  - **Gizli dosya koruması:** `.gitignore`'a imza ve Apple anahtarları (`*.jks`,
    `*.keystore`, `*.p12`, `*.p8`, `*.pem`, `key.properties`), yönetici hesabı JSON'ları
    (`service-account*.json`, `*adminsdk*.json`) ve Auth dışa aktarımı
    (`firebase/kullanicilar*.json`) eklendi. Gizli bilgi taraması `*adminsdk*.json`'u da
    yakalıyor. Yöntem olarak JSON anahtarı yerine `gcloud auth application-default login`
    öneriliyor.
- **Testler** (`firebase/test/user-data.test.mjs`, 4; Firestore emulator, ayrı projede ki
  kural testleriyle paralel koşarken çakışmasın):
  - Plan her şeyi buluyor ve hiçbir şeyi değiştirmiyor. Bulunanlar: arkadaşlık, tek yönlü
    kalıntı, istekler, sahip olunan ve ayrılınacak buluşmalar, davet, arama kaydı, iki
    yönde yanıtlar, rıza, engel, gönderilen şikâyet.
  - Silmeden sonra kişinin izi kalmıyor, başkalarının verisi yerinde. Ayrılınan buluşmada
    davetli, katılımcı, ilerleme ve varış kayıtları temizleniyor.
  - Profili silinmiş kişinin kalıntıları da temizleniyor.
  - Geçersiz uid reddediliyor.
  - Bozma denemesi yakalandı: tek yönlü kalıntıların silinmemesi.
  - Komut satırı emulator'de seed verisiyle denendi: plan, `--disable-only`, `--yes` ve
    "kişiye ait belge kalmadı" doğrulaması.
- **Doğrulanamayanlar:** gerçek projede yetkilendirme (ADC). 🧑 Hazırlık listesinde kuru
  çalıştırma var.

### D77 — Koyu tema: Sistem / Açık / Koyu

- **Bağlam:** GELISTIRME_PLANI §4.2–4.3 (aşama 2 "Görünüm"). Uygulama yalnız açık temalıydı.
  Gece modundaki telefonlarda parlak krem ekranlar göz alıyordu. Kodda 69 yerde sabit renk
  vardı.
- **Karar:**
  - **Ayarlar → Görünüm:** Sistem (varsayılan) / Açık / Koyu (`themeMode` tercihi).
    `MaterialApp` iki temayı da alır; "Sistem" telefonun gece modunu izler.
  - **Koyu palet** plandaki tablodan:
    - zemin `#17141F`, kart ve alt pencere `#221D2E`, girdi `#2A2438`;
    - yazı `#EDE7F6`, ikincil yazı `#B9AFC8`;
    - birincil pembe `#FF8FAB` (üstünde koyu mürdüm yazı), ikincil `#B79CED`, başarı
      `#7EDC9B`, hata `#FF6B81`.
  - **Tema kodu** `lib/theme/arkada_theme.dart`'ta (`app.dart` onu dışa aktarıyor; eski
    `AppColors` içe aktarmaları çalışmaya devam ediyor).
    - `ArkadaColors` tema uzantısı: Material şemasında karşılığı olmayan iki vurgu zemini.
      `roseTint` gelen istek ve arkadaş kartındaki durum için, `lavenderTint` hayalet mod
      kartı için.
    - Plandaki diğer belirteçler (iğne, avatar halkası, harita perdesi) harita temalarıyla
      (§4.5) eklenecek; şimdilik onları kullanan bir koyu yüzey yok.
  - **Harita şimdilik hep açık renkli; üstündeki denetimler de** (`MapChromeTheme`).
    - Arama çubuğu, mod seçici, alt düğmeler, şeritler ve yol tarifi panelleri koyu temada
      da açık kalır.
    - Koyu kartların açık harita üstünde durması hem okunurluğu hem harita ile bağı
      bozardı. Koyu harita teması (§4.5) gelince sarmalayıcı haritanın koyuluğunu izleyecek.
    - Haritadan açılan alt pencereler ve sayfalar uygulamanın temasındadır: çağıranın
      bağlamı sarmalayıcının dışında. Test bunu denetliyor.
  - **Sabit renkler:**
    - Ekranlardaki vurgu zeminleri belirteçlere taşındı.
    - Küçük pastel etiketler (buluşma "Katılıyor / Gelmiyor / Davetli", izleyici "Yeni")
      iki temada da pastel kalır ve yazıları sabit koyu mürekkep olur: etiket gibi görünür,
      kontrastı 4,5:1'in üstünde.
    - QR kodu bilerek beyaz zeminde kalır, taranabilsin diye.
    - Harita işaretleri (avatar resimleri) değişmedi.
  - **Açılış ekranı gece moduna uyar.** Bu, D74'teki "koyu açılış yok" kararını değiştirir:
    - **Android:** `values-night` ve `values-night-v31` koyu zemin; `drawable-night`
      koyu zeminde simge.
    - **iOS:** storyboard adlandırılmış renk kullanıyor (`LaunchBackground.colorset`,
      açık krem / koyu `#17141F`).
    - Görünüm "Açık" seçilmiş ama telefon gece modundaysa açılış yine koyu olur: sistem
      ayarı uygulama başlamadan okunamaz. Kabul edildi.
- **Testler:**
  - Erişilebilirlik taraması her ekranı (28) koyu temada da açar: taşma ve metin kontrastı
    (WCAG AA). Bozma denemeleri:
    - koyu temada açık pembe vurgu → 4 ekranda yakalandı;
    - harita sarmalayıcısı kaldırılınca → 5 harita ekranında yakalandı.
  - `test/widgets/dark_mode_test.dart` (7):
    - palet plandaki tabloyla aynı;
    - kontrast oranları (yazı ve ikincil yazı her zeminde, dolu düğme, pastel etiketler);
    - uygulama kabuğunda seçim → tema değişir ve kalıcı; "Sistem" telefonu izler;
    - Ayarlar düğmesi;
    - harita üstü açık, haritadan açılan sayfa koyu.
  - Gerçek yazı tipiyle 18 koyu tema ekran görüntüsü (`build/screenshots/tr/koyu/`); gözle
    bakıldı.
  - Simge testi gece açılışını da denetliyor.
  - "Hesabımı sil" testi, Ayarlar uzayınca ekran dışındaki satıra dokunuyordu: önce ekrana
    getiriyor.
- **Doğrulanamayanlar:** iOS storyboard'daki adlandırılmış renk (Xcode yok; CI iOS işi).
  Android gece açılışının cihazdaki görünümü: debug APK derlendi, CI emülatörü açık modda.

### D78 — Repo herkese açık: hazırlık, CI sertleştirme, kabul edilen riskler
- **Karar (11.12.2026):** repo herkese açılıyor (aynı gün açıldı).
  - Sebep: açık repolarda standart Actions dakikası ücretsiz (D55, BLOCKERS §9).
  - Repoda gizli bilgi yok; bu her push'ta denetleniyor.
- **Açmadan önce denetim:**
  - Tüm geçmiş iki araçla tarandı; ikisinde de bulgu yok:
    - `scripts/ci/secret_scan.sh --history` (94 commit);
    - gitleaks 8.28.0 (`git --log-opts=--all` ve çalışma klasörü).
  - Commit kimliklerinin hepsi noreply adresi; kişisel e-posta yok.
  - Kişisel bilgi taraması: ad, e-posta ya da gerçek telefon numarası yok.
    - Örnek numaralar sahte.
    - Belgelerde ve User-Agent'ta geçen GitHub kullanıcı adı zaten herkese açık.
  - Faturalamayla ilgili GitHub mesajının belgelerdeki aynen alıntısı nötr bir cümleye çevrildi
    (BLOCKERS §9, D55). Eski commit'lerde duruyor; hassas değil.
  - Dal ve etiketler: tek dal (`ccr-08a1e7d4-np27ef`) ve `demo` etiketi.
- **CI sertleştirmesi (açık repo tehdidi: dışarıdan gelen PR):**
  - **Yedek imza anahtarı Actions önbelleğinden kaldırıldı.**
    - PR iş akışları hedef dalın önbelleğini okuyabilir.
    - Dışarıdan gelen bir PR, `ci.yml`'yi değiştirip `arkada-ci-keystore-v2` kaydını okuyabilirdi.
      PR kendi iş akışı dosyasını çalıştırdığı için `ci.yml`'deki koşullar bunu engellemez.
    - Yerine her çalıştırmada üretilip atılan geçici bir anahtar geldi (`$RUNNER_TEMP`, önbelleğe
      girmez).
  - **Yayın yalnız kalıcı anahtarla.** Kalıcı anahtar okunamazsa yayın işi hata verip durur;
    indirme bağlantısındaki önceki APK yerinde kalır.
    - Önceden (D48) CI anahtarına düşüp yayımlıyordu.
    - Geçici anahtarlı bir APK telefondakinin üstüne kurulamazdı.
    - Kalıcı anahtar 10 Aralık'tan beri tanımlı; son sürüm notunda "İmza: kalıcı anahtar" yazıyor.
  - **`keystore-keepalive.yml` kaldırıldı.** Yerine `old-key-cache-cleanup.yml` geldi:
    - her gün çalışır, elle de başlatılabilir;
    - eski `arkada-ci-keystore-v2` ve `arkada-debug-keystore-v1` kayıtlarını siler;
    - kayıt kalırsa hata verir;
    - işini bitirince dosya silinebilir.
    - Geliştirme ortamından Actions API'sine erişilemediği için silme bu iş akışıyla yapılıyor.
  - **`signing-key.yml` açık repoda çalışmaz.**
    - Açık repoda Artifacts herkes tarafından indirilebilir; anahtar dosyası herkese açık olurdu.
    - İlk adım `github.event.repository.private` değilse hata verip durur.
    - Anahtar gerekirse yerelde `keytool` ile üretilir (README → Kalıcı imza anahtarı).
  - **Zaten doğru olanlar (değişmedi):**
    - `pull_request_target` yok.
    - Varsayılan izin `contents: read`.
    - Yalnız yayın işi `contents: write` alır; o da yalnız push ya da elle başlatmada çalışır.
    - Dışarıdan gelen PR'lar gizli değişken almaz.
    - PR'ın kaydettiği önbellek o PR'a özeldir, ana dalın önbelleğini bozamaz.
  - `choose_signing_key.sh` mesajları güncellendi: "CI önbelleği" yerine "geçici anahtar,
    yayınlanmaz". İpuçlarında artık açık repoda çalışmayan iş akışı yerine README'deki `keytool`
    adımları gösteriliyor. Senaryo testleri geçiyor.
  - actionlint 1.7.7 dört iş akışında da temiz.
- **Lisans: yok, tüm hakları saklıdır.** (Yerine geçti: D157, MIT.)
  - Geri alınabilir tercih: lisans sonradan eklenebilir. Bir kez açık kaynak lisansıyla
    dağıtılan kodun o sürümü ise geri alınamaz.
  - GitHub koşulları gereği herkes görüntüleyebilir ve GitHub içinde fork'layabilir.
  - Açık kaynak programları (ör. ücretsiz araç ya da kredi veren OSS programları) genelde OSI
    onaylı bir lisans ister. İstenirse Apache-2.0 (patent hakkı da verir) ya da MIT eklenir;
    bu bir ürün kararı.
- **`SECURITY.md` (TR/EN) eklendi.**
  - Bildirim yolu: GitHub özel güvenlik bildirimi (Security → Report a vulnerability).
  - Kişisel e-posta yazılmadı.
  - Kapsam: kurallar, uygulama, yönetici betikleri, CI.
  - Kapsam dışı: üçüncü taraf hizmetler ve demo ORS anahtarı.
  - Gerçek kullanıcı verisine dokunmama ve hizmeti aksatmama kuralları yazılı.
  - Kişisel veri sızıntısı şüphesinde süreç `docs/OLAY_MUDAHALE.md`.
- **Kabul edilen riskler:**
  - **Demo APK'daki ORS anahtarı:** APK herkese açık, anahtar çıkarılabilir.
    - Ücretsiz anahtar; en kötü durumda günlük kota dolar, demo düz çizgiye düşer.
    - 🧑 Demo için ayrı anahtar kullan; kötüye kullanılırsa yenile.
  - **Eski CI günlükleri ve Artifacts herkese açılır:** APK'lar, ekran görüntüleri ve E2E
    sonuçları.
    - Gizli değerler günlüklerde maskeli.
    - Görüntülerdeki veriler sahte demo verisi.
  - **Eski yedek imza anahtarı önbellekte birkaç gün kalabilir,** temizlik işi silene kadar
    (en geç 7 gün okunmazsa GitHub da siler).
    - Artık yayında kullanılmıyor.
    - Yalnız kalıcı anahtardan önce kurulmuş eski demo APK'lara güncelleme imzalayabilir.
    - Dışarıdan ilk kez katkı yapanların iş akışları zaten onay bekler.
  - **Firestore kuralları, mimari ve güvenlik notları herkese açık** (BLOCKERS,
    OLAY_MUDAHALE).
    - Güvenlik gizliliğe değil kurallara dayanıyor; kurallar 59 testle doğrulanıyor.
    - Firebase proje kimliği repoda yok (derlemede dart-define ile veriliyor).
  - **Commit sonlarındaki oturum bağlantıları** yalnız hesap sahibine açılır.
- **GitHub ayarları:**
  - Geliştirme ortamı GitHub ayarlarını API ile değiştiremiyor; görünürlük ve güvenlik
    ayarları elle yapılıyor (adımlar BLOCKERS §9, 🧑).
  - Okuma çalışıyor: hesap repoda admin.
  - Dal koruması GitHub Free'de yalnız açık repoda var: zorla push ve dal silme kapalı, PR
    zorunluluğu yok. Geliştirme ortamı bunu da API ile yazamıyor (HTTP 403); elle açıldı
    (11.12.2026, "Ana dal" kural kümesi: Restrict deletions + Block force pushes). Geçmiş
    bundan sonra yeniden yazılamaz (D80 gibi bir işlem için önce kural kapatılır).
- **Açıldı (11.12.2026):** görünürlük ve Actions/güvenlik ayarları elle yapıldı. İlk ücretsiz
  CI çalıştırması (#38) aynı gün başlatıldı.

### D79 — İsim Arkada kalıyor; kimliklerden "takip" çıktı: `app.arkada`
- **Karar (11.12.2026):** uygulamanın adı **Arkada** kalıyor; "Arcada" düşünüldü,
  vazgeçildi.
  - Türkçede "Arcada" "Ar-ca-da" diye okunur.
  - Duyan kişi "k" ile arar, bulamaz.
  - "Arkadaş" çağrışımı kaybolur.
  - İngilizcede "arcade" (oyun salonu) çağrışımı var.
- **"takip" kimliklerden çıkarıldı.** "Arkadaş takip" bir konum uygulaması için gözetleme
  (stalkerware) çağrışımı yapıyor; Play bu konuda sıkı (D71). Arayüzde "takip" kelimesi zaten
  geçmiyordu. Yalnız kullanım koşullarındaki "ısrarlı takip" (yasak davranış) kaldı.
- **Neden şimdi:** paket kimliği Play'e ilk yüklemeden sonra değiştirilemez. Uygulama henüz
  mağazada değil, gerçek Firebase projesi de kurulmadı. Değiştirmenin bedelsiz olduğu tek zaman
  bu.
- **Değişenler:**

  | | Eski | Yeni |
  |---|---|---|
  | Android `applicationId` / `namespace` | `com.arkadatakip.app` | `app.arkada` |
  | Demo APK | `com.arkadatakip.app.demo` | `app.arkada.demo` |
  | iOS bundle id | `com.arkadatakip.app` | `app.arkada` |
  | iOS testleri | `com.arkadatakip.app.RunnerTests` | `app.arkada.RunnerTests` |
  | Davet URL türü | `com.arkadatakip.app.invite` | `app.arkada.invite` |
  | Kotlin paketi | `com.arkadatakip.app` | `app.arkada` |
  | Dart paketi | `arkada_takip` | `arkada` |

  - Ayrıca `CFBundleName`, `.env.example`, `app_config` varsayılanı, Firebase giriş
    bağlantısındaki Android paket adı ve iOS bundle id değişti.
  - Güncelleme ekranındaki Play adresi, `build-site.mjs` (mağaza bağlantısı, assetlinks) ve
    `e2e.sh` (paket ve etkinlik adları) da yeni kimliğe geçti.
  - Belgeler güncellendi. D1, D26 gibi eski kararlar tarih olarak olduğu gibi kaldı.
- **`app.arkada` seçimi:**
  - Kısa ve "arkada.app" alan adının tersi.
  - Paket kimliği için alan adına sahip olmak gerekmez; Play yalnız benzersizlik ister.
  - Play Console ilk yüklemede kimliği "kullanımda" derse yükleme öncesi yine bedelsiz
    değiştirilir. Örneğin `io.github.parziimal.arkada` gibi kesin benzersiz bir kimlik seçilir.
- **Demo APK'ya etkisi:**
  - Yeni kimlik telefonda yeni bir uygulama demek. İlk yeni sürüm eski Arkada Demo'nun üstüne
    değil, yanına kurulur; eskisi silinebilir.
  - İmza anahtarı aynı.
  - Yayın işi önceki APK'yla paket adını karşılaştırıyor (`aapt2 dump packagename`).
    Değişmişse sürüm notuna bir kerelik "Uygulama kimliği değişti" uyarısı yazıyor; imza notu
    yerine bu çıkıyor.
- **Repo adı:**
  - `Parziimal/arkada-takip` → `Parziimal/arkada`; yeniden adlandırma GitHub ayarlarından elle
    yapıldı.
  - Yeniden adlandırma 11.12.2026'da yapıldı. README'deki indirme adresi ve klonlama komutu
    güncellendi; eski adresler GitHub'da yeni ada yönleniyor.
  - `old-key-cache-cleanup.yml` artık repo adına değil sahibine bakıyor; fork'larda çalışmıyor.
- **Doğrulama:**
  - `flutter analyze` temiz; 452 test geçiyor.
  - Debug APK `app.arkada`, demo debug APK `app.arkada.demo` (etkinlik
    `app.arkada.MainActivity`); `aapt2` ile denetlendi.
  - Web sitesi üretiliyor.
  - actionlint temiz.
  - iOS derlemesi CI'daki iOS işinde (Xcode yok).

### D80 — Commit geçmişinde yazar: Parziimal
- **Karar (11.12.2026, repo açılmadan önce):**
  - Geçmişteki 97 commit'in yazarı ve commit edeni artık
    `Parziimal <102554785+Parziimal@users.noreply.github.com>`. Bu, GitHub'ın gizli adresi; gerçek
    ad ya da e-posta yok.
  - `Co-Authored-By: Claude` satırları kaldı: proje birlikte yazıldı.
  - Oturum bağlantısı satırları silindi.
  - Bina verisini yükleyen bot commit'i olduğu gibi.
- **Yöntem ve doğrulama:**
  - `git filter-repo` kullanıldı; öncesinde tüm geçmişin yedeği (bundle) alındı.
  - 98 commit'in hepsinde dosya ağacı (tree) eskisiyle birebir aynı, yani içerik değişmedi.
  - Commit mesajlarındaki kısa kimlikleri filter-repo kendisi güncelledi. Belgelerdeki iki eski
    kimlik (BLOCKERS) elle düzeltildi.
- **`demo` etiketi geliştirme ortamından taşınamadı** (etiket yazma izni yok, HTTP 403).
  - Yayın işi artık her yayında etiketi test edilen commit'e taşıyor (`git/refs/tags/demo`).
    Taşınamazsa yalnız uyarı verir.
  - İlk açık CI yayınına kadar etiket eski geçmişi gösteriyor; eski commit'ler etiket üzerinden
    görülebilir. Uygulamaya ve indirme bağlantısına etkisi yok.
- **Kalanlar:**
  - Eski CI çalıştırmalarının sayfaları eski commit kimliklerini ve mesajlarını göstermeye devam
    eder; istenirse Actions'tan elle silinebilir.
  - Eski bir klon `git fetch && git reset --hard origin/ccr-08a1e7d4-np27ef` ile güncellenir ya
    da yeniden klonlanır.
- **Bundan sonra:** commit'ler aynı yazarla; sonda yalnız `Co-Authored-By` satırı; mesajlar kısa.
- **Belgeler gözden geçirildi (aynı gün):**
  - README, PLAN, BLOCKERS, GELISTIRME_PLANI, `docs/` ve CI yorumları güncel duruma çekildi:
    test sayıları, proje yapısı, veri modeli, CI durumu.
  - Eski kararlara (D18, D24, D26, D27, D30, D33, D48) yerlerine geçen kararı gösteren kısa
    notlar eklendi.
  - Dil nötr proje diline çevrildi. Elle yapılacak adımlar 🧑 işaretiyle duruyor.
- **`.claude/` repodan çıkarıldı (aynı gün):**
  - Claude Code'un yerel izin ayarı (`.claude/settings.json`) proje dosyası değil.
  - Geçmişten de silindi (`git filter-repo --invert-paths`). Yalnız onu ekleyen commit boşaldığı
    için düştü.
  - Kalan 99 commit'in dosya ağacı, `.claude/` dışında eskisiyle birebir aynı (karşılaştırıldı).
  - Yerelde gerekirse `.git/info/exclude` ile repoya girmeden tutulur.

### D81 — Araçlar ve bağımlılıklar güncellendi (11.12.2026)
- **Neden:** Repo açılmadan önce "kullanılan her şey güncel mi" denetimi. Aşama aşama gidildi;
  her aşamadan sonra analiz, testler ve derleme.
- **Flutter 3.41.6 → 3.50.3 (Dart 3.14):**
  - Flutter 3.47'den beri `package:flutter/material.dart` kullanımdan kalkıyor; Material
    bileşenleri ayrı `material_ui` paketinde. `material_ui: ^1.13.0` eklendi, 52 dosyada içe
    aktarma `package:material_ui/material_ui.dart` oldu.
  - Yerelleştirme temsilcileri elle listelenmiyor: `AppLocalizations.localizationsDelegates`
    (gen-l10n bunu `GlobalMaterialLocalizations.delegates` ile üretiyor).
  - `cupertino_icons` kullanılmadığı için çıkarıldı. `analysis_options.yaml`'a Flutter'ın
    önerdiği `build/`, `android/`, `ios/` hariç tutmaları eklendi.
- **Pub paketleri** (`flutter pub upgrade --tighten`, hepsi aynı büyük sürümde): firebase_core
  5.2, firebase_auth 7.1, cloud_firestore 7.2, firebase_crashlytics 6.1, firebase_app_check
  0.5.2, geolocator 14.2, flutter_riverpod 3.5, http 1.7, app_links 7.2, intl 0.20.3, crypto
  3.0.8.
- **maplibre_gl 0.27.1'de kaldı (bilerek):**
  - 0.28 bozucu değişiklikler getiriyor: Android'de ekran noktaları mantıksal piksel,
    `useHybridComposition` yerine `androidView`, yeni hata kodları, `setLayerFilter` hata
    fırlatıyor, method-channel sahteleri araya girmiyor, iOS'ta Swift Package Manager.
  - Harita davranışı (piksel pin kontrolü, gömme modu D36) yalnız CI emülatöründe
    doğrulanabiliyor. Geçiş, ilk yeşil CI'dan sonra ayrı bir adım (GELISTIRME_PLANI §7.2).
- **Android derleme** (Flutter 3.50 şablonunun sürümleri): Gradle 8.14 → 9.5.0, Android Gradle
  Plugin 8.13 → 9.3.1, Kotlin 2.4.10 → 2.4.20.
  - AGP 9 için şablondaki gibi `android.newDsl=false` ve `android.builtInKotlin=false`.
  - compileSdk/targetSdk 36, minSdk 24 (Android 7.0), NDK 28.2: Flutter'ın varsayılanları.
- **Firebase araçları (`firebase/`):** firebase-tools 14 → 15.39, firebase-admin 13 → 14.6,
  @firebase/rules-unit-testing 4 → 5.0.2, firebase (istemci) 11 → 12.19.
  - İstemci 13 değil 12: rules-unit-testing 5 yalnız `firebase@^12` ile çalışıyor.
  - `npm audit` uyarıları Firebase araçlarının alt bağımlılıklarında (grpc-js, glob, tar…).
    Bunlar yalnız yerel emülatör ve test araçları, uygulamaya girmez. Önerilen "düzeltmeler"
    sürüm düşürme ya da bağımlılık çakışması olduğu için yapılmadı.
  - npm 11 (Node 26) onaylanmamış kurulum betiklerini çalıştırmıyor (`@firebase/util`,
    `protobufjs`, `re2`); testler bunlarsız da geçiyor.
- **CI:**
  - Flutter 3.50.3; JDK 21 → 25 (firebase-tools 16 Java 25 isteyecek); Node 22 → 26 LTS;
    Python 3.12 → 3.14 (bina yüksekliği aracı).
  - Actions: checkout v7, setup-java v6, cache v6, upload-artifact v7, download-artifact v8,
    setup-node v7, setup-python v7. flutter-action ve android-emulator-runner zaten v2'nin
    son sürümünde.
  - Sürüm notları okundu. Bozucu değişiklikler (fork PR checkout kısıtı, `adopt` dağıtımının
    kalkması, `pip-install` girdisinin kalkması, hash uyuşmazlığında hata) bu iş akışlarını
    etkilemiyor.
  - Emülatör API 34 ve `macos-15` (Xcode 16) şimdilik aynı; Flutter 3.50 Xcode 15+ istiyor.
    (D82: Firebase iOS SDK 13 Xcode 26.2+ istediği için iOS işi `macos-26`'ya geçti.)
    API 36 emülatörü maplibre adımıyla birlikte denenecek.
  - E2E: önceki CI'ın demo APK'sı başka uygulama kimliğindeyse (D79 öncesi) güncelleme testi
    atlanıyor. Eski kimlikli APK'lar da emülatörden kaldırılıyor.
- **Yerelde doğrulandı:**
  - `flutter analyze` temiz; 452 test geçti.
  - Hata ayıklama APK'sı; demo APK (`app.arkada.demo`, imza doğrulandı); Play AAB
    (`build_store.sh`: karıştırma ve semboller; `libapp.so`'da hata ayıklama bölümü yok).
  - JDK 25 ile release APK; sdkmanager, avdmanager, apksigner JDK 25'te çalışıyor.
  - Kural testleri 63/63: Node 22 + JDK 21 ve Node 26 + JDK 25. Site üretimi Node 26'da.
  - İmza anahtarı seçimi senaryoları JDK 25 ile; yükseklik betiği Python 3.14 ile; actionlint.
- **Yerelde doğrulanamayan:** iOS derlemesi (macOS yok) ve emülatör E2E'si; ikisi de ilk açık
  CI çalıştırmasında.

### D82 — CI #38–#40 bulguları: emülatör GPU modu, adb süre sınırı, emülatörü yeniden başlatma, iOS
- **Ne oldu (11.12.2026, CI #38, repo açıldıktan sonraki ilk tam çalıştırma):**
  - Kural testleri, analiz, birim testleri ve demo APK derlemesi geçti.
  - Firebase emülatör işi 72 denetimin 70'ini geçti. Kalan ikisi test akışı hatası, uygulama
    hatası değil:
    - McDonald's araması: sonuçlar ekranda vardı, ama test kafe listesindeki ilk satırı görüp
      erken saydı. Artık en az 3 "McDonald's" satırı gelene kadar bekliyor (en çok 15 sn).
    - Arka plandan dönüş: kamera yer aramasının bölgesinde kaldığı için avatar sayısı 0'dı.
      Test artık denetimden önce arkadaşların göründüğü kameraya dönüyor.
  - Ana iş (mock): emülatör izin testinin 38. saniyesinde sessizce kapandı (adb'de cihaz
    kalmadı). Betik `adb logcat -d` ile cihaz beklerken takıldı ve iş 80 dk sınırında kesildi.
- **İlk tahmin yanlış çıktı (CI #39–#40):** Flutter 3.50'nin `swangle` modunda Vulkan'a
  geçtiği düşünüldü ve ana emülatörde Vulkan kapatıldı (`-feature -Vulkan`). Emülatör yine
  kapandı. Bu sefer yeniden başlatılan emülatörün çıktısı yakalandı: süreç **"Illegal
  instruction (core dumped)"** ile bitiyor.
  - Bu, emülatörün grafik katmanındaki (ANGLE + SwiftShader) bir iç denetimin süreci kasıtlı
    durdurması (x86'da `ud2`). Bellek sorunu değil: 14 GB boştu, çekirdek kaydında bellek
    yetersizliği yüzünden sonlandırılan süreç yok.
  - Uygulama her açıldığında (hata ayıklama ve release derlemesi) yaklaşık 36 sn içinde
    oluyor. Yeniden başlatılan emülatör de aynı yerde çöktü.
  - CI #35'te (Flutter 3.41) aynı emülatör sürümü (37.3.10) ve aynı mod sorunsuzdu. Yani
    tetikleyen, Flutter 3.50'nin çizimi. Aynı uygulama `swiftshader_indirect` modunda
    (firebase işi) baştan sona çalışıyor.
- **Karar:**
  - İki iş de `swiftshader_indirect` modunda; Vulkan ayarı geri alındı. Uygulama ve gerçek
    telefonlar değişmez.
  - Bu modda MapLibre'nin simge katmanları ekrana çizilmiyor (harita sorguları doğru). Bu
    yüzden buluşma iğnesinin ekranda piksel olarak çizildiği denetimi (`check_pins`, D36)
    ana işte atlanıyor ve raporda ⚠️ olarak yazılıyor.
  - İğnenin haritada olduğu, akış testinde harita sorgusuyla hâlâ denetleniyor. Ekrandaki
    haritanın çizildiği de piksel analiziyle denetleniyor (`map_check`: yol, bina, su, park
    renkleri).
  - `swangle` yeniden denenecek: yeni emülatör sürümünde ya da maplibre_gl 0.28 / API 36
    adımında (GELISTIRME_PLANI §7.2).
  - Raporda Flutter'ın kullandığı çizim altyapısı yazılıyor ("Flutter çizimi: …").
  - **Sonuç (CI #41, 12.12.2026):** ana emülatör işinde 110 denetimin hepsi geçti; tek uyarı
    atlanan iğne pikseli denetimi. Firebase emülatör işi de tamamen geçti. Demo 0.1.41 kalıcı
    anahtarla yayınlandı; `demo` etiketi test edilen commit'te (`25fbc18`).
  - `e2e.sh`: her adb çağrısı en çok 180 sn (`ADB_TIMEOUT`). Cihaz yokken iş bir daha
    takılmaz.
  - `e2e.sh`: emülatör tamamen kaybolursa önce 30 sn bekleniyor, sonra aynı ayarlarla yeniden
    başlatılıyor ve testler sürüyor. Neden araştırılsın diye bellek durumu ve çekirdek kaydı
    (`emulator_lost.txt`) rapora ekleniyor.
- **iOS (CI #39):** derleme, Swift paketleri çözülürken düştü. `firebase_crashlytics` 6.1,
  Firebase iOS SDK 13.2'yi istiyor; bu sürüm Swift 6.2 araçlarıyla, yani Xcode 26.2+ ile
  derleniyor. `macos-15` makinesinde Xcode 16 vardı.
  - Karar: iOS işi `macos-26` makinesinde (Xcode 26; GitHub'da Şubat 2026'dan beri genel
    kullanımda). Apple da 2026'dan beri App Store'a gönderilen uygulamalar için iOS 26 SDK'sını
    istiyor; yani yayın için de zaten gerekiyor.
  - Firebase'i eski sürüme düşürmek yerine bu seçildi. En düşük iOS sürümü değişmedi: iOS 15.
  - Flutter 3.50 iOS'ta Swift Package Manager'ı kendiliğinden açıyor; CocoaPods yerine o
    kullanılıyor.
  - CI #40'ta Xcode 26.6 paketleri çözdü, ama derleme "The sandbox is not in sync with the
    Podfile.lock" hatasıyla düştü. Bütün eklentiler Swift paketi olduğu halde `ios/Podfile`
    durduğu için Flutter yine `pod install` çalıştırıyordu. Podfile ilk şablondan farklı
    olduğu için (`platform :ios, '15.0'` satırı açık) Flutter onu kendisi kaldırmadı.
  - Karar: `ios/Podfile` silindi. Projede başka CocoaPods izi yok (xcconfig'lerde Pods
    satırı ve [CP] derleme adımları yok). En düşük iOS 15 Xcode projesinde
    (`IPHONEOS_DEPLOYMENT_TARGET`) zaten tanımlı. Mac'te kurulum artık `pod install`
    gerektirmiyor.
- **iOS E2E (CI #41):** derleme geçti (Xcode 26.6, Swift paketleri, Podfile'sız). Uçtan uca
  test ise "Xcode build done" satırından sonra hiç çıktı vermeden 64 dk bekledi ve iş 90 dk
  sınırında kesildi.
  - Bu, Flutter'da açık ve aralıklı görülen bir sorunla aynı belirti
    (flutter/flutter#181771). Uygulamanın açılışta çökmüş olması da dışlanamadı; logda
    ikisini ayıracak bilgi yoktu.
  - Karar (`ios_e2e.sh`): derleme bittikten sonra 8 dk çıktı gelmezse test durduruluyor ve
    ayrıntılı kayıtla (`-v`) bir kez daha deneniyor. Takılınca simülatör ekranı, uygulamanın
    sistem kaydı ve çökme raporları rapora ekleniyor.
  - Simülatörün ilk açılışı ~5,5 dk sürdü; artık derlemeyle aynı anda açılıyor.
  - `xcodebuild -version | head -1` xcodebuild'i "Broken pipe" ile çökertiyordu (zararsız ama
    gürültü); `sed -n 1p` ile okunuyor.
  - **Sonuç (CI #42, 12.12.2026):** iOS uçtan uca testi iPhone 17 simülatöründe (Xcode 26.6)
    68 denetimin hepsini geçti; bekçi devreye girmedi. CI'ın bütün işleri ilk kez birlikte
    yeşil.

### D83 — iOS işi her push'ta çalışıyor
- **Önce:** iOS işi yalnız commit mesajında `[ios]` varsa ya da elle başlatılınca çalışıyordu.
  Sebep, özel repoda macOS dakikalarının 10 kat sayılmasıydı (D55).
- **Şimdi:** repo açık (D78); standart macOS makineleri ücretsiz. iOS işi her push'ta çalışıyor.
  Elle başlatmada "ios" kutusu varsayılan olarak işaretli.
- **Neden zararsız:** yayın işi yalnız Android işlerine bağlı (`needs: [flutter, e2e]`); iOS
  yayını bekletmez. İş Android'le paralel koşuyor (~35 dk); toplam CI süresi uzamıyor.
- **Neden faydalı:** Flutter, Firebase ya da Xcode güncellemelerinin iOS'u bozduğu hemen
  görünür. Bu turda iki iOS kırılması (Xcode sürümü, Podfile) ancak `[ios]` ile ortaya çıktı.
- Fork'tan gelen PR'larda çalışmaz (`pull_request` olayı koşulda yok).

### D84 — maplibre_gl 0.28'e geçildi
- **Neden şimdi:** D81'de bilerek ertelenmişti; ilk yeşil CI'dan (D82) sonra ayrı adım olarak
  yapıldı. Sürüm 0.28.1: MapLibre Android 13.7.1 (dispose sırasında daha az çökme), iOS 7.0,
  eklenti yerel tarafla Pigeon iletileriyle konuşuyor.
- **Uygulamadaki değişiklikler:**
  - **Android ekran noktaları mantıksal piksel** (önce fiziksel pikseldi). Bina yüksekliği
    sorgusundaki Android'e özel `devicePixelRatio` çarpanı kalktı. Dokunma noktası sorguya
    olduğu gibi gittiği için orada değişiklik gerekmedi.
  - **Harita gömme modu (D36):** eklenti Hybrid Composition'ı artık `androidView` seçeneğiyle
    kendisi sunuyor (`AndroidMapView(composition: hybridComposition)`, SurfaceView ile).
    Önceden bunu yapan kendi platform sınıfımız (`HybridCompositionMapLibre`) kalktı;
    `MAP_VIEW=texture|virtual` yedekleri aynen duruyor. Eklenti de aynı Flutter çağrısını
    (`initExpensiveAndroidView`) kullanıyor.
  - **En düşük iOS 15.5** (önce 15.0): 0.28'in şartı. Android'de en düşük sürüm zaten 24.
  - Hata yakalama değişmedi: kodlar (`MAP_DISPOSED` vb.) yine `PlatformException` ile geliyor
    ve katman işlemleri, kamera ve sorgular zaten onu yakalıyordu.
  - Uygulama sayısal GeoJSON kimliği, `setLayerFilter`, dolgu ek açıklaması, `#aarrggbb`
    renk ya da Android'e özel `scrollBy` işareti kullanmıyor; o maddeler etkilemedi.
- **Testler:** yöntem kanalı sahteleri artık araya girmiyor ve `MapLibreMethodChannel` kalktı.
  Dokuz test dosyasındaki ayrı sahte sınıfların yerine tek bir `FakeMapPlatform`
  (`test/widgets/fake_map_platform.dart`) geldi. Harita eşitleme testi (D60) kaynak yazımlarını
  bu sahte sınıftan okuyor; stil yüklemesini `onMapStyleLoadedPlatform` ile tetikliyor.
- **Uçtan uca test:** ekran koordinatı yardımcısı (`mapUnitsPerLogicalPixel`) artık her
  platformda 1. adb dokunuşları için fiziksel piksele çevirme aynen sürüyor.
- **Yerelde doğrulandı:** `flutter analyze` temiz; 452 test geçti; hata ayıklama APK'sı ve
  R8'li release demo APK'sı derlendi.
- **CI'da deneme kolları:** ana takım iki ek kolda da koşuyor; ikisi de `continue-on-error`.
  Kırmızıya dönseler bile CI'ı ve yayını durdurmuyorlar.
  - `main-api36`: Android 16 (API 36) emülatörü. Uygulamanın hedef SDK'sı 36; davranışın o
    sürümde de doğru olduğunu görmek için.
  - `main-swangle`: `swangle` GPU modu. maplibre 0.28 ile emülatör çökmezse iğnenin ekranda
    piksel olarak çizildiği denetimi geri gelir (D82).
  - Sonuçlarına göre ya kalıcı kola alınırlar ya da kaldırılırlar.
- **CI #43 sonucu (12.12.2026):** ana kol (243 denetim), Firebase kolu (76 denetim) ve iOS
  yeşil; demo 0.1.43 yayınlandı. Geçiş doğrulandı.
  - `main-swangle`: emülatör üç kez "Illegal instruction" ile çöktü. Sorun maplibre'de değil,
    emülatörün `swangle` modunda. Kol kaldırıldı; ana kol `swiftshader_indirect`'te kalıyor.
  - `main-api36`: Google "Location Accuracy" penceresi yüzünden kaldı; ayrıntı ve düzeltme D89.

### D85 — Karşılama sayfaları girişten önce, bir kez
- **Ne:** temiz kurulumda giriş ekranından önce 4 kaydırmalı sayfa (GELISTIRME_PLANI §4.9):
  1. "Arkadaşların haritada";
  2. "Kontrol sende" (hayalet mod, tek kişiden gizlenme);
  3. "Buluş" (haritaya uzun basma);
  4. "Hazır mısın?" (önce onay, sonra konum izni).

  Her sayfada tek cümle, büyük çizim ve ilerleme noktaları var.
- **Neden girişten önce:** uygulamayı ilk açan kişi giriş istenmeden ne olduğunu görsün.
  Açık rıza (D42) oturum gerektirdiği için girişten sonra kalıyor; 4. sayfa bunu önceden söylüyor.
- **Bir kez:** "Atla" ya da "Başlayalım" `introSeen` ayarını yazar. Oturum açıkken hiç
  gösterilmez. İzin akışını daha önce bitirmiş (`onboardingDone`) kullanıcı güncelleyince de
  görmez. Çıkış yapınca yeniden çıkmaz.
- **Çizimler:** görsel dosyası yok; widget ve `CustomPaint` ile çizildi. Harita kartı
  uygulamadaki harita gibi açık pastel renkte (D77); gerisi temadan geliyor, koyu temada da
  okunuyor. Avatarlar hafifçe süzülüyor, buluşma halkası yayılıyor. "Hareketi azalt" açıksa
  çizimler duruyor. Çizimler ekran okuyucudan gizli; sayfa noktaları "Sayfa 2/4" diye okunuyor.
- **Düzen:** her sayfada dil anahtarı (TR/EN) ve "Atla" düğmesi var. Son sayfada "Atla"
  görünmez ama yerini korur; düğmeler kaymaz. Yatay ekranda çizim solda, yazı sağda (D70).
  %200 yazıda metin kayar.
- **Testler:**
  - `test/widgets/intro_test.dart` (10 test): akış, atlama, kaydırma, Türkçe, güncelleyen
    kullanıcı, oturum açıkken gösterilmeme, hareketi azaltma, küçük/yatay/%200 düzen.
  - Erişilebilirlik testine 4 sayfa eklendi (×1, ×2 ve koyu tema).
  - Gerçek yazı tipiyle ekran görüntülerine `00_karsilama_1..4` eklendi.
  - Diğer widget testleri doğrudan girişten başlıyor (`TestEnv.create(intro: false)`
    varsayılanı).
- **Uçtan uca:**
  - Akış testi (Android, Firebase kolu, iOS) temiz kurulumda 4 sayfayı "İleri" ile geçip
    girişe vardığını denetliyor ve "Atla"nın konumunu yazıyor (`E2E_COORD:intro_skip`).
  - Release duman testi oraya adb ile dokunuyor. Konum yoksa "Atla"/"Skip" yazısını arıyor.
  - İzin testi karşılamayı atlıyor.
- Yerelde `flutter analyze` temiz; 494 test geçti.

### D86 — Uçtan uca teste yeni akışlar: yarış, "Geliyorum", konum şeridi, koyu tema
- **Neden:** D64–D77 arasındaki özellikler yalnız widget testlerindeydi. Akış testi
  (`integration_test/app_test.dart`) Android ana kol, Firebase emülatörü kolu ve iOS'ta koşuyor;
  dördü artık orada da gerçek harita ve (Firebase kolunda) gerçek güvenlik kurallarıyla deneniyor.
- **Eklenen bölümler** (her biri ayrı `section`: biri düşerse diğerleri sürer):
  - **Yarış modu (D67):** uzun basarak oluşturulan "Test buluşması" yarış anahtarı açık
    kuruluyor. Ardından Buluşmalar → ayrıntı ekranında sıralama kartı (`race-card`) aranıyor.
  - **"Geliyorum" (D65):** tohum verisinde "Müsaitim" durumundaki Mehmet'in kartında düğmeye
    dokunuluyor. Yanıt `statuses/u_mehmet/replies/u_demo` belgesinde ve kartta onay olarak
    görünmeli. Sonra geri alınıyor; belge silinmeli.
  - **Konum şeridi (D64):** sahte konum kaynağının izni kapatılıyor. Uygulamanın öne gelince
    yaptığı gibi izin yenileniyor. "Konum kapalı" şeridi çıkmalı. Şeride dokununca açıklama
    diyaloğu → "İzin ver" → şerit kalkmalı. İzin her durumda geri açılıyor.
  - **Koyu tema (D77):** Ayarlar → Görünüm → Koyu. Ayarlar ekranı koyu temada olmalı, haritadaki
    denetimler açık temada kalmalı ve karolar çizili olmalı. Android'de `16b_dark_map` ekran
    görüntüsü `map_check.py` ile denetleniyor: haritanın açık pastel renkleri görünmeli. Sonra
    "Sistem"e dönülüyor.
- **Bilerek eklenmeyenler:**
  - **Çevrimdışı şeridi:** emülatörün ağını kesmek Firebase emülatörüne bağlantıyı ve karoları
    da keser; sonraki bölümleri riske atar. Mock modda çevrimiçi durumu hiç değişmiyor.
  - **"Arkadaşın yok" şeridi:** bütün arkadaşları silmeyi gerektiriyor; sonraki bölümler
    arkadaşlara dayanıyor.
  - İkisi widget testlerinde (`empty_states_test.dart`, erişilebilirlik) duruyor.
- Sahte konum kaynağına değiştirilebilir izin eklendi (`access`); varsayılanı yine "her zaman".

### D87 — Harita temaları: Pastel, Gece, Kâğıt ve otomatik gece
- **Ne:** GELISTIRME_PLANI §4.5'in ilk üç teması.
  - Renkler `lib/core/map_style/map_theme.dart`'ta (`MapPalette`). Tabloda olmayan ara renkler
    (arazi kullanımı, yol kenarı, hale) her temanın karakterine göre seçildi.
  - Stil üreticisi temayı parametre alıyor. Katmanlar her temada aynı, yalnız renkler değişiyor.
  - **Pastel değerleri birebir korundu:** CI'daki piksel kontrolü bu renkleri arıyor.
    Tek değişiklik: mekân adları `#9A8A9E` → `#75677A`. Eski renk kremde 3,2:1'di, küçük yazı
    için düşüktü.
- **Seçim:** Ayarlar → Görünüm → "Harita teması". Üç kart, her birinde önizleme.
  - Önizleme PNG değil: aynı küçük semt düzeni, temanın paletiyle çiziliyor. Plandaki
    Playwright ile önizleme üretme adımına gerek kalmadı; palet değişince önizleme de değişiyor.
  - Seçince harita stili yeniden yükleniyor. Avatar, buluşma ve rota katmanları stil yüklenince
    yeniden kuruluyor (bu yol zaten vardı).
- **Otomatik gece haritası** (anahtar, **varsayılan kapalı**):
  - Güneş battıktan 30 dk sonra Gece, doğduktan 30 dk sonra seçili tema.
  - Doğuş ve batış cihazda hesaplanıyor (`sun_times.dart`; Wikipedia "Sunrise equation",
    ağsız). Konum ≈ 10 km'ye yuvarlanıyor, yoksa tohum merkezi ya da İstanbul.
  - Geçiş anına zamanlayıcı kuruluyor. Uygulama öne gelince yeniden bakılıyor.
  - Kutup gecesi ve gece yarısı güneşi de ele alınıyor.
  - **Neden varsayılan kapalı:** güncelleyen kullanıcının haritası bir akşam habersiz
    kararmasın. CI'daki emülatör de günün her saatinde koşuyor; açık olsaydı piksel kontrolleri
    saate göre değişirdi.
- **Haritanın üstündeki denetimler Gece temasında da açık kalıyor.** D77'de "koyu harita gelince
  denetimler onu izleyecek" denmişti. Ana ekranda 17 sabit açık renk var (beyaz kartlar, pastel
  şeritler). Onları koyuya çevirmek ayrı ve erişilebilirlik testiyle yapılacak bir adım. Açık
  kartlar koyu haritada okunur kalıyor.
- **Testler:**
  - `test/core/map_theme_test.dart`:
    - her temada stil geçerli, katman listesi Pastel ile aynı, renkler `#RRGGBB`;
    - WCAG kontrastı ≥ 4,5:1: etiket (zemin, yerleşim, park üstünde), su adı, mekân adı;
    - Pastel renkleri değişmedi;
    - güneş saatleri: İstanbul gündönümleri ±5 dk, 30 dk gecikme, sonraki geçiş anı,
      Auckland (UTC gününe denk gelmeyen yerel gün), Tromsø (kutup gecesi ve yaz).
  - `test/widgets/map_theme_test.dart`: seçim kaydediliyor, stil o temanın renginde,
    otomatik gece gece/gündüz, bozuk kayıt Pastel'e dönüyor, kartın seçili durumu ekran
    okuyucuda.
  - Erişilebilirlik testi Ayarlar ekranını zaten tarıyor.
  - Gerçek yazı tipiyle görüntü: `19_gorunum`.
  - Ayarlar uzadığı için `crash_reports_test` anahtarı "dokunulabilir olana kadar" kaydırıyor.
- **Uçtan uca (D86'ya ek):**
  - Çalışırken Gece'ye geçiliyor. Stil yeniden yüklenmeli; karolar, avatarlar ve buluşma iğneleri
    geri gelmeli.
  - Android'de `16c_night_map` görüntüsünde gece renkleri aranıyor (`map_check.py --theme night`).
  - Sonra Pastel'e dönülüyor; harita yine tam olmalı.
- **Kalanlar (plan):** temaya özel dokunuşlar (gece pencereleri, neon parıltı vb.), iğne
  çerçevesi, koyu denetimler, mevsimsel tema, 4–10. temalar.

### D88 — Gece haritasında haritanın üstündeki denetimler de koyu
- **Ne:** `MapChromeTheme` artık haritanın koyuluğunu izliyor (D77'de söylendiği gibi). Harita
  Gece temasındaysa ana ekran ve navigasyon ekranındaki denetimler uygulamanın koyu temasında.
  - Arama çubuğu, mod seçici, hayalet / durum / alt düğmeler, "konumum" düğmesi ve yol tarifi
    panelleri koyu kart (`#342D47`) ve açık mürekkep alıyor. Kart rengi gece zemininden
    (`#1E1B2E`) ayrışsın diye uygulamanın koyu kartından biraz açık.
  - İki yardımcı: `mapChromeSurface` ve `mapChromeInk`. Açık haritada eskisi gibi beyaz ve
    `AppColors.ink` döndürüyorlar; Pastel ve Kâğıt'ta görünüm birebir aynı.
  - **Pastel şeritler pastel kalıyor:** hayalet mod, durum, konum kapalı, çevrimdışı, arkadaşın
    yok, izleyici şeridi, "yaklaşık rota". Yazıları iki durumda da sabit koyu mürekkep. Bu,
    D77'deki pastel etiket kuralının aynısı; koyu denetimler arasında etiket gibi duruyorlar.
  - Uygulama koyu temada ama harita Pastel'deyse denetimler yine açık (D77 değişmedi).
- **Hata yakalandı:** "konumum" düğmesi rengini `MapChromeTheme`'in dışındaki bağlamdan okuyordu;
  gece haritasında beyaz kalıyordu. `Builder` ile içeriden okunuyor. Gerçek yazı tipiyle çekilen
  görüntüde fark edildi.
- **Testler:**
  - Erişilebilirlik testine "harita (gece teması)", "harita (gece teması, yeni izleyici)" ve
    "navigasyon (gece teması)" eklendi. Her biri ×1, ×2 yazı ve koyu tema; kontrast ve dokunma
    hedefi denetleniyor. Ekranın koyu temada olduğu da denetleniyor.
  - Gerçek yazı tipiyle görüntü: `20_harita_gece`. Sahte haritanın zemini temanın rengini
    alıyor.

### D89 — Android 16 deneme kolu: Google "Location Accuracy" penceresi
- **Bulgu (CI #43 `main-api36`):** akış testi (mock) geçti; izin testi ve release duman testi
  kaldı. Log'a gömülü ekran görüntülerinde Google Play hizmetlerinin "For a better experience,
  your device will need to use Location Accuracy" penceresi haritanın üstünde açık duruyordu.
  Sistem pencereleri günlüğünde odak 3 dakika boyunca
  `com.google.android.gms/.../LocationSettingsCheckerActivity`'deydi. Android 16 emülatör
  görüntüsünde konum doğruluğu kapalı geliyor; API 34'te açık.
- **Bu uygulamanın hatası değil:** geolocator, cihazın konum ayarı yetersizse Google'ın kendi
  penceresini açtırıyor. Gerçek telefonda kullanıcı bir kez "Turn on" der.
- **Düzeltme:**
  - `system_dialogs.py`: yalnız "location accuracy" yazan Play hizmetleri penceresinde
    "Turn on"a dokunuyor. Başka Play hizmetleri pencerelerine dokunmuyor.
  - Release duman testi: haritanın ekran görüntüsünden önce aynı pencereye bakıp kapatıyor
    (`dismiss_accuracy`).
- Deneme kolu bir tur daha `continue-on-error` kalıyor. Yeşile dönerse kalıcı kola alınacak.
- **CI #44 sonucu:** doğruluk penceresi kapandı, izin akışı ilerledi. Yeni engel: Android 16'nın
  arka plan konumu ayar sayfası açılıyor ama betiğin kuralları eşleşmiyor. Betik artık kural
  eşleşmeyen sistem pencerelerinin yazılarını ve ekran görüntüsünü (`perm_sys_unknown_*`)
  kaydediyor; kural bir sonraki çalıştırmada bunlara göre eklenecek.

### D90 — Dokunsal geri bildirim
- GELISTIRME_PLANI §4.7: önemli anlarda kısa titreşim.
  - Haritaya uzun basıp buluşma oluşturma penceresi açılınca: orta.
  - Arkadaşlık isteğini kabul: hafif.
  - "Geliyorum 👋": hafif.
  - Hayalet mod düğmesi: seçim tıkı.
- Flutter'ın `HapticFeedback`'i; telefonun "dokunmatik titreşim" ayarı kapalıysa sistem
  titretmez. İzin gerekmez.
- Test: `test/widgets/haptics_test.dart` platform kanalına giden çağrıları kaydediyor (kabul ve
  "Geliyorum").
- Buluşmaya varış titreşimi bilerek yok: varış arka planda algılanıyor; orada titreşim bildirimle
  birlikte düşünülmeli.


### D91 — Buluşma iğnesine koyu çerçeve, damladaki boşluk düzeltildi
- GELISTIRME_PLANI §4.5 not ²: pembe iğne (`#FF8FAB`) krem zeminde yalnız 2,0:1 kontrasttaydı.
  İğnenin dışına 3 px `#C2185B` çerçeve eklendi (krem zeminde 5,5:1).
  - Önce kalın çizgi, üstüne pembe gövde çiziliyor. Gövde rengi ve alanı değişmedi, bu yüzden
    CI'nin piksel iğne kontrolü (`pin_check.py`) aynı rengi arıyor.
- **Bulunan hata:** daire saat yönünde, üçgen ters yönde çiziliyordu. Doldurma kuralı (nonZero)
  yüzünden ikisinin kesiştiği bant boş kalıyordu: beyaz dairenin altında gölgenin göründüğü gri
  bir hilal. Üçgen de saat yönüne çevrildi; Dart ve Android (yerel) çizimi aynı.
- Test: `test/widgets/meetup_pin_test.dart` (gövde rengi, çerçeve, birleşimde boşluk yok,
  kontrast). Cihazda E2E aynı iki noktayı yerel çizimde de denetliyor.

### D92 — Ekran okuyucu için haritadan listeye tek dokunuş, buluşmalarda uzaklık ve yön
- GELISTIRME_PLANI §6'da P2 olarak kalan iki madde (D58'in devamı).
- **Harita:** ekran okuyucu (TalkBack / VoiceOver) açıkken şeritlerin başında bir şerit daha
  çıkıyor: "📋 En yakın: Ayşe, 1,2 km kuzeydoğuda · Listeyi aç". Dokununca yakından uzağa
  sıralı Arkadaşlar listesi açılıyor. Konumum bilinmiyorsa "Arkadaş listesi, yakından uzağa · Aç".
  - Neden yalnız ekran okuyucuda: harita bir platform görünümü, ekran okuyucu avatarları
    okuyamıyor. Görenler için "Arkadaşlar" düğmesi zaten haritada; şerit onlara kalabalık olurdu.
  - Ölçüt Flutter'ın `MediaQuery.accessibleNavigation` değeri (sistem, ekran okuyucu
    açıkken bildiriyor).
- **Buluşmalar listesi:** satırın başında arkadaş listesindeki gibi uzaklık ve yön
  ("1,2 km kuzeydoğuda · Süresi 45 dk"). Konumum bilinmiyorsa yazılmıyor.
- **Veri:** yeni bir şey okunmuyor ya da gönderilmiyor; hesap telefonda, zaten görünen
  konumlardan.
- Test: `test/widgets/screen_reader_list_test.dart` (şerit ekran okuyucuda var, yokken yok, en
  yakın arkadaşın adı ve yönü doğru, dokununca liste; buluşma satırında uzaklık ve yön).
  Erişilebilirlik denetimine "harita (ekran okuyucu)" ve gece teması hâli eklendi (kontrast,
  dokunma alanı, %200 yazı).

### D93 — Gece teması dokunuşları; harita temasını emülatörsüz çizen araç
- GELISTIRME_PLANI §4.5 "temaya özel dokunuşlar", Gece kısmı.
  - **Kıyı parıltısı:** suyun kenarında bulanık, açık mavi (`#5C8FD6`, %55) bir çizgi katmanı
    (`water-glow`). Yalnız Gece'de var; Pastel ve Kâğıt'ın katmanları değişmedi.
  - **Yüksek binalar sıcak:** `buildingHigh` `#4A4170` (mor) → `#6E5A7A` (sıcak leylak). 3B modda
    yüksek binalar ışıklı pencereler gibi hafif öne çıkıyor. Gerçek pencere deseni sprite ister;
    şimdilik yok.
  - 2B bina, su, park ve yol renkleri aynı: CI'daki gece piksel kontrolü (`map_check.py --theme
    night`) aynı renkleri arıyor.
- **Araç:** `tool/map_preview/` (README §7). `export_styles.dart` uygulamanın stil JSON'unu yazar,
  `render.mjs` onu maplibre-gl-js ile başsız Chromium'da gerçek OpenFreeMap karoları üzerinde
  çizer. Renk denemeleri emülatör beklemeden görülüyor; bu değişiklik de böyle denetlendi
  (Kadıköy kıyısı 2B, Osmanağa 3B; `map_check.py --theme night` üç görüntüde de geçti).
  - Plandaki önizleme PNG adımının (§4.5 seçici arayüzü) karşılığı; uygulamaya PNG girmiyor
    (kartlar D87'deki widget).
  - CI'da çalışmıyor; yalnız geliştirici aracı. `node_modules` ve `build/` git dışı.
- Test: `test/core/map_theme_test.dart` (parıltı yalnız Gece'de ve suyun hemen üstünde; yüksek
  binalar alçaklardan açık ve daha sıcak).

### D94 — Uçtan uca testte hesap silme (mock ve Firebase emulator)
- GELISTIRME_PLANI §9, P1: "Firebase modunda hesap silme". Silme akışı (D38) yalnız widget
  testinde ve sahte veritabanında denenmişti; gerçek güvenlik kurallarıyla hiç çalışmamıştı.
  Kurallar istemcinin bir silme adımını reddederse kullanıcının verisi yarım kalırdı.
- **Test:** `integration_test/app_test.dart`'ın son bölümü "hesap silme". Oturum bittiği için en
  sonda. Ayarlar → "Hesabımı sil" → onay → giriş ekranı ve "Hesabın silindi" bildirimi.
  - Mock modda veritabanına doğrudan bakılıyor: profil, konum, durum, iki taraflı arkadaşlık,
    sahibi olduğu ve davetli olduğu buluşmalar.
  - Firebase kolunda oturum kapandığı için uygulama artık okuyamaz. Test silinen kimliği
    `E2E_DELETED_UID:` olarak yazar; `e2e.sh` hareket simülasyonunu durdurduktan sonra
    `firebase/scripts/check_deleted.mjs` ile emulator'e yönetici yetkisiyle bakar.
- **check_deleted.mjs** `AccountRepository.deleteAllData`'nın sildiği her yeri dener: Auth
  kaydı, `users/<uid>`, rıza kaydı, `locations`, `statuses`, e-posta ve telefon arama kayıtları,
  diğer kullanıcılardaki arkadaşlık kaydı ve durum yanıtları, kendi `friends` ve `blocked`
  alt koleksiyonları, gelen/giden istekler, sahibi ya da davetlisi olduğu buluşmalar, davet
  bağlantıları, şikâyetler. Yerelde emulator'de denendi: tohum verisinde 18 kalıntı buluyor,
  olmayan bir kimlikte temiz.

### D95 — Hata sınırı: gri kutu yerine "Bu bölüm gösterilemedi"
- GELISTIRME_PLANI §8, P2. Sürüm derlemesinde bir widget'ın `build`'i hata verirse Flutter o
  parçanın yerine boş gri bir kutu koyuyordu: kullanıcı ne olduğunu ve ne yapacağını bilmiyordu.
- **Ne değişti:** `lib/widgets/friendly_error.dart`, `bootstrap` içinde
  `ErrorWidget.builder`'a bağlanıyor (yalnız sürüm ve profil derlemesinde; hata ayıklamada
  Flutter'ın ayrıntılı kırmızı ekranı kalıyor).
  - Kart: "😕 Bu bölüm gösterilemedi · Bir hata oldu. Kayıt edildi; tekrar deneyebilirsin."
  - **Tekrar dene:** hata veren üst öğeyi yeniden çiziyor (geçici veri hatalarında yeter).
  - **Ana ekrana dön:** yalnız geri gidilebiliyorsa.
  - Dar bir yerde (180×120'den küçük) yalnız bir simge, taşma yok.
  - Uygulamanın çevirilerine, temasına ya da Material atasına dayanmıyor; bozuk bir ortamda da
    çizilsin diye metinler kartın içinde (TR, cihaz İngilizceyse EN).
- Hata Crashlytics'e zaten gidiyor (D73, rızaya bağlı); bu kart yalnız kullanıcıya görünen
  yüz.
- Test: `test/widgets/friendly_error_test.dart` (tekrar dene gerçekten yeniden çiziyor, alt
  ekrandan ana ekrana dönüş, dar alan, MaterialApp dışında çizim, dokunma alanı ve kontrast).

### D96 — Arkadaş kartında uzaklık, yön ve "yürüyor / araçta"
- GELISTIRME_PLANI §4.6 "durum yazısı". Kart önceden yalnız "1,2 km uzakta" diyordu.
- **Şimdi:** "1,2 km kuzeydoğuda · 🚶 yürüyor" ("🚗 araçta"). Yön, arkadaş listesindekiyle
  aynı 8 yönlü pusula (D58). Altında "3 dk önce güncellendi" aynen kalıyor.
- **Hareket kuralı** (`lib/core/location/motion.dart`):
  - Araçta: hız ≥ 5 m/sn (yükleme politikasının araç eşiği, `UploadPolicy.drivingSpeedMps`).
  - Yürüyor: hız ≥ 0,8 m/sn. Masadaki telefonda GPS 0,5 m/sn'ye kadar oynayabiliyor (D59).
  - Konum 2 dakikadan eskiyse hareket yazılmıyor. Duran kişi bir süre yükleme yapmadığı için
    son kayıt hâlâ "yürüyor" diyebilir; hareket edenler 10–15 sn'de bir yüklüyor.
- **Veri:** hız zaten konum belgesinde vardı (arkadaşlar okuyabiliyordu); yeni bir şey
  paylaşılmıyor.
- Test: `test/widgets/friend_motion_test.dart` (eşikler, tazelik, kartta satır).

### D97 — Android uçtan uca testlerinde takılma bekçisi
- **Neden:** CI #44 Firebase kolunda testin 5. saniyesinde uygulamanın ekranı (Activity)
  yeniden yaratıldı (logcat: Geolocator "detaching from activity", ardından aynı başlatma
  niyetiyle yeni ekran). Test eski motora bağlı kaldı; `pump` hiç gelmeyecek kareyi bekledi ve
  23 dakika tek satır yazmadı. İş 25 dk'lık test sınırında kesildi, Firebase kolunun bütün
  denetimleri kayboldu. Ana kolda aynı adım geçti; nedeni uygulamada değil, emülatörde ya da
  test aracında görünüyor. iOS'taki benzer sorun için D82'de bekçi eklenmişti.
- **Ne değişti:** `scripts/ci/e2e.sh` `run_flutter_test`:
  - Test başladıktan sonra (ilk "00:00 +0" satırı) 8 dk (`E2E_STALL_SECS`) çıktı gelmezse
    flutter test durduruluyor. Derleme sırasında sınır 30 dk. Test her adımda satır yazıyor; en
    uzun sessizlik (arka plan izni denetimi) ~3 dk.
  - Akış testleri (`it_`, `fb_`) uygulama verisi silinip bir kez baştan deneniyor; raporda
    "⚠️ takıldı" ve "↻ baştan" satırları kalıyor. İkinci kez takılırsa hata.
  - İzin testi (`perm_`) yeniden denenmiyor: sistem pencereleri betiği o sırada durmuş olabilir.
- Yerelde sahte bir süreçle denendi: sınır aşılınca süreç durduruldu, neden dosyaya yazıldı.

### D98 — Demo için ikinci, küçük APK: yalnız arm64 (~33 MB)
- GELISTIRME_PLANI §7.1. Demo APK'sı ~91 MB: arm64, armeabi-v7a ve x86_64 kütüphaneleri bir
  arada. Telefonların hemen hepsi arm64; x86_64 yalnız emülatör için.
- **Nasıl:** `scripts/ci/arm64_apk.sh` testlerden geçen evrensel APK'yı alıyor:
  - Diğer mimarilerin kütüphanelerini siliyor; geri kalan her dosya aynı (CRC ile denetleniyor).
  - Dosyayı 16 KB sayfaya hizalıyor (Android 15+, Play şartı).
  - Aynı anahtarla, evrensel gibi yalnız v2 şemasıyla imzalıyor.
  - Sonra denetliyor: imza sertifikası, paket adı, sürüm kodu ve adı evrenselle aynı; içinde
    yalnız `lib/arm64-v8a`.
- **Neden `--split-per-abi` değil:** Flutter o modda sürüm koduna mimari başına 1000/2000/4000
  ekliyor. arm64 APK'sını (ör. 2046) kuran telefona sonraki evrensel APK (47) "düşük sürüm"
  diye kurulamazdı: ilk günlerdeki "Uygulama yüklenmedi" sorunu (D46) geri gelirdi. Yeniden
  derlemek de gereksiz: kod zaten test edilen dosyadakiyle aynı. Süre ~2 sn.
- **CI:** `flutter` işinde ayrı adım, `continue-on-error`: başarısız olsa da evrensel APK'nın yolu
  (E2E, yayın) değişmiyor. Ayrı yapıt `Arkada-Demo-APK-arm64`; `Arkada-Demo-APK` yapıtı eskisi gibi
  tek APK (E2E betiği ilk APK'yı alıyor).
- **Yayın:** arm64 APK yalnız evrenselle aynı imza ve sürüm kodundaysa `Arkada-Demo-arm64.apk`
  olarak eklenir ve notlarda bir satır çıkar. Yoksa ya da eşleşmezse eski kopyası silinir; iki
  dosyanın sürümü hiç ayrışmaz.
- **Sınır:** emülatörler x86_64; arm64 kütüphaneleri CI'da çalıştırılamıyor. Evrensel APK'daki
  arm64 kütüphaneleri de zaten aynı durumda: değişen bir şey yok, yalnız diğer mimariler eksik.
- Yerelde denendi: 91 → 33 MB; yanlış anahtarla imza denetimi düşüyor; yayın adımı sahte `gh` ile
  üç durumda (eşleşiyor, yok, yanlış imza) çalıştırıldı.

### D99 — Sürüm notlarında "Bu sürümde" listesi
- GELISTIRME_PLANI §9 "Sürüm notları". Demo sürümünün notları önceden yalnız kurulum adımlarını
  yazıyordu; neyin değiştiği görünmüyordu.
- **Şimdi:** yayın adımı, `demo` etiketi taşınmadan önce önceki yayının commit'ini buluyor
  (`repos/…/commits/demo`). GitHub'ın karşılaştırma API'sinden aradaki commit başlıklarını
  alıyor. Notların başına yeniden eskiye en çok 20 madde yazıyor, gerisi "… ve N değişiklik
  daha". `[skip ci]` ekleri atılıyor; birleştirme commit'leri sayılmıyor.
- Önceki yayın yoksa ya da API cevap vermezse bölüm çıkmıyor; yayın etkilenmiyor.
- **Dil:** commit başlıkları Türkçe, notlar da Türkçe. Plandaki İngilizce not, Play'e çıkınca
  mağazanın "Bu sürümdeki yenilikler" alanı için ayrıca yazılacak (`docs/play/`).
- Yerelde sahte `gh` ile 3 ve 25 commit için denendi; gerçek repoda karşılaştırma API'si de
  denendi (16 commit).

### D100 — Varışta titreşim (uygulama açıkken)
- D90'da buluşmaya varış titreşimi bilerek bırakılmıştı: varış arka planda da algılanıyor.
  Uygulama açıkken varış anı yine de hissedilmeli (GELISTIRME_PLANI §4.7).
- **Navigasyon:** "🎉 Vardın"a geçişte bir kez güçlü titreşim (`heavyImpact`). Hedefte durdukça
  tekrar etmiyor.
- **Yarış modu:** ana ekrandaki "🏁 Can geldi — #3" bildirimiyle orta titreşim. Aynı anda birkaç
  kişi varırsa tek titreşim.
- **Arka plan:** iki yerde de titreşim ekrandaki görünüm üzerinden isteniyor. Uygulama arka
  plandayken Android ve iOS titretmiyor; arkadaş dinleyicileri de 30 sn sonra duruyor (D59).
  Arka planda varış titreşimi, anlık bildirimler (§5.1) gelince bildirimle birlikte
  düşünülecek.
- Test: `haptics_test.dart` (navigasyonda 30 m içindeki hedefe varınca tek `heavyImpact`),
  `race_mode_test.dart` (varış bildirimiyle tek `mediumImpact`).

### D101 — Haritada 🚗 ve 👻 rozetleri
- GELISTIRME_PLANI §4.6 "avatar rozetleri". Avatarın sağ üstünde durum rozeti (D53) zaten vardı.
- **🚗:** arkadaş araçtaysa (hız ≥ 5 m/sn ve konum 2 dk'dan taze; arkadaş kartındaki kural,
  D96) ve durumu yoksa. Durum, kişinin kendi seçimi olduğu için her zaman öncelikli.
- **👻:** hayalet mod açıkken kendi avatarımda (durumum yoksa). Yalnız benim haritamda:
  hayalet modda konum zaten gönderilmiyor, arkadaşlar avatarımı yeni yerde görmüyor.
  Üstteki "👻 Hayalet mod açık" şeridi aynen duruyor.
- **🔋 yok:** pil seviyesi bugün paylaşılmıyor; paylaşmak ayrı bir veri türü ve gizlilik
  metninde ayrı bir madde demek. Şimdilik eklenmedi.
- Rozet avatar görselinin parçası (yerel çizici, D53); imzası değişince görsel bir kez yeniden
  çiziliyor. Demo dünyasında Can ~12,6 m/sn ile tur atıyor: demoda 🚗 hemen görünüyor.
- E2E iğne piksel denetimi avatar alanlarını zaten dışarıda bırakıyor (`E2E_PINAVOID`); rozet
  iğne sayımını etkilemez.
- Test: `test/widgets/avatar_badge_test.dart` (eşik ve tazelik; haritada Can 🚗, durumlu
  arkadaşta durum rozeti, hayalet modda kendi avatarımda 👻 açılıp kapanıyor).

### D102 — Firestore kural kapsamı: tam ve CI'da denetleniyor
- GELISTIRME_PLANI §2.11 ve §9 "Kural kapsamı". Emulator, kural testlerinden sonra her kural
  ifadesinin kaç kez ve hangi sonuçla değerlendirildiğini veriyor (`…:ruleCoverage`).
- **Rapor ne gösterdi (59 test):** hiç denenmemiş ifade yoktu; ama 33 ifade hep aynı sonucu
  veriyordu:
  - `signedIn()` 30'dan fazla yolda hep "doğru": giriş yapmamış istemci yalnız konum okumada
    denenmişti. Kurallar doğruydu, test yoktu.
  - Arkadaşlık belgesinde `uid != fid` hep doğru: kendisiyle arkadaşlık denenmemişti.
  - Konumda isteğe bağlı sayılar (`accuracy`, `heading`, `speed`) hep yazılıydı: alanın hiç
    olmadığı durum denenmemişti.
- **Eklenen testler (3):**
  - Giriş yapmamış istemci 11 yolun her birine yazamıyor, okuyamıyor, silemiyor; davet, istek
    ve şikâyet listeleyemiyor; yalnız uygulama ayarını (`config`) okuyabiliyor. Her adımda aynı
    işlem asıl sahibiyle tekrarlanıyor ve geçiyor: ret verinin biçiminden değil kimlikten.
  - Kendisiyle arkadaşlık belgesi açılamıyor.
  - Konumda isteğe bağlı sayılar yazılmayabiliyor; yazılırsa sayı olmalı.
  - Test yazarken bir şey daha görüldü: Ali, Cem'i engelledikten sonra Cem'e istek gönderemiyor.
    Kural doğru davrandı (D43); test sırası düzeltildi.
- **Denetim:** `firebase/scripts/rules_coverage.mjs`, `npm run test:rules` içinde testlerden
  hemen sonra çalışıyor. Hiç denenmemiş ya da hep aynı sonucu veren ifade varsa satırını ve
  metnini yazıp düşüyor. Şu an 1.540 ifadenin hepsi iki yönde de denenmiş. Yeni bir kural
  dalı, iki yönü de test edilmeden CI'dan geçemez.
- Denetim yerelde iki yönde denendi: tam takımda geçti; yalnız konum testleriyle 39 eksik ifade
  listeleyip düştü.

### D103 — Uygulamanın yazı tipi: Nunito
- GELISTIRME_PLANI §4.8: yuvarlak, sıcak bir yazı tipi. Önceden telefonun yazı tipi (Android'de
  Roboto) kullanılıyordu.
- **Neden Nunito:** yuvarlak uçlu, uygulamanın sıcak, sevimli havasına uygun. Baloo 2 daha gösterişli ama
  uzun Türkçe metinlerde (gizlilik, açık rıza) yorucu. Türkçe karakterlerin hepsi var. Lisansı
  SIL OFL 1.1: uygulamaya gömülüp dağıtılabilir, lisans metni yanında durmalı.
- **Nasıl:**
  - Google Fonts'un değişken yazı tipinden (`Nunito[wght].ttf`) fontTools ile sabit kalınlıklar
    üretildi: 400, 500, 600, 700, 800. Uygulamada kullanılan kalınlıklar bunlar.
  - Flutter'da kalınlık değişken yazı tipinin eksenine her platformda kendiliğinden geçmediği için
    sabit dosyalar seçildi. Toplam ~650 KB.
  - `ThemeData.fontFamily` = `Nunito` (açık ve koyu tema). Emoji ve diğer yazılar sistemin yedek
    yazı tiplerinden geliyor.
  - Lisans `assets/fonts/OFL.txt`; uygulamanın lisans listesine ekleniyor.
  - Ayarlar'a "Açık kaynak lisansları" satırı eklendi (Flutter'ın lisans sayfası): paketlerin ve
    yazı tipinin lisansları. Önceden uygulamada böyle bir sayfa yoktu.
- **Harita yazıları** değişmedi: MapLibre etiketleri glyph sunucusundan (OpenFreeMap, Noto Sans)
  geliyor. Nunito'nun glyph dosyaları ayrıca üretilip barındırılmalı; şimdilik yok.
- **Denetim:** gerçek yazı tipiyle ekran görüntüsü testleri (D66) artık Nunito'yu yüklüyor. 120
  görüntüde (TR/EN, dikey, yatay, koyu) taşma ve "…" ile kesilen metin yok. %200 yazı
  testleri (D57) test yazı tipiyle çalıştığı için değişmedi.

### D104 — "Verilerimi indir"
- GELISTIRME_PLANI §3.4. KVKK md. 11 (bilgi talep etme) ile GDPR md. 15 (erişim) ve 20
  (taşınabilirlik): kişi sunucudaki verisini e-postayla istemeden, kendisi alabilmeli.
- **Ayarlar → Verilerimi indir:** veriler sunucudan okunuyor (çevrimdışıysa hata; önbellekteki
  eksik bir kopya "bütün verin" diye verilmiyor), girintili JSON'a çevriliyor, paylaşım menüsü
  açılıyor (`arkada-verilerim-YYYY-AA-GG.json`). Dosya yalnız telefonda oluşuyor; hiçbir
  sunucuya kendiliğinden gitmiyor.
- **İçerik** (`lib/data/repositories/data_export_repository.dart`, biçim `arkada-export-1`; D109'dan beri `-2`):
  hesap (uid, e-posta, telefon), profil, rıza kaydı, son konum, durum, durumuma gelen ve
  arkadaşlarımın durumuna verdiğim yanıtlar, arkadaşlar (uid, görünen ad, paylaşım ayarı), gelen
  ve giden istekler, davetli olduğum buluşmalar, engellediklerim, gönderdiğim şikâyetler, davet
  bağlantılarım, arama kayıtlarımın anahtarları. Yani hesap silmenin (D38) sildiği her şey.
- **Dışarıda kalan:** arkadaşların konumu ve durumu, davetli olmadığım buluşmalar, başkalarının
  hakkımdaki şikâyetleri (D43: şikâyet edilen göremez). Başkasından yalnız uygulamada zaten
  gördüğüm şey var: arkadaşın uid'si ve görünen adı.
- Zamanlar ISO 8601 (UTC). Firestore türleri düz JSON'a çevriliyor.
- Kurallar değişmedi: okunan her yolu sahibi zaten okuyabiliyordu (hesap silme de okuyor).
- Gizlilik politikası (TR/EN) "Hakların" bölümüne "Erişim ve taşınabilirlik" maddesi eklendi.
  Yeni bir veri işlenmediği için rıza sürümü değişmedi.
- Test: `test/data/data_export_test.dart` (bütün alanlar; başkalarının konumu, buluşması, arama
  anahtarı ve hakkımdaki şikâyet yok; yeni hesapta boş alanlar), `screens_test.dart` (Ayarlar'dan
  dokununca demo hesabının JSON'u paylaşım menüsüne gidiyor).

### D105 — Avatar baş harfleri: görünen karakter ve Türkçe büyük harf
- GELISTIRME_PLANI §12.1'deki küçük borç. Emoji seçmemiş kişinin avatarında adının baş harfleri
  yazıyor.
- **İki hata vardı:**
  - İlk harf, Unicode kod noktası olarak alınıyordu. Birden fazla kod noktasından oluşan bir
    karakter bölünüyordu: bayrak (🇹🇷 → yarım bayrak), ten rengi (👍🏽 → renksiz el), aile emojisi,
    birleşik aksan.
  - Büyütme dilden bağımsızdı: "ilker" → "I", "ırmak" → "I". Türkçe'de "İ" ve "I" olmalı.
- **Şimdi:** `characters` paketiyle görünen ilk karakter alınıyor. `i` → `İ`, `ı` → `I`; gerisi
  normal büyütme. Ad büyük harfle yazılmışsa olduğu gibi kalıyor ("Ian" → "I").
- `characters` zaten Flutter'la geliyordu; pubspec'e doğrudan bağımlılık olarak yazıldı.
- Test: `test/data/app_user_initials_test.dart`.

### D106 — Vurgu rengi seçimi
- GELISTIRME_PLANI §4.4. Ayarlar → Görünüm'de, tema seçiminin altında altı pastel daire: Pembe
  (varsayılan), Lavanta, Nane, Şeftali, Gökyüzü, Limon. Seçim telefonda saklanıyor (`accent`);
  bilinmeyen değer pembeye düşüyor.
- **Neyi boyuyor:**
  - Uygulamanın teması. Açık temada renk Material'ın tohum rengi: düğme aynı tonun okunaklı
    koyusu oluyor. Koyu temada düğme pastel tonun kendisi, üstündeki yazı aynı tonun çok koyusu.
  - Harita üstündeki denetimler (`MapChromeTheme`) de seçili rengi izliyor.
  - Haritada kendi avatarımın halkası (ana harita ve yol tarifi). Arkadaşların halkası beyaz
    kalıyor. Avatar Android'de yerelde çiziliyor (D29); kanala halka rengi eklendi.
- **Boyamadığı:** buluşma iğnesi, rota çizgisi ve harita yazıları. Haritada herkes için aynı
  anlamı taşıyorlar, pembe kalıyor.
- Pembe seçiliyken tema önceki temanın birebir aynısı. E2E ve ekran görüntüsü testleri
  değişmiyor.
- **Material You yapılmadı:** yeni bir paket gerektiriyor ve iOS'ta karşılığı yok.
- **Kontrast:** her rengin açık ve koyu temasında düğme ile tonal düğme yazısı en az 4,5:1.
  Seçicideki tik ile pastel daire arasında da en az 4,5:1. Testte ölçülüyor.
- **Ekran okuyucu:**
  - Her daire 52 dp; ekran okuyucu rengin adını ve seçili olup olmadığını söylüyor.
  - Yolda bulunan hata: harita teması kartları ile haritadaki Arkadaşlar/Buluşmalar/Ayarlar
    düğmelerinde `Semantics(excludeSemantics: true)` alttaki dokunma eylemini de dışlıyordu.
    TalkBack "düğme" diyordu ama çift dokunma bir şey yapmıyordu.
  - Eylem artık `Semantics.onTap` ile veriliyor. Erişilebilirlik taraması (D57), "düğme" denen
    her etkin öğede dokunma eylemi arıyor. Eski kodda bu üç düğmeyi yakaladığı denendi.
- Test: `test/widgets/accent_color_test.dart` (kontrast, varsayılan, kalıcılık, seçici, gerçek
  uygulama kabuğu, halka pikseli), `avatar_badge_test.dart` (renk değişince kendi avatarım yeni
  halkayla yeniden çiziliyor).

### D107 — Avatar yeni konumuna kayarak gidiyor
- GELISTIRME_PLANI §4.6. Önceden arkadaşın konumu güncellenince avatarı haritada yeni yerine
  sıçrıyordu. Araçtaki biri, demo dünyasında 3 saniyede ~40 m sıçrıyordu.
- **Şimdi:** avatar eski yerinden yenisine 600 ms'de, yumuşak başlayıp yumuşak duran bir eğriyle
  kayıyor. Ana haritada herkes için geçerli, kendi avatarım dahil.
- **Nasıl:**
  - `MapLayers`, ekranın kare çağrısıyla (`scheduleFrameCallback`) ara konumları hesaplıyor ve
    GeoJSON kaynağına yazıyor.
  - Uygulama arka plandayken kare gelmediği için kayma da duruyor.
  - Yazım en sık 40 ms'de bir (~25 kare/sn). Önceki yazım yerel haritaya ulaşmadıysa kare
    atlanıyor; yavaş cihazda kuyruk birikmiyor. Son kare her zaman tam hedefe yazılıyor.
  - Kayma yarıdayken yeni konum gelirse kayma ekrandaki ara konumdan yeni hedefe devam ediyor.
    Eski hedef hiç çizilmiyor: her güncellemenin bir sıra numarası var, sırada bekleyen eski
    kareler atılıyor.
- **Kaymayan durumlar:**
  - İlk görünüş.
  - 0,5 m'den kısa oynama.
  - 2 km'den uzun sıçrama (ör. saatler sonra açılış). Kilometrelerce kayan avatar yanlış bir
    yol izlenimi veriyor.
  - Sistemde "animasyonları kaldır" açıksa (`MediaQuery.disableAnimations`).
- **Navigasyon ekranında yok:** orada kamera benim konumumu izliyor. Avatar 600 ms geriden
  gelse kamerayla arası açılıp kapanırdı.
- Dokunma ve E2E sorguları haritada çizilen konumu görüyor; avatar kayarken dokunuş onu buluyor.
- Test: `test/widgets/avatar_slide_test.dart`:
  - Ara konumlar gönderiliyor, sayıları sınırlı, geri sıçrama yok, son kare tam hedefte.
  - Uzak sıçrama kaymıyor.
  - Yarıda gelen yeni konumda eski hedef hiç çizilmiyor.
  - "Animasyonları kaldır" açıkken doğrudan yeni yerde.

### D108 — "Animasyonları kaldır" kamera geçişlerinde de geçerli
- GELISTIRME_PLANI §4.7 ve §6. Sistem ayarı (Android: "Animasyonları kaldır", iOS: "Hareketi
  azalt") açıkken avatar kayması D107'de kapanmıştı. Harita kamerası ise hâlâ kayarak
  gidiyordu.
- **Şimdi:** bu ayar açıkken kamera doğrudan yeni yerine geçiyor (`moveCamera`). Geçerli
  durumlar:
  - Ana haritada "Konumum" düğmesi.
  - Yürüyüş/araç kipi değişince eğim ve yakınlık.
  - Aranan yere gitme.
  - Navigasyonda beni izleyen kamera, "hepsini göster" ve kip değişince eğim.
- Ayar kapalıyken (varsayılan) hiçbir şey değişmedi. E2E ve ekran görüntüleri etkilenmiyor.
- Ortak yardımcı: `moveCameraTo(controller, update, animate:)` (`map_layers.dart`).
- Test: `avatar_slide_test.dart`. "Konumum"a dokununca ayar kapalıyken kamera kayıyor; açıkken
  doğrudan geçiyor ve açılışta da hiç kayma olmuyor. Sahte harita kamera çağrılarını
  kaydediyor.

### D109 — "Dürt": arkadaşa hızlı tepki
- GELISTIRME_PLANI §5.6. Arkadaşa tek dokunuşla 👋 ❤️ 😂 🔥 🤗 gönderilebiliyor.
- Plandaki 🫶 yerine 🤗: 🫶 Emoji 14 (2021). Android 12 ve öncesinin yazı tipinde yok, kutu
  olarak görünüyordu (ekran görüntüsü testinde de). 🤗 2015'ten beri her yerde var.
- **Kullanım:**
  - Arkadaş kartında "Yanına git"in altında "Hızlı tepki" satırı: beş yuvarlak düğme (52 dp).
  - Dokununca kartın içinde "👋 gönderildi ✓ Ayşe uygulamada görecek." yazıyor. Alttaki
    SnackBar kartın arkasında kalırdı.
  - Alıcı haritada kısa bir bildirim görüyor ("🔥 Can sana tepki gönderdi"), hafif bir
    titreşimle. Birden fazla tepki tek bildirimde: "Tepkiler: 👋 Ayşe · 🤗 Zeynep".
  - Uygulama kapalıyken gelenler açılınca bir kez gösteriliyor. Son gösterilen tepkinin zamanı
    telefonda, hesap başına tutuluyor (mikrosaniye). İlk sürüm milisaniye tutuyordu;
    Firestore zamanı mikrosaniyeli olduğu için aynı tepki her açılışta yeniden gösteriliyordu.
    Test yakaladı.
  - **Anlık bildirim yok:** Spark planında sunucu kodu yok (§5.1). "Geliyorum" (D65) ile
    aynı.
  - Avatara uzun basmak haritada buluşma oluşturuyor; tepki oraya konmadı.
- **Veri:** `users/{alıcı}/pokes/{gönderen}` = `{emoji, createdAt (sunucu), expireAt (TTL)}`.
  - Kişi başına tek belge: yeniden göndermek üstüne yazıyor, gelen kutusu şişmiyor.
  - `expireAt` = gönderim + 1 gün; Firestore TTL siliyor (`firestore.indexes.json`).
  - Metin, konum ya da ad yok. Ad, alıcının zaten okuyabildiği arkadaş profilinden geliyor.
    Arkadaşı olmayanın (silinmiş, engellenmiş) tepkisi gösterilmiyor.
- **Kurallar:**
  - Yazma yalnız gönderenin kendi belgesine. Alıcının arkadaş listesinde olmalı. Konum
    paylaşımı kapalı arkadaş da gönderebilir, çünkü tepkide konum yok.
  - Engellemek arkadaşlığı sildiği için (D43) engellenen gönderemiyor.
  - Yalnız beş emoji. Alan listesi sabit. `createdAt` sunucu zamanı.
  - Aynı kişiye en sık 10 sn'de bir; plandaki "dakikada 5"e yakın, kuralla ölçülebilen en
    basit sınır.
  - Okuma: alıcı hepsini, gönderen yalnız kendininkini. Silme: ikisi de.
  - Uygulama da 10 sn dolmadan ikinci tepkiyi göndermiyor; "Az önce gönderdin. Birkaç saniye
    bekle." yazıyor.
- **Hesap silme** (D38): gelen kutusu ve arkadaşlara gönderdiğim son tepkiler siliniyor.
  Arkadaşlığı önceden bitmiş birine gönderdiğim tepkiyi bulmanın yolu yok; TTL bir günde
  siliyor.
- **Verilerimi indir** (D104): `pokesToMe` ve `myPokesToFriends` eklendi, biçim
  `arkada-export-2` (D110'da `-3`).
- **Gizlilik politikası** (TR/EN): "Hızlı tepkiler" maddesi (ne tutulur, kim görür, ne zaman
  silinir). Rıza sürümü değişmedi (4). Konum ya da yeni bir hassas veri yok; "Geliyorum"
  yanıtıyla (D65) aynı türden.
- **Test:**
  - Kural testleri: arkadaş/yabancı/başkası adına/kendine, alanlar, beş emoji, 10 sn sınırı,
    engelleme, silme, giriş yapmamış istemci, hesap silme. 70 test; kapsam denetimi (D102)
    tam, 1618 ifade.
  - `poke_test.dart`: kart, bekleme, harita bildirimi, yabancı, yeniden açılış.
  - `repositories_test.dart` (hesap silme) ve `data_export_test.dart`.


### D110 — Kişi bazında "yalnız semt" (yaklaşık konum)
- **Ne:** GELISTIRME_PLANI §5.9. "Konumumu kimler görüyor" ekranında, paylaşımı açık her
  arkadaşın altında **Yalnız semt (~1 km)** kutusu var. İşaretlenen arkadaş tam konumu
  göremiyor, yalnız ~1 km'lik bir alanı görüyor. Varsayılan değişmedi: yeni ve eski
  arkadaşlıklar tam konumla.
- **Neden kurala dayanıyor:** Yuvarlamayı yalnız gören tarafın uygulamasında yapmak
  gizlilik sağlamazdı; kurcalanmış bir istemci tam konumu okurdu. Bu yüzden:
  - `users/{ben}/friends/{arkadaş}.approx == true` ise `locations/{ben}` o arkadaşa
    **okunmuyor** (`sharesExactWith`).
  - Yuvarlanmış konum ayrı bir belgede: `approxLocations/{ben}` =
    `{lat, lng, updatedAt, expireAt}`. Doğruluk, hız ve yön yok, çünkü hız "araçta"yı,
    doğruluk da hücre içindeki yeri ele verirdi. Okuma: konumu görebilen her arkadaş (tam
    görenler için yeni bir şey değil).
  - Seçimi yalnız sahibi değiştirebiliyor ve değer yalnız evet/hayır olabiliyor. Arkadaşlık
    oluşturulurken alan yazılamıyor, yani her arkadaşlık tam konumla başlıyor.
- **Izgara** (`core/geo/approx_grid.dart`):
  - Enlemde 0,01°. Boylam adımı enleme göre genişliyor, böylece hücre ~1,1 × 1,1 km kare
    oluyor. Yazılan nokta hücrenin merkezi.
  - Sınırda oynayan GPS hücreyi titretip "şu sınırın yanında" bilgisini vermesin diye hücre,
    sınırın 250 m dışına çıkılmadıkça değişmiyor.
  - Haritadaki daire 800 m yarıçaplı, yani hücrenin köşesine kadar.
- **Ne zaman yazılır** (`core/location/approx_sharing.dart`, saf mantık):
  - Yalnız "yalnız semt" gören en az bir arkadaş varken. Takipçi `friendsProvider`'ı
    dinliyor. İlk seçimde son konumla hemen yazıyor (hayalet moddaysa yazmıyor); son seçim
    kalkınca belgeyi siliyor.
  - Tam konum her yüklendiğinde: hücre değiştiyse ya da son yazımın üstünden 9 dk geçtiyse.
    Hareketsizken tam konum 10 dk'da bir yüklendiği için "x dk önce" ikisinde aynı hızda
    tazeleniyor; hücre içindeki yürüyüş sunucuya hiç gitmiyor. Spark kotasına ek yük, yalnız
    bu seçeneği kullananlarda 10 dk'da bir yazım.
  - Hayalet mod, çıkış ve hesap silme bu belgeyi de **koşulsuz** siliyor. Seçim kalktıktan
    sonra kalmış eski bir belge bile hayalet modda okunamasın.
- **Gören taraf:**
  - `friendShareModeProvider` (eski `friendSharesWithMeProvider`) üç değer veriyor: kapalı,
    tam, yalnız semt. Konum buna göre `locations` ya da `approxLocations` belgesinden
    dinleniyor.
  - `UserLocation.approximate`: harita avatarı hücre merkezine koyuyor ve altına arkadaşın
    renginde yarı saydam bir daire çiziyor (`people-approx-layer`). Daire haritaya yapışık
    ve gerçek büyüklüğünde: yarıçap metre değil piksel istediği için her özellik zoom 0'daki
    karşılığını (`r0`) taşıyor, `interpolate exponential 2` ile zoom başına iki katına çıkıyor.
  - Kişi kartında ve arkadaş listesinde "📍 yaklaşık konum, ~1 km". Uzaklık ve yön hücre
    merkezine göre; hız olmadığı için yürüyor/araçta rozeti çıkmıyor. "Yanına git" hücre
    merkezine götürüyor.
- **Bilerek dışarıda kalanlar:**
  - Kabul edilen buluşmada (D67) kalan mesafe ve tahmini varış zamanı paylaşılmaya devam
    ediyor. Buluşmaya katılmak açık bir seçim; tek tek arkadaş ayarı onu değiştirmiyor.
  - Demo dünyasında yaklaşık paylaşan bir bot yok. E2E'nin saydığı avatarlar ve pikseller
    değişmesin diye eklenmedi. Seçenek demoda açılıp kapanabiliyor; gören taraf
    `approx_location_test.dart`'ta deneniyor.
- **Gizlilik politikası** (TR/EN): "Yaklaşık konum" maddesi (ne tutulur, kim görür, ne zaman
  silinir). Son konumun silinme maddesine hayalet mod eklendi (zaten öyleydi). Rıza sürümü
  değişmedi (4): yeni bir amaç ya da yeni bir veri türü yok, mevcut konumun daha az kesin bir
  kopyası.
- **Verilerimi indir** (D104): `approxLocation` eklendi, biçim `arkada-export-3`.
- **Test:**
  - Kurallar: yalnız semt seçilen arkadaş tam konumu okuyamıyor ama yuvarlanmışı okuyor,
    seçim geri alınınca yeniden tam; paylaşım kapalı / yabancı / giriş yapmamış okuyamıyor;
    seçimi yalnız sahibi ve yalnız bool yazıyor; oluştururken yazılamıyor; belgeye fazladan
    alan (doğruluk, hız), geçersiz enlem ya da zaman yazılamıyor; hesap silme. 74 test,
    kapsam denetimi (D102) tam, 1677 ifade.
  - `approx_location_test.dart`: ızgara (hücre boyu, geçerli aralık, sınırda titremez),
    yazma kararı, paylaşan taraf (hayalet mod dahil), gören taraf, kişi kartı, harita
    katmanı ve sırası, ayar ekranı.
  - `repositories_test.dart` (hesap silme, TTL alanı) ve `data_export_test.dart`.
  - E2E (demo modu): Ayşe yalnız semt açınca dairenin yerel haritada çizildiği, kapatınca
    kalktığı deneniyor (`16d_approx_area`). Yarıçap ifadesini birim testleri yerel haritada
    deneyemiyor.

### D111 — Yerlerim: ev, iş, okul (yalnız telefonda)
- **Ne:** GELISTIRME_PLANI §5.5. Ayarlar → **Yerlerim**: Ev 🏠, İş 💼, Okul 🎓. Her biri için
  **Buradayım** şu anki konumu kaydediyor, **Kaldır** siliyor. Kayıtlı yere 150 m
  yaklaşınca arkadaşların avatarında 🏠 rozetini, kartında ve listede "🏠 evde" yazısını
  görüyor. Yer yoksa hiçbir şey değişmiyor.
- **Neden yalnız telefonda:** Plan iki seçenek veriyordu: cihaz ya da
  `users/{uid}/private/places`. Ev adresi en hassas konum bilgisi; sunucuda durması (sızıntı,
  yanlış kural, yönetici erişimi) gereksiz bir risk. Etiketi hesaplamak için sunucuya gerek
  yok: konum zaten telefonda. Bu yüzden:
  - Yerler `SharedPreferences`'ta, hesap başına (`places.<uid>`). Uygulama verisi bulut
    yedeğine alınmıyor (D39), yani telefon değişince yeniden kaydetmek gerekiyor. Bilinçli.
  - Sunucuya yalnız `locations/{uid}.place` = `home | work | school` gidiyor. Kural başka
    değeri ve başka alanı reddediyor, yerin koordinatı hiçbir belgeye yazılamıyor.
  - "Yalnız semt" gören arkadaş (D110) etiketi de görmüyor: yuvarlanmış belgede alan yok.
    "Evde" ile semt birlikte evin semtini ele verirdi.
  - Hayalet modda konumla birlikte etiket de gitmiyor.
  - Hesap silinince telefondaki yerler de siliniyor. Çıkışta kalıyor: aynı hesapla geri
    gelince yeniden kurmak gerekmesin; başka hesap onları görmüyor.
- **Giriş/çıkış:** konum her yüklendiğinde (`LocationTracker._publish`) hesaplanıyor. 150 m
  içinde giriyor, 250 m dışına çıkmadan çıkmıyor; kapının önünde oynayan GPS etiketi
  titretmesin. İki yer üst üsteyse en yakını. Geofence (Android Geofencing API, iOS
  `CLCircularRegion`) kullanılmadı: yeni yerel kod ve izin demek, etiket de zaten konumla
  aynı hızda gidiyor. Yer eklenip kaldırılınca son konum hemen yeniden yükleniyor; yoksa
  hareketsizken 10 dk bekleyecekti.
- **Rozet sırası:** durum (D53) > yer > araçta 🚗 (D101).
- **Dışarıda kalanlar:** haritadan yer seçmek (yalnız "Buradayım"), yarıçap ayarı, "eve
  vardı" bildirimi (§5.1, sunucu kodu gerekiyor).
- **Gizlilik politikası** (TR/EN): konum maddesine "yerlerden birindeysen yalnız hangisi",
  cihazdaki ayarlara "Yerlerim'de kaydettiğin konumlar". Rıza sürümü değişmedi (4): yeni bir
  amaç yok, sunucuya giden tek şey konumdan türeyen bir etiket.
- **Verilerimi indir** (D104): etiket `location` içinde zaten geliyor; yerler sunucuda
  olmadığı için dosyada yok.
- **Test:** kural testi (yalnız üç değer, fazladan alan yok; 75 test, kapsam tam, 1684
  ifade); `places_test.dart`: giriş/çıkış payı, saklama, "Buradayım" → yalnız etiket,
  kaldırınca etiket hemen kalkar, evden çıkınca kalkar, hayalet mod, konum bilinmezken,
  arkadaş kartı ve avatar rozeti. Erişilebilirlik testine Yerlerim ekranı eklendi.

### D112 — Yarışta herkes varınca konfeti
- **Ne:** GELISTIRME_PLANI §4.7. Yarış modundaki buluşmada (D67) kabul eden herkes (en az iki
  kişi) noktaya varınca ayrıntı ekranında:
  - Yarış kartında "🎉 Herkes geldi!".
  - 1,8 sn'lik pastel bir konfeti yağmuru ve orta bir titreşim.
- **Bir kez:** Konfeti bu oturumda her buluşma için bir kez oynuyor
  (`celebratedMeetupsProvider`). Ekrana geri dönünce yazı kalıyor, konfeti ve titreşim
  tekrarlanmıyor. Telefonda saklanmıyor: uygulama yeniden açılınca bir kez daha oynayabilir.
  Buluşma bitince zaten listeden kalkıyor.
- **Neden yalnız ayrıntı ekranında:** Haritada her varışta zaten kısa bir bildirim ve titreşim
  var (D100). Haritanın üstünde parçacık çizmek E2E'nin piksel denetimlerine karışabilirdi.
  Ayrıntı ekranı sıralamanın göründüğü yer.
- **Erişilebilirlik:** Sistemde "animasyonları kaldır" açıksa konfeti hiç çizilmiyor, yazı ve
  titreşim kalıyor. Katman dokunuşları engellemiyor ve ekran okuyucuya görünmüyor
  (`IgnorePointer`, `ExcludeSemantics`).
- **Paket yok:** `CustomPainter` ile 60 parça. Sabit tohumlu rastgele sayı kullanıldığı için
  testte de her seferinde aynı desen çıkıyor.
- **Test:** `race_mode_test.dart`: iki kişi daha varınca "4 of 4", yazı, konfeti, titreşim;
  konfeti 2 sn içinde kalkıyor; ekrana dönünce tekrar yok; "animasyonları kaldır" açıkken
  konfeti yok ama yazı ve titreşim var.

### D113 — Yüksek kontrast harita teması
- **Ne:** GELISTIRME_PLANI §4.5 #4 ve §6. Ayarlar → Görünüm → Harita'da dördüncü kart
  **Yüksek kontrast**. Renkler plandaki tablodan:
  - Beyaz zemin, mavi su, yeşil park.
  - Sarı ana yollar, turuncu otoyollar, siyah yazı.
  - Tabloda olmayan ara renkler bu karaktere göre seçildi.
- **Tema yalnız renk değil:**
  - **Yol kenarları siyah ve kalın:** kenar dolgudan zoom 12'de 2, zoom 18'de 6 birim geniş
    (diğer temalarda 1 ve 3).
  - **Etiket haleleri 1,7 kat kalın.**
  - **3B bina yok:** yürüyüş modunda da düz binalar, kalabalık azalıyor. `MapLayers.flatBuildings`
    ana haritada ve navigasyonda temadan geliyor.
  - Bunlar için palete üç alan eklendi (`casingExtra`, `haloScale`, `flatBuildings`).
    Varsayılanları eski değerler, diğer temaların stili aynı kaldı. CI piksel kontrolünün
    aradığı Pastel renkleri değişmedi.
- **Otomatik gece bu temayı değiştirmiyor:** yüksek kontrast bilinçli bir erişilebilirlik
  seçimi. Gece teması koyu ve daha düşük kontrastlı.
- **Öneri:** telefonda "kontrastı artır" açıksa (`MediaQuery.highContrastOf`) tema kartlarının
  altında "Telefonunda kontrast artırılmış: harita da öyle olsun mu? · Kullan" satırı çıkıyor.
  Otomatik seçilmiyor: haritanın görünüşünü kullanıcıya sormadan değiştirmek istemedik.
- **Dışarıda kalan:** buluşma iğnesi her temada aynı (pembe, koyu çerçeve, D91). Plandaki
  `#C2005A` iğne rengi uygulanmadı; çerçeveyle beyaz zeminde zaten ≥ 3:1.
- **Test:**
  - Stil: katmanlar diğer temalarla aynı; kenar siyah ve genişlik farkı 2/6 (Pastel 1/3);
    haleler 1,7 kat; yazı zeminde ve yerleşimde ≥ 7:1 (AAA).
  - Otomatik gece açıkken gece de Yüksek kontrast kalıyor.
  - Öneri satırı yalnız kontrast artırılmışken çıkıyor ve "Kullan" temayı seçiyor.
  - Yürüyüş modunda 3B katmanlar Yüksek kontrastta kapalı, Pastel'de açık.

### D114 — Çevrimdışıyken konum yazımları birikmiyor
- **Sorun:** GELISTIRME_PLANI §7.3 "toplu yükleme". Çevrimdışı Firestore her `set`'i telefondaki
  kuyruğa alıyor ve bağlantı gelince hepsini sırayla gönderiyor. Her biri ayrı bir yazım olarak
  sayılıyor.
  - Ayrıca `set`'in Future'ı sunucu onayına kadar bitmiyor. Bu sürede `SharingEngine`'in "son
    yüklenen" konumu da güncellenmiyordu. Bu yüzden onaysız beklerken gelen her örnek "süre
    doldu" sayılıp yeni bir yazım açıyordu.
  - Sonuç: bir saatlik metro yolculuğu kuyrukta ~240 yazım demekti. Spark kotasında günde
    20.000 yazım var. Arkadaşlar da bağlantı gelince eski konumların hızla oynatılmasını
    görüyordu.
- **Çözüm:** `LocationTracker._publish` artık bir yazım onaylanmadan yenisini göndermiyor.
  - Arada gelen örneklerden yalnız en sonuncusu tutuluyor. Onay gelince o gönderiliyor, sonra
    durum normale dönüyor.
  - Kuyrukta en çok bir yazım ve bir bekleyen konum kalıyor.
  - Normal bağlantıda onay bir saniyenin altında geldiği için davranış değişmiyor.
- **Hayalet mod:** silme, onay bekleyen yazımın arkasına sıralanıyor; sunucuda sonuç yine
  "konum yok". Bekleyen konum da düşürülüyor, onay gelince gönderilmiyor.
- **Kapsam:** Yalnız konum yazımı. Yaklaşık konum (D110) ve yer etiketi (D111) aynı yazım
  yolundan geçiyor. Buluşma ilerlemesi zaten 30 sn'de bir ve buluşma süresince yazılıyor;
  ona dokunulmadı.
- **Test:** `location_tracker_test.dart`: onayı elle veren sahte depo. Onaysız yazım varken
  dört yeni konum yeni yazım açmıyor; onay gelince yalnız sonuncusu gidiyor; hayalet mod
  bekleyeni düşürüyor.

### D115 — "Bugün": günün rotası yalnız telefonda, 7 gün
- **Ne:** GELISTIRME_PLANI §5.10. Ayarlar → **Bugün**. İsteğe bağlı, varsayılan kapalı.
  Açılınca rota ve duraklar yalnız telefonda tutulur. Sunucuya, arkadaşlara ya da harita
  karosu sunucusuna hiçbir şey gitmez.
- **SQLite yerine `shared_preferences`:** yeni bir yerel eklenti (Android/iOS derlemesi,
  iOS gizlilik bildirimi) eklemek istemedik.
  - Her gün ayrı bir anahtarda: `history.<uid>.d.2026-12-14`. Yazarken yalnız o günün metni
    değişiyor.
  - Metin sıkı: `saniye,enlem,boylam;...`, 5 ondalık (≈ 1 m). Gün başına en çok 2.000 nokta;
    7 gün dolu bile olsa ~350 KB.
  - Telefona yazım en çok dakikada bir. Arada biriken son nokta, uygulama arka plana geçince
    (`appForegroundProvider`) ya da sağlayıcı kapanınca yazılıyor.
- **Kayıt kuralları (`DayHistory.shouldRecord`):**
  - 100 m'den kötü doğruluktaki örnek alınmıyor (kapalı alanda zikzak).
  - Yeni nokta için en az 40 m ve 15 sn gerekiyor; araçta her 3 sn'de nokta olmasın, 100 km
    ≈ 450 nokta.
  - 500 m'lik sıçrama beklemeden alınıyor; hızlıyken köşeler kaybolmasın.
  - Kıpırdamadan 10 dk geçince de bir nokta alınıyor; duraktaki süre görünsün.
  - Hayalet moddayken kayıt duruyor.
- **Duraklar:** ilk noktanın 150 m çevresinde en az 10 dk kalınan aralık.
  - Merkez, kalınan süreyle ağırlıklı ortalama. Hareketsizken konum akışı sustuğu için 3 saatlik
    oturuş tek bir noktadır; ağırlık olmadan yürürken geçilen noktalar merkezi kaydırıyordu.
  - Merkeze 50 m'den uzak kenar noktaları başlangıç ve bitişe sayılmıyor. Yoksa durak, oraya
    yürürken geçilen ilk noktadan başlıyordu.
  - Durak yerlerimden birindeyse (D111) "🏠 Ev" olarak görünüyor, değilse "📍 Durak".
  - Saniyede 70 m'den hızlı görünen sıçramalar (GPS hatası, uçak) mesafeye eklenmiyor ve
    çizgide kopuk görünüyor.
- **Ekran:** son 7 günün seçimi (Bugün, Dün, tarih), rota çizimi, özet ("1,4 km · 2 durak"),
  durak listesi ve "Geçmişi sil".
  - Çizim harita karosu olmadan yapılıyor (`RouteSketchPainter`, kuzey yukarıda). Çevrimdışı
    çalışıyor ve geçmişe bakmak bile ağa istek açmıyor.
  - Ekran okuyucu çizimi "Rota çizimi: 1,4 km · 2 durak" diye okuyor.
- **Silme:**
  - 7 günden eski günler açılışta ve gün dönünce siliniyor.
  - "Günün rotasını tut" kapatılınca, onaydan sonra hepsi siliniyor ("kapattım ama duruyor"
    olmasın). "Geçmişi sil" kaydı kapatmadan siliyor.
  - Hesap silinince de siliniyor (`DayHistoryNotifier.forget`). Önce bekleyen nokta yazılıyor;
    yoksa sağlayıcı kapanırken silinen günü geri yazabilirdi.
  - Çıkış yapınca silinmiyor; geçmiş hesaba bağlı, başka hesap göremez.
- **Veri dışa aktarma (D104) değişmedi:** o, sunucuda tuttuğumuz verinin kopyası. Bu geçmiş
  zaten yalnız telefonda.
- **Gizlilik politikası:** "Cihazdaki ayarlar" maddesine eklendi (TR/EN). Sürüm değişmedi,
  çünkü bize gelen bir veri yok.
- **Test:**
  - `test/state/day_history_test.dart` (10 test): kayıt kuralları, metin, 7 gün, duraklar;
    varsayılan kapalı; dakikada bir yazım ve hayalet modda durma; açılışta eski günlerin
    silinmesi; ekranda çizim, özet ve duraklar, Dün, sil, kapatma onayı.
  - Hesap silme testi telefondaki yerleri ve geçmişi de denetliyor.
  - Erişilebilirlik testine iki ekran eklendi.
  - Gerçek yazı tipiyle ekran görüntüleri: `21_bugun`, `22_yerlerim` (TR/EN, yatay, koyu).
    Bunlar ortak bir hatayı gösterdi: `formatDistance` 999,6 m'yi "1000 m" yazıyordu;
    artık "1,0 km" (bütün ekranlarda).

### D116 — Pil durumu (isteğe bağlı)
- **Ne:** GELISTIRME_PLANI §5.4. Ayarlar → **🔋 Pil durumumu paylaş**. Açıksa her konum
  yazımına `battery` (0–100) ve `charging` ekleniyor. Ayrı bir yazım yok: pil, konumla birlikte
  gidiyor (hareketsizken 10 dk'da bir).
- **Varsayılan kapalı** (§3.8, varsayılanlar gizlilikten yana). Benzer uygulamalarda çoğu zaman açık, ama pil
  seviyesi kişinin ne zaman evde olmadığını ya da telefonunun kapanacağını söyleyebilir.
  Kapatınca son konum pilsiz hemen yeniden yazılıyor; açınca hemen pilli. Kapalıyken pil hiç
  okunmuyor.
- **%5'e yuvarlanıyor** (`BatteryReading.round`): "telefonu ölmek üzere" demeye yeter, her
  dakika değişen ince bir değer gitmiyor.
- **Kim görüyor:** yalnız konum belgesini okuyabilenler, yani konumu tam görenler. Yalnız semt
  (D110) görenlere ve hayalet modda kimseye gitmiyor. Kişi bazında gizleme (plandaki madde)
  yapılmadı: "yalnız semt" zaten pili de gizliyor.
- **Görünüm:**
  - Arkadaş kartında her zaman: "🔋 %40" ya da "⚡ %85 · şarjda".
  - Arkadaş listesinde ve haritada yalnız %15 ve altında, şarjda değilken: listede
    "🔋 %10 · …", avatarda 🔋 rozeti.
  - Rozet önceliği: durum > düşük pil > yer (D111) > araçta (D101). Durum kişinin kendi
    seçimi; düşük pil ise "neden ulaşamıyorum" sorusunun cevabı olabilir.
  - Konum eskimiş olsa da rozet kalıyor: telefon kapandıysa son bilinen pil en anlamlı bilgi.
- **Eklenti:** `battery_plus` 7.1. Okuma 1 sn zaman aşımlı; okunamazsa (emülatörde -1, eklenti
  yok) pil yazılmıyor, konum yine gidiyor. Android'de izin gerekmiyor, iOS'ta gizlilik
  bildirimi eklentinin kendi dosyasında.
- **Kurallar:** `validBattery`: ikisi birlikte ya da hiç; seviye 0–100 tam sayı, `charging`
  mantıksal değer. Kural testleri 76, kapsam 1.712 ifade.
- **Demo verisi:** Ayşe %85 şarjda, Mehmet %40. Düşük pilli bir seed arkadaş yok: arkadaş
  listesi ve E2E metinleri değişmesin. Düşük pil birim testinde deneniyor.
- **Gizlilik:** politika TR/EN'e "Pil durumu" maddesi. Play Data safety'de "Tanılama"
  satırına not (Play pil ömrünü orada sayıyor). Politika sürümü değişmedi: özellik zaten
  kişinin açmasıyla başlıyor.
- **Test:** `test/state/battery_test.dart` (6): yuvarlama, belge alanları ve bozuk değer,
  eklenti kanalı (şarj/dolu = şarjda, -1 ve hata = yok), varsayılan kapalı / açınca ve
  kapatınca hemen, kartta "⚡ %85 · şarjda", listede ve haritada 🔋, ayarlar anahtarı.

### D117 — Navigasyonda sesli yönlendirme
- **Ne:** GELISTIRME_PLANI §5.13'ün ilk maddesi. Navigasyonun üst çubuğunda hoparlör düğmesi
  (🔇/🔊). Varsayılan kapalı; seçim hatırlanıyor (`navVoice`). Açılınca hemen sıradaki adım
  söyleniyor, kişi çalıştığını duyuyor.
- **Ne zaman ne söyleniyor (`VoiceGuide`):** her adım için en çok iki kez.
  - Adım sıraya girince uzaklığıyla: "350 metre sonra, Moda Caddesi'ne sağa dönün". Uzaklık
    100 m'ye kadar 10'un, 1 km'ye kadar 50'nin katına yuvarlanıyor, üstü "1,2 kilometre".
  - Adıma yaklaşınca yalnız talimat. Araçta 150 m kala (~10 sn), yürürken 30 m kala.
  - Varışta bir kez "Vardın."
  - En yeni talimat geçerli: söylenen önceki cümle kesiliyor.
  - Talimat metni rota servisinden (ORS uygulamanın dilinde); ses dili uygulama diliyle aynı
    (tr-TR / en-US).
- **Eklenti yok, küçük yerel kanal (`arkada/speech`):** `flutter_tts` Swift Package Manager
  desteklemiyor; iOS derlemesine CocoaPods'u getirecekti. Onun yerine:
  - Android `NavigationSpeech.kt`: telefonun `TextToSpeech` motoru, ilk cümlede açılıyor.
    Konuşurken müzik kısılıyor (`AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK`, kullanım "navigasyon
    yönlendirmesi"). Android 11+ motoru görebilsin diye manifeste `TTS_SERVICE` sorgusu.
  - iOS `AppDelegate.swift` içinde `NavigationSpeech`: `AVSpeechSynthesizer`, ses oturumu
    `.playback` + `.voicePrompt`, diğer sesler kısılıyor, bitince oturum bırakılıyor. Ayrı
    dosya değil: Xcode projesine dosya eklemek gerekmesin.
  - Motor ya da dil yoksa sessizce geçiyor; testlerde kanal yok, bir şey olmuyor.
- **Yan düzeltme: sıradaki adım.** Oturum "sıradaki adım"ı en yakın rota düğümüne göre
  buluyordu. İki düğüm arasında, geride kalan adım ("Kuzeye ilerleyin") yeniden sıradaki
  sanılıyordu; üst çubukta da yanlış talimat görünüyordu. Artık konumun rota üzerindeki
  izdüşümüne bakılıyor (`alongPolylineMeters`): rota boyunca 15 m'den ileride olan ilk adım.
- **Ekrandan çıkınca** konuşma kesiliyor (yalnız o ekranda konuşulduysa kanal çağrılıyor).
- **Test:**
  - `test/core/voice_guide_test.dart` (4): yürürken ve araçta eşikler, adım başına iki anons,
    varış bir kez, boş talimat, reset, uzaklık yuvarlama.
  - `test/widgets/voice_guidance_test.dart` (3): kapalı başlıyor; açınca "In 350 meters, …";
    yolun ortasında tekrar yok; 150 m kala talimat; kapatınca susuyor ve varışta da
    konuşmuyor; Türkçe "350 metre sonra" ve "Vardın."; kapanınca susuyor; kanal yokken hata
    yok.
- **Kalan (§5.13):** şerit/ok simgeleri, yeniden hesaplama sesi. Gerçek telefonda ses
  denenmedi (📱): Türkçe ses paketi çoğu Android'de kurulu, iOS'ta var.

### D118 — Durumlara "Ben de" yanıtı
- **Ne:** GELISTIRME_PLANI §5.17'nin "başka durumlara tepki" maddesi. Arkadaşın durumu
  "🙋 Müsaitim" değilse kartında "Geliyorum 👋" yerine "Ben de ☕" düğmesi var (durumun simgesiyle:
  "Ben de 📖", "Ben de 🏃"). Durum sahibi haritadaki durum şeridinde "☕ Ayşe: ben de!" görüyor;
  uygulama açıkken yenisi gelince kısa bildirim. "Geliyorum" ile aynı akış: geri alınabiliyor,
  o duruma bağlı (sahibi yeni durum koyunca sayılmıyor), durum kalkınca siliniyor.
- **Hangi duruma ne:** `StatusReply.kindFor`.
  - "🙋 Müsaitim" → yalnız "Geliyorum" (`kind: 'coming'`).
  - "🎧 Yalnız kalmak istiyorum" → yanıt yok. Yalnız kalmak isteyene tepki göndermek, durumun
    amacına ters.
  - Öbür hazır durumlar ve kendi metni → "Ben de" (`kind: 'metoo'`).
- **Ayrı koleksiyon yok:** aynı `statuses/{owner}/replies/{from}` belgesi, yalnız `kind`
  değişiyor. Kişi başına tek yanıt sürüyor; hesap silme, veri indirme ve yönetici betikleri
  değişmeden kapsıyor.
- **Kurallar:** `availableNow` yerine `replyFits(uid, kind)`: durum var ve süresi dolmamış;
  `coming` ise durum `available`, `metoo` ise durum `available` ya da `alone` değil. Başka tür
  kabul edilmiyor. Eski uygulama sürümleri yalnız `coming` yazıyor; o yol değişmedi.
- **Sahibinin tarafı:** `repliesToMeProvider` artık "Müsaitim"e değil, yanıt alabilen her
  durumuma bakıyor; o durumun zamanı ve türü tutmayan yanıtları saymıyor. Satır "Müsaitim"de
  "👋 Ayşe geliyor", öbür durumlarda durumun simgesiyle "☕ Ayşe: ben de!".
- **Türkçe:** "Ayşe de" yazmadık: "de/da" ünlü uyumuyla değişiyor ("Can da"); adlarda hata
  çıkardı. "Ayşe: ben de!" her adla doğru.
- **Test:** kural testi (1): kahve durumuna "Ben de" olur, "Geliyorum" olmaz; kendi metnine
  olur; yalnız kalmak isteyene, bitmiş ve eski duruma olmaz; başka alan olmaz. "Müsaitim"e
  "Ben de" olmaz. 77 kural testi, kapsam 1.723 ifade. Birim (1): tür eşlemesi, yazılan
  `kind`, türsüz eski belge "Geliyorum" sayılıyor. Ekran: Zeynep'in kartında "Me too 📖"
  gönderiliyor ve geri alınıyor, "Yalnız"a geçince düğme yok; kahve durumumda şerit ve
  bildirim "☕ Ayşe Yılmaz: me too!", türü uymayan yanıt sayılmıyor. Erişilebilirlik:
  "arkadaş kartı (Ben de)".
- **Kalan (§5.17):** anlık bildirim (FCM, §5.1), yalnız seçili arkadaşlara durum.

### D119 — Navigasyonda dönüş okları, kalan uzaklık, "Rota yeniden hesaplandı"
- **Ne:** GELISTIRME_PLANI §5.13'ün kalan "ok simgeleri, yeniden hesaplama sesi" maddesi.
  - Üst çubukta sıradaki adımın oku (↰ ↱, çatal, dönel kavşak, U dönüşü, varış bayrağı) ve
    kalan uzaklık kalın yazıyla: "**350 m** · Moda Caddesi'ne sağa dönün".
  - Adımlar listesinde sıra numarasının yerinde ok (bilinmeyen adımda numara kalıyor).
  - Ses açıksa ve rotadan çıkıldığı için yeni rota geldiyse "Rota yeniden hesaplandı." Yeni
    talimat da varsa aynı cümlede söyleniyor: ayrı söylense yeni talimat onu keserdi.
- **Ok nereden:** ORS adımının `type` alanı (0–13), OSRM'de `maneuver.type` + `modifier`.
  `Maneuver` enum'u, `RouteStep.maneuver` (varsayılan `unknown`, ok yok). Simgeler Material'ın
  yol simgeleri; trafik sağdan olduğu için dönel kavşak saat yönünün tersine, U dönüşü soldan.
- **Uzaklık rota boyunca:** `NavigationSnapshot.nextStepM` = adımın rota üzerindeki konumu −
  benim konumum (D117'deki `alongPolylineMeters`). Sesli uyarı da artık bu sayıyı kullanıyor;
  üst çubuk ve ses aynı uzaklığı söylüyor (eskiden kuş uçuşuydu).
- **Hangi yeniden hesaplama söyleniyor:** yalnız rotadan 60 m'den fazla sapınca yapılan
  (`NavigationSession.offRouteReroutes`). 2 dakikada bir yapılan sessiz yenileme ve hedef
  kayınca yapılan hesaplama söylenmiyor: kişi yoldan çıkmadı, haber vermek kafa karıştırır.
- **Test:** ayrıştırma (ORS 0–13, OSRM çatal/rampa/U dönüşü/döner kavşak), oturum (sapınca
  sayaç artıyor, süre dolunca artmıyor, adıma kalan metre), ekran (ok `turn_right`, "350 m ·
  …", 100 m ilerleyince "250 m · …", rotanın 150 m yanına çıkınca "Rerouting.").
- **Kalan (§5.13):** şerit bilgisi (ORS vermiyor; OSRM'in `lanes` alanı var ama varsayılan
  servis ORS).

### D120 — Yer kartında açılış saatleri
- **Ne:** GELISTIRME_PLANI §5.16'nın "açık/kapalı saatleri" maddesi. Kafe, dükkân, park gibi
  yerlerin kartında uzaklığın altında bir satır:
  - "🟢 Açık · kapanış 23:00", kapanışa bir saatten az kala "🟠 Yakında kapanıyor · 23:00".
  - "🔴 Kapalı · açılış 08:00" (başka gündeyse "Sal 08:00"), "🟢 7/24 açık", "🔴 Kapalı".
  - Satır dakikada bir yenileniyor.
- **Nereden:** OSM'in `opening_hours` etiketi. Photon bu etiketi döndürmüyor (gerçek yanıtla
  bakıldı). Kart açılınca yalnız o yer için Overpass API'ye soruluyor:
  `[out:json][timeout:5];node(<id>);out tags;`. Anahtar gerekmiyor.
- **Gizlilik:** Overpass'a giden tek şey yerin OSM kimliği. Kullanıcının konumu, araması ya da
  kimliği gitmiyor; Overpass yalnız IP adresini görüyor. Gizlilik politikası (TR/EN) ve Play
  veri güvenliği notu güncellendi. Politika ve rıza sürümü değişmedi: kişisel veri gitmiyor;
  IP'yi harita karoları için OpenFreeMap de görüyor ve o da rıza metninde ayrıca sayılmıyor.
- **Hangi yerlerde soruluyor:** Photon sonucunda `osm_key` `amenity`, `shop`, `leisure`,
  `tourism`, `craft`, `office` ya da `healthcare` ise `Place.osmRef` (`N123`, `W456`) tutuluyor.
  Adres, sokak ve semt sonuçlarında tutulmuyor, Overpass'a da sorulmuyor. ORS yedeğinden gelen
  sonuçlarda yok.
- **Ayrıştırıcı (`OpeningHours`):** sık kullanılan alt küme. Desteklenenler:
  - `24/7`; `;` ve günden önce gelen `,` ile ayrılmış kurallar.
  - Gün listeleri (`Mo-Fr`, `Sa,Su`, haftayı saran `Fr-Mo`) ve öğle aralı saatler.
  - Gece yarısını aşan saatler (`18:00-02:00`, Pazar gecesinden Pazartesiye de), `off`/`closed`.
  - Sonraki kural öncekinin günlerini eziyor (OSM kuralı). Tatil (`PH`, `SH`) öğeleri yok
    sayılıyor.
  - Ay, hafta, gün doğumu, `+`, açıklama gibi desteklenmeyen bir şey görünce satır hiç
    çıkmıyor: yanlış "açık" yazmak, hiç yazmamaktan kötü.
- **Hata ve hız:** 6 sn zaman aşımı; hata, yavaş yanıt ya da etiket yoksa satır yok, kart
  bekletilmiyor. Başarılı yanıtlar uygulama açıkken saklanıyor (en çok 100 yer). Hatalar
  saklanmıyor: kart yeniden açılınca tekrar deneniyor.
- **Demo modu:** demo yerleri 08:00–23:00 açık (`DemoOpeningHours`), sunucuya gidilmiyor.
- **Test:** ayrıştırıcı (her gün, 7/24, gece yarısı, Pazar→Pazartesi, öğle arası, kapalı gün,
  ezen kural, virgüllü kural, haftayı saran aralık, desteklenmeyen 10 biçim). Overpass: sorgu
  yalnız kimlik içeriyor, yanıt saklanıyor, hata saklanmıyor. Photon: kimlik yalnız dükkân/kafe
  gibi yerlerde. Ekran: "🟢 Open 24/7", "🔴 Closed", tanınmayan biçimde ve adreste satır yok.
  Erişilebilirlik taramasında yer kartı saat satırıyla.
- **Gerçek Overpass denenmedi:** bu geliştirme ortamından bağlantı kesiliyordu. Yanıt biçimi
  Overpass belgelerindeki JSON çıktısı; hata olursa satır çıkmıyor, başka bir şey bozulmuyor.
- **Kalan (§5.16):** kategoriye göre haritada çoklu iğne.

### D121 — Arama sonuçlarının hepsi haritada
- **Ne:** GELISTIRME_PLANI §5.16'nın son maddesi ("kategoriye göre haritada çoklu iğne").
  - Yer aramasında iki ya da daha çok sonuç varsa listenin üstünde "12 sonucun hepsini
    haritada göster" düğmesi. Kategori kısayolunda da ("☕ Kafe"), yazılı aramada da
    ("mcdonalds") çalışıyor.
  - Dokununca harita sonuçların hepsini küçük iğnelerle gösteriyor (adları altında, sığmazsa
    yalnız iğne). Kamera hepsini içine alıyor.
  - Üstte şerit: "☕ Haritada 12 yer · Temizle"; dokununca iğneler kalkıyor.
  - Bir iğneye dokununca o yerin kartı açılıyor: açılış saati, yol tarifi, buluşma. Kart
    kapanınca iğneler duruyor; başka yerlere de bakılabiliyor.
  - Yeni bir arama öncekinin iğnelerini kaldırıyor.
- **Neden ayrı katman:** seçilen yerin büyük iğnesi (`place-layer`) tek yer için. Sonuçlar
  ayrı kaynakta (`places`), seçilen iğnenin altında, daha küçük (0,55). Simge buluşma iğnesiyle
  aynı, yeni görsel yok.
- **Dokunma:** özellik kimliği listedeki sıra (`placeIndex`). `onFeatureTapped` ve Hybrid
  Composition için `hitTest` (queryRenderedFeatures) yedeği ikisi de bakıyor. İkisi aynı
  dokunuşta gelirse 800 ms içinde ikinci açılmıyor (buluşma iğnesindeki gibi).
- **Tema değişince** (stil yeniden yükleniyor) iğneler eşitlemede yeniden yazılıyor.
- **Sonuç tipi:** arama ekranı ya tek `Place` ya da `PlaceResults` (yerler + kategori) döndürüyor.
- **Test:** arama ekranında düğme yalnız sonuç varken; kategoriyle dönüyor. Haritada iğneler
  sırasıyla yazılıyor, kamera hareket ediyor, şerit "☕ 3 places on the map · Clear". 2.
  iğneye dokununca "Kafe B" kartı; kart kapanınca iğneler duruyor; stil yeniden yüklenince
  geri geliyor; şeride dokununca temizleniyor.

### D122 — Buluşma sohbeti
- **Ne:** GELISTIRME_PLANI §5.7'nin ilk adımı, buluşma sohbeti.
  - Buluşma ekranında "Sohbet" düğmesi; okunmamış mesaj sayısı rozetle ("Sohbet · 2 yeni").
    Okundu bilgisi yalnız cihazda (`chatSeen.<uid>.<buluşma>`), hesap silinince temizleniyor.
  - Dört hazır mesaj ("Yoldayım 🚶", "Biraz gecikeceğim ⏰", "Vardım 📍", "Tamam 👍") ve en
    çok 500 karakterlik metin.
  - Kendi mesajına uzun basınca sil; başkasınınkine uzun basınca şikâyet (D43 akışı,
    mesaj metni «…» içinde nota ekleniyor, not yine en çok 500).
  - Reddedenler ve bitmiş buluşmada sohbet salt okunur ("Bu buluşma bitti" notu).
  - Engellenen kişinin mesajları gösterilmiyor.
- **Veri:** `meetups/{id}/messages/{mid}` = `{from, name, text, createdAt, expireAt}`.
  - Okuma: yalnız davetliler (sahip de davetliler listesinde).
  - Yazma: kendi adına, ad ≤ 60, metin 1–500, `createdAt` sunucu saati, davetli ve
    reddetmemiş, buluşma etkin ve süresi dolmamış. Güncelleme yok.
  - Silme: gönderen ya da buluşma sahibi.
  - Son 200 mesaj okunuyor (Spark okuma kotası).
- **TTL:** plandaki 7 gün yerine buluşmanın kendisiyle aynı, bittikten 1 gün sonra
  (`expireAt`, `messages` koleksiyon grubu için TTL alanı). Buluşma silinince Firestore alt
  koleksiyonu silmediği için mesajlar daha uzun yaşamasın diye.
- **Hesap silme:** sahibi olduğun buluşmaların bütün mesajları buluşmadan önce siliniyor;
  davetli olduğun buluşmalarda yalnız kendi mesajların. Yönetici betiği (`user-data.mjs`) ve
  `check_deleted.mjs` koleksiyon grubunda da bakıyor.
- **Verilerimi indir:** her buluşma için yalnız kendi yazdığın mesajlar; biçim
  `arkada-export-4`. Başkalarının mesajları onların verisi.
- **Gizlilik metni:** §2 (ne toplanıyor), §4 (kim görür), §6 (saklama), §7 (indirme). Play
  veri güvenliği: "Uygulama içi diğer mesajlar" satırı. Politika sürümü değişmedi: yeni bir
  izin ya da kişiye bağlı yeni bir dış hizmet yok, veri yalnız kullanıcı yazınca oluşuyor;
  metin değişikliği uygulamada gösteriliyor.
- **Anlık bildirim yok:** Spark'ta Cloud Functions yok (§3). Uygulama açıkken rozet ve sohbet
  ekranı canlı.
- **Demo:** `m_kahve` buluşmasında Ayşe ve Mehmet'in iki mesajı (seed JSON, emulator seed'i).
- **Test:** 4 kural testi (okuma/yazma/silme, anonim dahil; 81 test, 1.829 ifade tam
  kapsam), yönetici betiği testi (3 mesajdan 2'si siliniyor), sohbet ekranı (4: gönderme,
  hazır mesaj, silme, şikâyet, okunmamış rozet, salt okunur), veri indirme, hesap silme,
  erişilebilirlik taraması.
- **Kalan (§5.7):** konum kartı, birebir sohbet.

### D123 — Üst üste binen avatarlar tek avatarda toplanıyor
- **Ne:** GELISTIRME_PLANI §4.6 "Kümeleme".
  - Ekranda merkezleri 28 dp'den yakın arkadaş avatarları tek avatarda toplanıyor: önderin
    avatarı, sol altta koyu dairede "+2" (arkada kalan kişi sayısı, en çok "+99").
  - Kümeye dokununca kamera, herkesi ayıracak kadar yaklaşıyor (en yakın ikili arasında 1,2
    eşik). Küme ekranın %60'ına sığacak kadar, en çok zoom 18'e kadar; en az bir zoom adımı.
  - Zoom 18'de de tek avatarın içinde kalıyorlarsa (aynı masa, ~12 m) kamera oynamıyor:
    "Burada 3 arkadaş" listesi açılıyor (avatar, ad, durum); seçilenin kartı geliyor.
  - Kendi avatarım hiç kümeye girmiyor, hep en üstte.
- **Neden MapLibre'nin kendi kümelemesi değil:** GeoJSON kaynağındaki `cluster` seçeneği
  kümeyi sayı balonu olarak verir, kimin olduğunu göstermez; önderin avatarını, durum
  rozetini, "yalnız semt" dairesini ve kayma animasyonunu (D107) korumak için hesap Dart'ta.
  Ekran uzayında: MapLibre dünyası zoom 0'da 512 dp, her adımda iki katı.
- **Önder:** konumu taze olan önce, sonra ada göre. Aynı küme her güncellemede aynı kişinin
  avatarıyla görünüyor, yer değiştirip zıplamıyor. Küme geçişli değil: önderden uzak olan
  kendi kümesini kuruyor (zincirleme büyüyen küme yok).
- **Ne zaman hesaplanıyor:** stil yüklenince ve her kamera duruşunda (`onCameraIdle`).
  Parmakla yakınlaşırken avatarlar ancak kamera durunca ayrılıyor; her karede hesap pil
  yerdi. Konum güncellemesinde ve kayma sırasında hedef konumlara göre (kayarken küme
  değişip titremesin).
- **Gizleme:** kümedeki öbür kişiler GeoJSON'da kalıyor, `hide` özelliği alıyor; avatar
  katmanının süzgeci (`['!', ['has', 'hide']]`) onları çizmiyor. Böylece "yalnız semt"
  dairesi (D110) yine çiziliyor, kayma kaldığı yerden sürüyor.
- **Görsel:** "+N"li avatar ayrı görsel (`avatar-…-more2`); Android'de yerel çizim
  (`AvatarPainter.kt`, `more`), iOS ve testlerde Dart (aynı ölçüler). Koyu daire
  `#5B4B63` üstünde beyaz yazı ~8:1.
- **Uçtan uca test:** demo botları dolaştığı için Ayşe o an başka biriyle toplanmış olabilir;
  "avatara dokun" adımı önce kümede mi diye bakıyor, öyleyse kamerayı ona yaklaştırıyor.
- **Test:** saf hesap (7: izdüşüm, küme, geçişsizlik, genişleme zoom'u, aynı yer, en az bir
  adım), "+N" görselinin pikseli, haritada akış (zoom 14,5'te üçü bir arada; dokununca
  `newLatLngZoom`; 17'de biri ayrılıyor; ikinci dokunuşta liste, Mehmet seçilince kartı;
  19,5'te hepsi ayrı), erişilebilirlik taramasında liste.

### D124 — Arkadaş çemberleri, yalnız telefonda
- **Ne:** GELISTIRME_PLANI §5.8'in sunucusuz ilk adımı.
  - Ayarlar → **Çemberlerim**: "Aile", "Okul" gibi en çok 10 çember; ad (en çok 30 karakter)
    ve 8 simgeden biri (👪 🎓 💼 ⚽ 🎉 🏠 ❤️ ⭐; eski Android'de kutu çıkmasın diye birleşik
    emoji yok). Çemberin ekranında arkadaşlar işaretlenerek üye yapılıyor; ad düzenleme, silme.
  - **Toplu paylaşım:** "Konumumu bu çemberle paylaş" anahtarı, üyelerin her biri için var olan
    `shareLocation`'ı değiştiriyor ("2 kişiden 2 kişi seni görüyor"). Çemberde olmayana
    dokunulmuyor; hayalet modda "şu an kimse seni görmüyor" yazıyor.
  - **Süzgeç:** arkadaş listesinin üstünde çember çipleri ("Herkes", "👪 Aile", "Çemberleri
    düzenle"). Seçilen çember listeyi ve haritayı süzüyor; haritada "👪 Haritada yalnız Aile"
    şeridi, dokununca herkes. Kendi avatarım her zaman görünüyor.
- **Neden yalnız telefonda:** plandaki ortak çember (`circles/{id}`, üyelik onayı) yeni bir
  koleksiyon, kurallar ve onay akışı demek; kişiye özel bir süzgeç ve toplu anahtar için
  gerekmiyor. Konum paylaşımının tek kaynağı yine kişi bazlı `shareLocation` (D71'deki "kimler
  görüyor" listesi ve uyarıları aynen geçerli); kurallar değişmedi. Arkadaşlar hangi çemberde
  olduklarını görmüyor (yer adları gibi, D111).
- **Saklama:** `circles.<uid>` (hesap başına) JSON; bozuk kayıt boş liste. Hesap silinince
  telefondan da siliniyor. Sunucuda olmadığı için "Verilerimi indir"de yok (yerler gibi).
  Arkadaşlıktan çıkan biri kayıtta kalabiliyor ama hiçbir ekranda görünmüyor (sayılar yalnız
  hâlâ arkadaş olanları sayıyor).
- **Seçili çember** uygulama yeniden açılınca sıfırlanıyor: "arkadaşlarım nerede"
  şaşkınlığı olmasın. Seçili çember silinirse süzgeç kalkıyor.
- **Gizlilik metni:** §2 "Cihazdaki ayarlar"a çemberler eklendi; politika sürümü değişmedi
  (sunucuya yeni veri gitmiyor).
- **Test:** kayıt biçimi ve bozuk kayıt; ad kırpma, boş ad, 10 sınırı, silinen çemberin
  süzgeci, hesap silmede temizlik; ekranda oluşturma → üye → toplu paylaşım (yalnız üyelerin
  `shareLocation`'ı değişiyor) → yeniden adlandırma → silme, sunucuda çember adı yok; arkadaş
  listesinde çip ve haritada süzgeç + şerit; erişilebilirlik taramasında üç ekran.
- **Kalan (§5.8):** ortak çember (herkesin gördüğü, onaylı üyelik), çember sohbeti.

### D125 — Yer iğnesi kare, buluşma iğnesi damla
- **Ne:** GELISTIRME_PLANI §4.6 ve §6 "Renk körlüğü". Arama sonuçlarının iğneleri (D121) ve
  seçilen yerin iğnesi buluşma iğnesiyle aynıydı (pembe damla 📍); biri haritada "buluşma mı,
  aradığım yer mi" ayıramıyordu.
  - Yer iğnesi artık koyu mor (`#4E3F8F`, krem zeminde ~8:1) çerçeveli açık lavanta yuvarlak
    kare, altında küçük uç, içinde yerin simgesi (☕ 🍔 🌳 🚇…; bilinmiyorsa 📍). Buluşma
    iğnesi pembe damla olarak kaldı (CI'ın piksel denetimi onun rengine bakıyor).
  - Şekil + simge + renk üçü birden farklı: renk ayırt edemeyen biri de şekilden anlıyor.
  - Navigasyonda hedef bir yerse aynı kare iğne.
- **Görsel:** simge başına bir görsel (`place-pin-2615` gibi, simgenin kod noktalarıyla);
  gerektiğinde bir kez ekleniyor, stil yeniden yüklenince yeniden. Android'de yerel çizim
  (`AvatarPainter.placePin`), iOS ve testlerde Dart (aynı ölçüler).
- **Ev / iş / "ben":** ev ve iş haritada gösterilmiyor (D111, yalnız telefonda, etiket);
  kendi avatarım vurgu renkli halkayla ve hep en üstte. Plandaki "ben: ok" (yön oku) ayrı
  bir iş olarak kaldı.
- **Test:** görselin pikselleri (gövde lavanta, dışta 3 px mor çerçeve, üstü boş, pembe
  yok); haritada sonuçların hepsi kafe simgeli kare iğne.

### D126 — Hareket ederken kendi konumumda yön oku
- **Ne:** GELISTIRME_PLANI §4.6'daki "ben: ok". GPS hızı 0,7 m/sn'nin (yavaş yürüyüş)
  üstündeyken kendi avatarımın sivri ucunda, gidilen yöne bakan küçük bir ok; dururken yok.
  - Ok vurgu renginde (D106), beyaz çerçeveli; harita döndükçe ve eğildikçe onunla döner
    (`icon-rotation-alignment: map`). Avatarların üstünde çiziliyor, ucu her yönde görünür.
  - Ayrı katman (`me-heading-layer`), aynı kişi kaynağı; yalnız `heading` özelliği olan
    özellik (benimki) çiziliyor. Kayma animasyonu (D107) okla birlikte sürüyor.
- **Neden yalnız ben:** arkadaşın yönü zaten konum belgesinde var ama haritada okla
  göstermek "nereye gidiyor"u büyütür; plan yalnız "ben" diyor. Yalnız semt paylaşan
  arkadaşta zaten yön yok.
- **Neden 0,7 m/sn:** dururken GPS yönü rastgele döner; telefonun pusulası (manyetometre)
  kullanılmıyor (ek eklenti ve pil). Navigasyon ekranı kendi kamera yönünü kullanmaya devam ediyor.
- **Eşitleme:** harita yalnız konum değişince eşitleniyordu; durunca konum aynı kalabildiği
  için okun görünürlüğü ve derece cinsinden yönü de dinleniyor.
- **Görsel:** renk başına bir görsel (`heading-arrow-<renk>`); Android'de yerel çizim
  (`AvatarPainter.arrow`), iOS ve testlerde Dart.
- **Test:** görselin pikselleri (gövde vurgu renginde, uçta beyaz çerçeve, kuyruk çentiği
  boş); haritada yürürken 90°, −10° → 350°, durunca ok yok, arkadaşlarda hiç yok; katman
  süzgeci ve dönme hizası.

### D127 — Buluşma sohbetinde konum kartı
- **Ne:** GELISTIRME_PLANI §5.7'de kalan "konum kartı".
  - Sohbetin yazma satırında 📍 düğmesi: "Tam konumun bu buluşmadaki herkese gönderilsin mi?
    Buluşmayla birlikte silinir." onayından sonra o anki konum "📍 Konumum" mesajı olarak
    gidiyor (onay beklerken yürüdüysen en son konum).
  - Gelen kartta "400 m kuzeyde" ve **Yol tarifi** (yer navigasyonu, D52); ekran okuyucuda
    çift dokunma yol tarifini açıyor. Kendi kartımda uzaklık yok.
  - Hayalet modda gönderilmiyor ("kapat" uyarısı), konum bilinmiyorsa da.
- **Neden onay:** davetliler birbirinin arkadaşı olmayabilir; bazı arkadaşlarla yalnız semt
  (D110) paylaşan biri tek dokunuşla tam konumunu yaymasın. Kalıcı bir paylaşım değil: tek
  mesaj, buluşmayla birlikte (bittikten 1 gün sonra) TTL ile siliniyor, gönderen silebilir.
- **Veri:** mesaja isteğe bağlı `lat`, `lng` (5 ondalık, ~1 m). Kurallar: ikisi birden ve
  geçerli aralıkta (`validLatLng`), tek başına biri ya da metin olarak gelirse ret. "Verilerimi
  indir"de kendi mesajlarımla birlikte geliyor; hesap silmede mesajlarla siliniyor.
- **Gizlilik metni:** §2 (sohbet maddesi) ve §4 (kim görür: davetliler, arkadaş olmasalar da);
  Play veri güvenliği "Kesin konum" satırına not. Politika sürümü değişmedi: kullanıcının
  her seferinde onayladığı, var olan sohbet verisi içinde.
- **Test:** 1 yeni kural testi ve alan denetimleri (82 test, 1.846 ifade tam kapsam); ekranda
  konum yokken ve hayalet modda gitmiyor, vazgeçince gitmiyor, onaylayınca enlem/boylamla
  gidiyor; gelen kartta "400 m north" ve yol tarifi doğru noktaya.

### D128 — Yaylı alt pencereler, dokununca zıplayan avatar
- **Ne:** GELISTIRME_PLANI §4.7'deki iki "zıplayan his" maddesi.
  - Bütün alt pencereler (arkadaş kartı, yer kartı, buluşma, davet, küme listesi, rota
    seçenekleri…) yay eğrisiyle açılıyor: 420 ms, hedefi ~%3 geçip yerine oturuyor. Kapanış
    Material'ın varsayılanı. Ortak `sheetMotion(context)` (lib/theme/motion.dart); 12 çağrı
    yerinde aynı stil.
  - Haritada avatara dokununca avatar 450 ms'de ~%14 büyüyüp hafifçe (~%5) çöküyor, sonra
    eski boyuna dönüyor. Kümede saklı biri için önder zıplıyor; aynı dokunuşun iki olayı
    (onFeatureTapped + onMapClick) zıplamayı baştan başlatmıyor.
- **Nasıl (avatar):** kişi katmanının boyu `0.75 × ('s' ?? 1)`; zıplama karesinde yalnız o
  kişinin özelliğine 's' yazılıyor. Kayma (D107) ile aynı kare döngüsü ve aynı ~25 kare/sn
  sınırı; ikisi aynı anda sürerse tek GeoJSON gönderiliyor, son kare her zaman gidiyor.
  `setLayerProperties` seçilmedi: maplibre_gl verilmeyen özellikleri de boş gönderip
  katmanın simge/yazı ayarlarını sıfırlıyor.
- **Yay eğrisi:** sönümlü yayın basamak yanıtı (ζ = 0,75, ω = 7); hedefe sürenin ~%52'sinde
  varıyor, ~%3 geçiyor. Daha çok sekme alt pencerenin altında boşluk açıyor (pencere
  yüksekliğiyle orantılı); %3 ≈ 300 dp'lik pencerede 9 dp, ~80 ms.
- **Hareket azaltma:** sistemde "animasyonları kaldır" açıksa pencereler animasyonsuz açılıyor
  (`AnimationStyle.noAnimation`), avatar zıplamıyor (D107, D108 ile aynı ilke).
- **Test:** eğri (0→1, ~%3 sekme, sonda oturmuş), zıplama eğrisi, alt pencerenin bir an
  yerinin üstüne çıkıp oturması, hareket azaltmada doğrudan açılması; avatarın zıplayıp eski
  boyuna dönmesi, kaymayla birlikte bitmesi, hareket azaltmada zıplamaması ve ana haritada
  dokununca zıplayıp kartın açılması.

### D129 — Harita temaları 5–10 ve mevsimsel tema
- **Ne:** GELISTIRME_PLANI §4.5 tablosunun kalan altı teması: Okyanus, Orman, Gün batımı,
  Neon, Retro atlas, Kış. Zemin, su, park, bina, yol ve etiket renkleri tablodan; ara renkler
  (arazi kullanımı, yol kenarı, hale, mekân adı…) temanın karakterine göre seçildi.
  Görünüm'deki kartlar ve önizlemeler kendiliğinden geldi (seçici `MapThemeId.values`).
- **Dokunuşlar:**
  - Neon koyu tema: ana yol ve otoyolun altında kendi renginde geniş, bulanık bir parıltı
    (`road-glow`, bütün yol katmanlarının altında). Gece gibi otomatik gece onu değiştirmiyor,
    harita denetimleri koyu (D88).
  - Retro atlas: kahverengi yol kenarı. Serif yazı tipi OpenFreeMap'te yok (404), kâğıt
    dokusu sprite istiyor: ikisi ertelendi.
  - Kış: karlı (beyaza yakın, mavimsi) parklar.
- **Mevsimsel tema** (Ayarlar → Görünüm, varsayılan kapalı): açıksa kış aylarında gündüz
  teması Kış. Kış ayları kuzey yarıkürede Aralık–Şubat, güneyde Haziran–Ağustos (güneş
  hesabındaki yaklaşık konumdan, D87). Otomatik gece de açıksa kış gecesi Gece. Seçili tema
  koyuysa (Gece, Neon) ya da Yüksek kontrastsa değişmiyor. Ay değişimini kaçırmamak için en
  geç 6 saatte bir yeniden bakılıyor.
- **İğne rengi:** tablodaki temaya özel iğne renkleri uygulanmadı. Buluşma iğnesinin koyu
  çerçevesi (D91) her zeminde ≥ 3:1 sağlıyor; iğnenin her temada aynı kalması tanınmasını
  kolaylaştırıyor.
- **Görsel kontrol:** `tool/map_preview` ile altı tema gerçek OpenFreeMap karolarında
  (Kadıköy) çizilip bakıldı.
- **Test:** her temada stilin geçerliliği ve etiket kontrastı ≥ 4,5:1 (var olan döngü yeni
  temaları da kapsıyor), Neon parıltısının yeri ve rengi, Atlas'ın kahverengi kenarı, Kış'ın
  karlı parkı; mevsimsel tema kışın/yazın, güney yarıkürede, otomatik geceyle birlikte;
  Neon'un hiç değişmemesi; Görünüm'de yeni kartlar ve anahtar.

### D130 — Birebir sohbet
- **Ne:** GELISTIRME_PLANI §5.7'nin son adımı: iki arkadaşın kendi aralarında yazışması.
  - Arkadaş kartında "Mesaj" düğmesi (okunmamışsa "Mesaj · yeni" ve rozet); Arkadaşlar
    listesinde kişinin altında "💬 Yeni mesaj"; ana ekrandaki arkadaşlar rozeti okunmamış
    mesajı olan arkadaş sayısını da topluyor.
  - Sohbet ekranı buluşma sohbetiyle aynı parçalardan (`features/chat/chat_widgets.dart`:
    mesaj listesi, balon, yazma alanı, konum onayı, silme onayı); buluşma sohbeti de bunlara
    taşındı, davranışı değişmedi.
  - Hazır mesajlar: "Neredesin? 👀", "Yoldayım 🚶", "Vardım 📍", "Tamam 👍".
  - Konum kartı (D127) aynı onayla, onayda kişinin adı geçiyor.
  - Kendi mesajına uzun basınca sil; karşı tarafınkine uzun basınca şikâyet (D43).
  - Arkadaşlık biterse (silme, engelleme) yazma alanı kalkıyor: "Artık arkadaş değilsiniz".
- **Veri:**
  - `chats/{a~b}/messages/{mid}` = `{from, to, name, text, createdAt, expireAt[, lat, lng]}`.
    Sohbet kimliği iki uid'nin küçükten büyüğe `~` ile birleşimi; kurallar kimliği ayırıp
    sıralı olduğunu ve benim içinde olduğumu denetliyor.
  - Okuma: yalnız iki taraf ve yalnız arkadaşken. Arkadaşlık bitince gönderen kendi
    mesajlarını hâlâ okuyup silebiliyor (hesap silme, veri indirme için).
  - Yazma: arkadaşken, kendi adına, `to` sohbetin öbür ucu, ad ≤ 60, metin 1–500,
    `createdAt` sunucu saati, `expireAt` en çok 8 gün sonrası; konum çift olarak ve geçerli
    aralıkta. Güncelleme yok, silme yalnız gönderen.
  - **Dizin:** `users/{uid}/threads/{peer}` = `{at, from, expireAt}`; her gönderimde mesajla
    aynı toplu yazımda iki tarafa. Okunmamış rozeti için arkadaş başına bir sohbeti dinlemek
    yerine tek koleksiyon dinleniyor (Spark okuma kotası). Yalnız sahibi okur; iki taraf
    da yazar/siler, ama yalnız arkadaşken ve `from` kendisi, `at` sunucu saati.
  - Son 200 mesaj okunuyor.
- **TTL 7 gün** (plandaki gibi): `messages` koleksiyon grubunun TTL alanı zaten vardı,
  `threads` için eklendi. Kural `expireAt`'ı 8 güne kadar kabul ediyor (saat farkı payı).
- **Okundu bilgisi** yalnız cihazda (buluşma sohbetinin anahtarıyla, `dm~<uid>`); hesap
  silinince temizleniyor.
- **Hesap silme:** kendi mesajların (dizinden bulunan her sohbette) ve iki taraftaki dizin
  belgeleri siliniyor. Karşı tarafın sana yazdıkları onun verisi; arkadaşlık bittiği için
  artık kimse okuyamıyor ve 7 günde siliniyor. Yönetici betiği (`user-data.mjs`) ve
  `check_deleted.mjs` mesajlara ve dizine de bakıyor.
- **Verilerimi indir:** biçim `arkada-export-5`; birebir sohbetlere yazdığın mesajlar
  (kime yazıldığıyla) ve kendi dizinin.
- **Gizlilik metni:** §2, §4, §6, §7 ve Play "Uygulama içi diğer mesajlar" / "Kesin konum"
  satırları. Rıza sürümü değişmedi (4): D122 ile aynı gerekçe, veri yalnız kullanıcı
  yazınca oluşuyor, yeni bir izin ya da dış hizmet yok.
- **Anlık bildirim yok:** Spark'ta Cloud Functions yok (§3). Uygulama açıkken rozetler canlı.
- **Demo:** Ayşe ile demo kullanıcı arasında iki mesaj (son mesaj demo'dan, rozet yok).
- **Test:** 4 kural testi (okuma, yazma, silme, dizin; arkadaş olmayan, yanlış kimlik,
  anonim; 86 test, 2.062 ifade tam kapsam), yönetici betiği testi, ekran testleri (listede
  "yeni mesaj", karttan sohbete, gönderme ve iki tarafın dizini, okundu, hazır mesaj, silme,
  şikâyet, arkadaşlık bitince kapanma, konum kartı, ana ekran rozet sayısı), veri indirme,
  hesap silme, erişilebilirlik taraması.
- **Kalan (§5.7):** anlık bildirim (Blaze ve Cloud Functions gerekir).

### D131 — Pil tasarrufu rehberi (arka planda paylaşım kesilmesin)
- **Ne:** GELISTIRME_PLANI §5.12'nin "pil iyileştirme muafiyeti" maddesi. Ayarlar'da
  "Arka planda paylaş"ın altında, yalnız Android'de ve yalnız gerektiğinde bir satır:
  "Pil tasarrufu paylaşımı kesebilir". Dokununca adımlar:
  1. Genel yol: Uygulama bilgisi → Pil → Kısıtlanmamış.
  2. Telefonun üreticisine özel yol (Xiaomi/Redmi/POCO, Samsung, Huawei/Honor,
     OPPO/realme/OnePlus, vivo; yollar dontkillmyapp.com'dakilere göre, menü adları sürüme
     göre biraz değişebilir). Bilinmeyen üreticide bu adım yok.
  3. "Son uygulamalardan kaydırıp kapatma: paylaşım durur" (BLOCKERS §4).
  - "Ayarları aç" uygulama bilgisi sayfasını açar (açılmazsa pil iyileştirme listesi).
    Uygulamaya dönülünce durum yeniden okunur; kısıtlama kalktıysa satır kaybolur.
- **Ne zaman görünür:** arka planda paylaşım açık, hayalet mod kapalı ve Android uygulamayı
  pil iyileştirmesinde tutuyor (`isIgnoringBatteryOptimizations` false) ya da "Kısıtlanmış"
  yapılmış (`isBackgroundRestricted`, Android 9+). Kısıtlanmışsa simge kırmızı ve "paylaşım
  durur" yazar. iOS'ta hiç görünmez.
- **Neden muafiyet doğrudan istenmiyor:** `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` izni ve
  sistemin "izin ver" penceresi Play'de yalnız belirli uygulama türlerine açık; reddedilme
  riski var. Kullanıcı ayarı kendisi değiştiriyor.
- **Neden ilk kurulumda gösterilmiyor:** izin akışı zaten üç adım (konum, her zaman,
  bildirim). Satır yalnız Ayarlar'da; ana ekranda şerit yok (çoğu telefonda varsayılan durum
  "iyileştirilmiş", herkese sürekli uyarı olurdu).
- **Yerel kanal:** `arkada/battery` (MainActivity; eklenti yok).
- **Kalan (§5.12):** uygulama kaydırılıp kapatılınca paylaşım (ayrı motor ya da WorkManager),
  iOS önemli konum değişikliği.
- **Test:** üretici eşlemesi, kanal (Android, kanal yok, iOS), Ayarlar'da satır ve adımlar
  (Xiaomi; bilinmeyen üretici), ayarı açıp dönünce kaybolması, "Kısıtlanmış" metni, arka plan
  kapalı / hayalet mod / kısıtlama yokken satırın olmaması, erişilebilirlik taraması; Android
  E2E'de kanalın emülatörde yanıt vermesi.

### D132 — Hareket eden arkadaşın dibinde nabız dalgası
- **Ne:** GELISTIRME_PLANI §4.6'nın son maddesi. Yürüyen ya da araçtaki arkadaşın (konum
  taze, D96'daki hız eşikleri) konumu her güncellendiğinde avatarın sivri ucunda, kişinin
  renginde bir halka 1,2 sn'de 8 dp'den 30 dp'ye genişleyip söner (saydamlık 0,6 → 0).
  Halka yere yatık (`circle-pitch-alignment: map`), avatarların altında.
- **Neden sürekli değil, güncellemede:** sürekli nabız, biri yürüdüğü sürece haritayı her
  karede yeniden çizdirirdi (pil, §7.3). Hareketli arkadaş ~15 sn'de bir güncellendiği için
  dalga "az önce hareket etti" anlamını da taşıyor.
- **Kimde yok:** kendi avatarımda (yön oku var, D126), yalnız semt paylaşanda (hücre
  değişimini vurgulamasın, D110), kümede saklananda (D123), duranlarda ve "animasyonları
  kaldır" açıkken.
- **Nasıl:** kayma (D107) ve zıplamayla (D128) aynı kare döngüsü ve aynı ~25 kare/sn sınırı;
  özellikler (`pr` yarıçap, `po` saydamlık, `pc` renk) aynı GeoJSON'da, ayrı bir daire
  katmanı (`people-pulse-layer`) çiziyor. Son karede özellikler kalkıyor, döngü duruyor.
- **Test:** katman ve süzgeç; dalganın başlaması, kayma bittikten sonra sürmesi, genişlemesi,
  sönüp döngünün durması; uzak sıçramada da dalga; duranda, bende, yalnız semtte ve hareket
  azaltmada dalga olmaması.

### D133 — Sahte konum (mock location) işareti
- **Ne:** GELISTIRME_PLANI §2.8 "sahte GPS tespiti". Telefon konumu bir sahte konum
  uygulamasından alıyorsa (geolocator `isMocked`: Android'de "sahte konum", iOS 15+'ta
  yazılımla taklit) konum belgesine `mock: true` yazılıyor. Konumu tam gören arkadaşın
  kartında kırmızı "⚠️ Konum doğrulanamadı: sahte konum uygulaması açık olabilir".
  Gerçek konuma dönünce ilk yüklemede kalkıyor (belge her yüklemede baştan yazılıyor).
- **Neden engellemiyoruz:** geliştiriciler ve test edenler sahte konum kullanır; konumu
  hiç göndermemek arkadaşın "son konum"unu da eskitir. Amaç arkadaşın neye baktığını
  bilmesi (güven), cezalandırmak değil.
- **Kurallar:** `mock` isteğe bağlı ve yalnız `true` olabilir (yanlış değer ya da `false`
  yazılamaz; yokluğu gerçek demek).
- **Kimde yok:** yalnız semt görenlerde (yaklaşık konum belgesi ayrı, işaret taşımıyor,
  D110). Haritada rozet yok: kart yeterli, rozet alanı durum / pil / yer için (D101).
- **Yarış modu:** varış yine kaydediliyor (BLOCKERS §5c); kartta işaret görülüyor.
  Sunucuda doğrulama Cloud Functions ister.
- **Gizlilik:** §2'ye madde, Play "Kesin konum" notu. Rıza sürümü değişmedi (4): konumun
  bir özelliği, yeni bir veri türü ya da alıcı yok.
- **Test:** kural testi (doğru yazılır; `false` ve metin yazılamaz; 87 test, 2.068 ifade tam
  kapsam), model (yalnız sahteyse yazılır), yükleme (sahte örnekte işaret, gerçeğe dönünce
  kalkar), arkadaş kartı.

### D134 — Süreli hayalet mod
- **Ne:** Hayalet modu bir süreliğine açmak: 1 saat, 3 saat, sabaha kadar (bir sonraki
  08:00) ya da ben kapatana kadar. "Bir saatliğine gizlen" kolaylığı ve hayalet modu
  açık unutmamak için.
  - Ayarlar'da hayalet modun altında **Süreli hayalet mod** satırı (süreliyse "15:30 saatine
    kadar"); haritadaki 👻 şeridinde bitiş saati, şeride dokununca aynı seçim penceresi.
  - Haritadaki 🙂/👻 düğmesi eskisi gibi: dokununca süresiz açar/kapatır (alışkanlık ve E2E).
- **Saklama:** bitiş anı yalnız telefonda (`ghostUntil`). Sunucuya bir şey eklenmedi:
  arkadaşlar yine yalnız "konumunu paylaşmıyor" görür, ne kadar süreceğini görmez.
- **Bitiş:** uygulama çalışırken zamanlayıcı kapatır (iOS'ta donmuş uygulama geri gelince
  hemen); uygulama kapatılmışsa açılışta süresi dolmuş hayalet mod kapalı başlar.
- **Arka planda bitince:** konum akışı orada yeniden kurulmuyor (D35: Android 12+ ön plan
  servisini arka planda başlatmayı reddeder). Var olan akışla gelen konumlar hemen
  gönderiliyor; ön plana dönünce kalp atışı akışı arka plan için kuruyor. Bu yüzden seçim
  penceresinde not: "Arkada açıksa hemen, değilse uygulamayı açınca". Hayalet moddayken ön
  plan servisini (ve bildirimini) açık tutmak düşünüldü: gizliyken "konumun paylaşılıyor"
  bildirimi yanıltıcı olurdu.
- **Test:** bitiş hesabı (ay ve yıl dönümü, sabah 8'den önce/sonra), saklama ve silme,
  açılışta süresi dolmuş, zamanlayıcıyla kapanma ve araya süresiz açma girmesi, Ayarlar'dan
  seçim ve satırdaki saat, haritadaki şerit (saat, 48 dp, dokununca pencere), arka planda
  bitince akışın kurulmaması ve ön plana dönünce kurulması, erişilebilirlik taraması.

### D135 — Hesap silmede çıkış yapmadan kimlik doğrulama
- **Ne:** Firebase hesabı silmek için son birkaç dakikada giriş yapılmış olmasını ister
  (D38). Önceden uygulama "çıkış yap, tekrar gir, yeniden dene" diyordu. Artık "Hesabımı
  sil" → **Önce kimliğini doğrula** → **Doğrula** → aynı yerde açılan ekranda oturumdaki
  hesabın e-postasına tek kullanımlık bağlantı (Spark, ücretsiz) ya da telefonuna SMS kodu
  gider. Doğrulanınca ekran kapanır ve silme onayı hemen gelir; oturum hiç kapanmaz.
- **Hedef değiştirilemez:** adres/numara oturumdaki hesaptan alınır (e-posta öncelikli:
  Spark'ta SMS gönderilemez, D47). Başka bir adrese giden bağlantı `link-email-mismatch`
  verir ve oturum değişmez. Firebase tarafında `reauthenticateWithCredential`
  (`EmailAuthProvider.credentialWithLink` / `PhoneAuthProvider.credential`); başka hesabın
  kimliği (`user-mismatch`) aynı hata ile reddedilir.
- **Bağlantı yönlendirmesi:** oturum açıkken gelen giriş bağlantısı önceden yok sayılıyordu.
  Şimdi yalnız doğrulama ekranı bağlantı beklerken o ekrana gider; ekran kapalıysa (geri
  dönüldüyse) yine yok sayılır, bağlantı harcanmaz. Bağlantı tarayıcıda açılırsa giriş
  ekranındaki gibi "Kopyaladığım bağlantıyı kullan" düğmesi var.
- **"Yakın zamanda" ölçüsü:** `metadata.lastSignInTime` yeniden doğrulamadan hemen sonra
  tazelenmeyebilir; uygulama son doğrulama anını (hesap kimliğiyle) ayrıca tutar ve ikisinden
  yeni olanı 4 dakika sınırına göre kullanır. Emulator bu kontrolü yapmadığı için CI'da
  gerçek Firebase akışı denenmiyor (mock ve birim testlerle sınanıyor, BLOCKERS §9).
- **Test:** e-posta hesabı (vazgeç, yanlış adrese giden bağlantı reddedilir, doğru bağlantıyla
  ekran kapanır ve silme tamamlanır), telefon hesabı (yanlış kod, demo kutusuyla doğru kod,
  vazgeçince oturum açık), ekrandan geri dönülünce gelen bağlantının yok sayılması, sarılmış
  ve yapıştırılmış bağlantı, hedefsiz hesap açıklaması, erişilebilirlik taraması.
- **Kalan (plan §2.3):** numara/e-posta değiştirme özelliği gelince aynı ekran kullanılacak.

### D136 — Durumu yalnız seçili arkadaşlar görsün
- **Ne:** Durum penceresinde **Kimler görsün** satırı ("Konumunu gören 6 arkadaşın hepsi" /
  "6 arkadaştan 4 kişi") → **Durumumu kimler görsün** ekranı: konumumu gören her arkadaş için
  bir kutu, üstte **Herkes** ve her çember için tek dokunuşluk çip ("👪 Aile": durumu yalnız
  bu çember görür). Konum paylaşımı değişmez.
- **Neden durum başına değil kişi başına:** seçim her durumda yeniden sorulmuyor, kalıcı
  (yalnız semt D110 ve çemberle paylaşım D124 gibi). Durum başına bir alıcı listesi
  (`to: [uid…]`) düşünüldü, iki sebeple bırakıldı: (1) listeyi okuyan herkes başka kimlerin
  gördüğünü de görürdü; (2) kural belgenin içeriğine (`resource.data`) bakınca dışarıda
  kalan arkadaşın dinlemesi reddedilip kapanır, sonraki durum ona açılsa bile görmez.
- **Veri:** sahibinin arkadaşlık belgesinde `noStatus: true` (`users/{ben}/friends/{o}`).
  Alan yoksa eskisi gibi konumu gören durumu da görür.
- **Kurallar:** `showsStatusTo(sahip, okuyan)` = konumu paylaşıyor ve `noStatus` değil.
  Durumu okuma ve yanıtlar (Geliyorum, Ben de) bu koşula bağlandı. Arkadaşlık belgesinde
  yalnız sahibi ve yalnız doğru/yanlış değerle değiştirir. Koşul durum belgesine değil
  arkadaşlık belgesine baktığı için okuyanın uygulaması değişikliği o belgeden görür ve
  dinlemeyi yeniden kurar (`friendShowsStatusProvider`).
- **Bilinen sınır:** sonradan eklenen arkadaş varsayılan olarak durumu görür (konumda da
  öyle; yeni izleyici uyarısı D71 bunu hatırlatıyor).
- **Demo:** bot arkadaş, durumu ondan gizlenmişse "Geliyorum" demez (kurallarla aynı).
- **Test:** kural testi (gizlenen arkadaş okuyamaz ve yanıtlayamaz, diğeri okur; başkası
  işaret koyamaz; geri açınca görür; 88 test, 2.085 ifade tam kapsam), durum penceresi
  satırı ve sayı, kişi kutusu, çember ve "Herkes" çipi, konumu görmeyenin kutusu kapalı,
  okuyan tarafta gizlenince durumun kaybolup açınca geri gelmesi, demo botu,
  erişilebilirlik taraması.

### D137 — Profil fotoğrafı bir kez çözülür
- **Sorun:** `UserAvatar` her çizimde fotoğrafın base64'ünü yeniden çözüp yeni bir
  `MemoryImage` kuruyordu. `MemoryImage` baytları kimlikle karşılaştırdığı için Flutter'ın
  resim önbelleği hiç bulamıyor, fotoğraf her yeniden çizimde (dakika sayacı, liste
  kaydırma, durum değişimi) yeniden çözülüyordu. Haritadaki avatar çizimi de her seferinde
  base64'ü yeniden çözüyordu.
- **Çözüm:** `photoBytes()`: base64 → bayt, son 64 fotoğraf bellekte; aynı fotoğraf için
  hep aynı dizi. Arayüz avatarı, yerel (Android) ve Dart avatar çizimi bunu kullanıyor.
  Görünüm değişmedi.
- **Test:** aynı dizi (başka String nesnesiyle de), bozuk/boş fotoğraf, önbellek sınırı,
  yeniden çizimde aynı resim sağlayıcısı.

### D138 — Neon temada neon avatar halkaları
- **Ne:** Neon harita temasında arkadaşların avatar halkası (ve alttaki küçük işaretçi)
  beyaz yerine ana yollarla aynı camgöbeği (`#00E5FF`). Benim halkam her temada seçtiğim
  vurgu renginde kalır (D106): koyu zeminde kim kim hemen ayrılır.
- **Nasıl:** `MapPalette.avatarRing` (yalnız Neon'da dolu), `PersonMarker.baseRing`,
  `AvatarRenderer.render(baseRing:)`; Android'deki yerel çizim (`AvatarPainter.avatar`)
  ve Dart çizimi aynı parametreyi alıyor. Renk avatar imzasına giriyor: tema değişince
  avatarlar yeniden çiziliyor. Öbür temalarda imza ve görünüm aynen.
- **Parıltı yok:** halkaya bulanık ışıma eklemek düşünüldü; küçük boyutta avatarı
  bulanıklaştırıyor ve her avatarda ek çizim maliyeti getiriyor. Yolların parıltısı (D129)
  temanın havasını zaten veriyor.
- **Test:** Neon temada arkadaşın imzasında camgöbeği, benimkinde vurgu; çizilen PNG'de halka
  pikseli beyaz / camgöbeği / vurgu.

### D139 — Kış temasında isteğe bağlı kar yağışı
- **Ne:** Görünüm → Harita'da **❄️ Kar yağışı** anahtarı (yalnız Kış ya da mevsimsel tema
  seçiliyken görünür). Açıksa harita gerçekten Kış'tayken üstünde ~48 hafif kar tanesi
  yavaşça düşer ve yana salınır. Dokunuşları geçirir; denetimlerin altında kalır.
- **Varsayılan kapalı:** sürekli çizim pil harcar. Saniyede 24 kare (zamanlayıcıyla; harita
  kendi karesini ayrı çizer), ayrı `RepaintBoundary`. Uygulama arka plandayken ve
  "animasyonları kaldır" açıkken hiç çizilmez (§6 hareket azaltma).
- **Görünürlük:** Kış haritasının zemini çok açık; tane beyaz, ince mavi-gri kenarlı.
- **Test:** ayar/tema/hareket azaltma koşulları, dokunuş geçirme, tanenin yolu (aşağı iner,
  alttan çıkınca üstten girer, salınım sınırda), Görünüm'deki anahtar.

### D140 — CI tedarik zinciri: dış eylemler SHA'ya sabit, gitleaks geçmiş taraması
- **Dış eylemler:** `subosito/flutter-action` (v2.24.0, `65e58227…`) ve
  `reactivecircus/android-emulator-runner` (v2.38.0, `a421e438…`) etiket yerine commit
  SHA'sıyla. Bir etiket ele geçirilip başka koda taşınsa CI'daki imza anahtarı ve gizli
  değişkenler tehlikeye girerdi. GitHub'ın kendi `actions/*` eylemleri ana sürümde kaldı:
  güvenlik düzeltmeleri kendiliğinden gelsin, risk düşük. Dependabot sürüm güncellemeleri
  açık değil (çok PR açar, plan §2.7): SHA'lar ayda bir elle güncellenir.
- **gitleaks:** kural işinde, kendi tarayıcımızdan (`secret_scan.sh`) sonra, bütün commit
  geçmişinde. Eylem yerine sürümü ve SHA-256'sı sabit resmi ikili indiriliyor (yeni bir dış
  eylem eklemeden). Yerelde denendi: 185 commit, sızıntı yok.

### D141 — Uzun süren işlemden sonra ekran kapanmış olabilir
- **Neden:** CI #56'nın Firebase kolunda sohbetten mesaj gönderilip hemen çıkılınca uygulama
  kapanmış ekranın metin kutusunu temizlemeye çalıştı. Gerçek Firebase'de bir yazım ancak
  sunucu onaylayınca biter (çevrimdışıyken hiç bitmeyebilir); kullanıcı o arada ekrandan
  çıkabilir. Bu durumda Flutter hata verir, çökme kaydına düşer, sonraki adım (ör. "dürt"
  bekleme süresinin kaydı) yapılmaz.
- **Kural:** ağ ya da sunucu beklenen her `await`'ten sonra:
  - ekranın durumuna dokunmadan önce `mounted` denetlenir (sohbet kutusu, arkadaş arama ve
    istek, giriş/kimlik doğrulamadaki demo gelen kutusu);
  - `ref` ile alınacak bir şey varsa `await`'ten **önce** alınır (dürt: bekleme süresi kart
    kapansa da kaydedilir; hesap silme: telefondaki kayıtlar oturum kapanırken de silinir).
  - Önceden yakalanan `navigator` ile `pop()` ancak ekran hâlâ açıksa yapılır. Durum
    penceresi kaydı ve kartta "Engelle" sunucuyu beklerken kullanıcı pencereyi kendisi
    kapatırsa, sonraki `pop()` alttaki ana ekranı kapatıp siyah ekran bırakıyordu.
- **Nasıl bulundu:** CI'daki hatadan sonra `lib/` tarandı (`await`'ten sonra `setState`,
  denetleyici ya da `ref` kullanan yerler). Diyalogdan dönen yerler (kullanıcı hâlâ
  ekranda) ve fonksiyon sınırını aşan yanlış alarmlar olduğu gibi bırakıldı.
- **Test:** sohbet kutusu, arkadaş arama, dürt ve durum penceresi için "işlem bitmeden ekran
  kapanır" testleri; dördü de düzeltmeden önce düşüyordu.

### D142 — Çevrimdışı yazımlar arayüzü kilitlemez
- **Sorun:** Firestore'da bir yazımın `Future`'ı sunucu onaylayınca biter. Çevrimdışıyken
  yazım telefonda hemen görünür ve kuyruğa girer, ama `Future` bağlantı gelene dek bitmez.
  Bunu bekleyen arayüz kilitleniyordu: sohbet kutusu "gönderiliyor"da kalıyor (ikinci mesaj
  yazılamıyor), buluşma penceresinin çarkı dönüyor, "dürt" ve "Geliyorum" düğmeleri
  bekliyordu. Durum penceresinde bu zaten çözülmüştü (4 sn bekle, kapat).
- **Karar:** ortak `awaitOrQueue` (`lib/core/async/queued_write.dart`): yazımı en çok 4 sn
  bekler; bitmezse "kuyrukta" sayar, arayüz devam eder. Süre içinde gelen hata (kural reddi)
  eskisi gibi gösterilir; sonradan gelen hata yutulur (Firestore yerel yazımı geri alır,
  mesaj ya da buluşma kaybolur). Kullanıldığı yerler: birebir ve buluşma sohbeti, buluşma
  oluşturma ve bitirme, dürt, durum yanıtları.
- **Toplu yazımlar aynı anda başlar:** çemberle "hepsiyle paylaş" ve "Kimler görsün"de çember
  seçimi kişi kişi sırayla bekliyordu; çevrimdışıyken yalnız ilk kişi kuyruğa giriyor, gerisi
  bağlantı gelene dek hiç yazılmıyordu. Artık hepsi birden başlatılıp birlikte bekleniyor.
- **Navigasyonda buluşma ilerlemesi:** "son gönderilen" ancak sunucu onaylayınca
  güncelleniyordu; çevrimdışıyken (tünel) her konum adımı kuyruğa yeni bir yazım ekliyordu.
  Artık gönderilir gönderilmez "gönderildi" sayılıyor, reddedilirse geri alınıyor.
- **Bilerek beklemeli kalanlar:**
  - **Engelleme ve şikâyet:** güvenlik işlemi; "engellendi" demeden önce sunucu onayı
    beklenir. Engelleme ayrıca sırayla sunucu sorgusu yapıyor; kuyruğa bırakılamaz.
  - **Arkadaşlık isteği:** önce sunucudan okuma yapıyor; çevrimdışıyken hemen hata verir.
  - **İlk profil ve rıza:** ekran, yerel önbellekteki belge görününce zaten ilerliyor.
- **Test:** yardımcının birim testleri (biten, bitmeyen, erken ve geç hata); çevrimdışı
  sohbette kutunun açılıp ikinci mesajın gitmesi, buluşma penceresinin kapanması, dürtün
  "gönderildi" deyip bekleme süresini başlatması. Ekran testleri düzeltmeden önce düşüyordu.
  Firebase E2E kolunda gerçek Firestore istemcisiyle: `disableNetwork()` → mesaj gönder →
  kutu 10 sn içinde açılıp temizleniyor mu → `enableNetwork()` → mesaj sunucuda mı.

### D143 — Arayüzün beklemediği yazım reddedilirse bildirim
- **Sorun:** Arkadaşlık isteğini kabul/ret, gönderdiğim isteği geri çekme ve buluşma davetine
  yanıt "gönder ve unut" biçimindeydi. Sunucu reddederse (ör. istek o arada geri çekilmiş ya
  da buluşma bitmiş) Firestore yerel değişikliği geri alıyor, düğme hiçbir şey yapmamış gibi
  görünüyordu. Hata yalnız çökme kaydına "yakalanmamış hata" olarak düşüyordu.
- **Karar:** `writeInBackground` (`lib/widgets/background_write.dart`): yazım beklenmez
  (çevrimdışıyken de düğme hemen yanıt verir, D142 ile aynı ilke). Ret gelirse uygulamanın
  kökündeki bildirim çubuğunda "Yapılamadı. Bağlantını kontrol edip tekrar dene." Ekran o
  arada kapanmış olsa da görünür. Firestore dışı hatalar çökme kaydına gitmeye devam eder.
- **Kapsam:** istek kabul/ret/geri çekme, davete yanıt; ayrıca arkadaşlıktan çıkarma, isim
  değiştirme ve engeli kaldırma (bunlar yazımı bekliyor ama hatayı yakalamıyordu).
- **Denetim:** `unawaited_futures` ve `discarded_futures` kuralları geçici açılıp `lib/` tarandı:
  90 bulgu, hepsi zararsız (telefondaki ayar yazımları, abonelik iptalleri, titreşim, hatasını
  kendisi yakalayan akışlar). Hatası kaybolabilecek Firestore yazımı kalmadı. Kurallar kalıcı
  açılmadı: 84 zararsız yere `unawaited(...)` eklemek okunurluğu düşürür.
- **Test:** sunucu kabulü reddedince bildirim çıkıyor (düzeltmeden önce düşüyordu).

### D144 — Tarafsız tanıtım dili, daha derli toplu GitHub metinleri, yapılacaklar listesi
- **Sorun:** README, plan ve kararlarda Arkada başka bir uygulamaya benzetilerek ("…benzeri")
  anlatılıyordu. Ürün kendi başına tanıtılmalı; kapanmış bir markanın adı gereksiz ve mağaza
  metinlerinde zaten yasak (`test/store/listing_test.dart`). Sürüm notu da geliştirici
  ayrıntısıyla (commit listesi) başlıyordu; indirmeye gelen kişi önce uygulamayı görmeli.
- **Karar:**
  - Benzetmeler belgelerden ve kod yorumlarından çıkarıldı; yerine ne yaptığı yazıldı
    ("canlı sosyal harita"). Plan §5'in başlığı ve bağlantısı buna göre değişti. Mağaza
    testindeki yasaklı kelime listesi koruma amaçlı kaldı.
  - README başı: tek cümlelik slogan ("Arkadaşlarını haritada gör, buluş, yol tarifi al.
    Kimin göreceğini sen seç."), kısa tanıtım, demo indirme bağlantısı ve "Neler var?"
    listesi (harita, buluşmalar, sohbet ve durum, yol tarifi, gizlilik, pil, şifresiz giriş).
  - Sürüm notu (`ci.yml`) sırası: slogan → demo'nun ne olduğu → kurulum → "Neler
    deneyebilirsin?" → doğrulama (test, imza, yol tarifi) → değişiklikler katlanır
    "Geliştirici notları" bölümünde.
  - Repo açıklaması (About), ana sayfa ve konu etiketleri: oturumun ağ geçidi repo ayarı
    yazımına izin vermiyor (HTTP 403). Hazır metin YAPILACAKLAR adım 0'da; elle yapıştırılır
    (BLOCKERS §9 madde 30).
  - Hesap sahibinin elle yapacağı adımlar tek yerde, sırayla ve işaretlenebilir kutularla:
    [docs/YAPILACAKLAR.md](docs/YAPILACAKLAR.md). Ayrıntılar yine README §5, Play rehberi ve
    BLOCKERS'ta; liste onlara bağlanıyor.

### D145 — Harita gecikmesini ölçmek: veri ile çizim ayrı ayrı
- **Sorun:** CI emülatöründe yeni buluşma iğnesi ~15 sn sonra sorgulanabiliyordu (test sınırı
  20 sn). Gecikmenin veride mi (Firestore yazımı ve dinleyici) yoksa haritada mı (eşitleme,
  yazılım GPU) olduğu bilinmiyordu (plan §9 "Harita performansı").
- **Karar:** E2E "buluşma oluşturma" bölümünde "Oluştur"a dokunuştan itibaren iki süre ölçülür:
  - **duruma:** buluşmanın `meetupsProvider`'a gelişi (dinleyiciyle, tam an);
  - **haritada:** iğnenin `queryRenderedFeatures` ile bulunması (250 ms'lik yoklama).
  Fark çizim süresidir. Satır `E2E_TIMING:` önekiyle yazılır; Android ve iOS raporunda ⏱️
  olarak görünür. Testin geçme koşulu değişmedi.
- **Sonuç (CI #63):** dört kolda da buluşma uygulama durumuna 12–350 ms'de geldi; iğne
  haritada 2,1–2,6 sn'de bulundu. Bu, testin dokunuştan sonraki 2 sn'lik sabit beklemesinden
  sonraki **ilk yoklama**: iğne o anda zaten çiziliydi. Eski ~15 sn gecikme (D46 öncesi
  eşitleme) artık görülmüyor; harita eşitlemesinde ek iş gerekmiyor. Gerçek telefonda da
  aynı satıra bakılır.

### D146 — Demo sürüm başlığında numara ve derleme tarihi
- **Sorun:** CI her yayında aynı `demo` sürümünü günceller; GitHub ise sürümün ilk açıldığı
  tarihi (10.12.2026) gösterir. Sayfa "6 gün önce" deyince demo eski sanılıyordu.
- **Karar:** sürüm başlığı `Arkada Demo 0.1.<CI no> · <derleme tarihi, İstanbul> · son
  doğrulanmış sürüm`. Sürüm silinip yeniden açılmadı: `releases/tag/demo` ve indirme
  bağlantıları aynı kalır.

### D147 — Yol tarifinde canlı yönlendirme: önizleme → Başlat → Bitir
- **Sorun (kullanıcı):** yere yol tarifi açılınca Google Maps gibi "aktif" tarif yoktu: ekran
  bütün rotayı gösterip öyle kalıyordu, kamera kişiyi izlemiyor ve yöne dönmüyordu. "Bitir"
  ekranı kapatıyordu, rota kayboluyordu.
- **Karar:** iki aşama.
  - **Önizleme:** rota, seçenekler, yürüyüş/araç, adımlar, toplu taşıma; "Bitir" yerine
    **Başlat**. Ekrandan çıkış üstteki geri oku.
  - **Canlı yönlendirme:** kamera yakın (yürürken 18, araçta 17), eğik ve gidiş yönüne dönük
    izler (hızlıyken telefonun yönü, dururken rotada 30 m ilerideki nokta: pusula titremesin).
    Üstte koyu yeşil bant (beyaz yazı, her temada aynı): büyük dönüş oku, kalan uzaklık,
    talimat, ses düğmesi. Altta kalan süre, mesafe, varış saati, adımlar, kırmızı **Bitir**.
    Haritayı kaydırınca **Yeniden ortala**. Varınca "Vardın" + Tamam.
  - **Bitir / geri tuşu:** önizlemeye döner; rota ekranda kalır, kamera bütün rotayı gösterir.
  - Açıkken konum **saniyede bir** alınır (mesafe filtresi 0; Android aralığı 1 sn), ekran
    kararmaz (konuşma kanalına `keepScreenOn`: Android `FLAG_KEEP_SCREEN_ON`, iOS
    `isIdleTimerDisabled`; ayrı eklenti yok). Akış yalnız ön plandayken yeniden kurulur (D35);
    yükleme sıklığını yine yükleme politikası belirler.
- **Adım sayısı (kullanıcı: "zorsa gerekli değil"):** gerçek adım sayar Android'de "Fiziksel
  etkinlik" izni ve Play beyanı, iOS'ta hareket izni ister. Bunun yerine yürürken **mesafeden
  tahmin** (adım ~0,75 m), "≈" ile: önizlemede kalan adım, yönlendirmede kalan ve yürünen
  adım. 3 m altı GPS titremesi ve 80 m üstü sıçramalar sayılmaz.
- **Test:** ekran testleri (Başlat → bant + hızlı GPS, Bitir → önizleme ve rota duruyor, geri
  tuşu, adım), ekran görüntüsü `28_canli_yonlendirme` (dikey, yatay, koyu); E2E'de yere yol
  tarifinde Başlat → bant → Bitir → rota çizgisi haritada.

### D148 — Arama çubuğunda örnek marka yerine en sık gidilen yer
- **Sorun (kullanıcı):** arama çubuğu "Kafe, park, McDonald's, adres…" yazıyordu.
- **Karar:** yol tarifi alınan yerlerin sayacı telefonda, hesaba bağlı (`frequentPlaces.<uid>`,
  en çok 30 yer). Çubukta "En sık: <yer>" (eşitlikte son kullanılan); sayaç boşken "Yer ya da
  adres ara". Arama ekranında en üstte "En sık gittiğin" satırı tek dokunuşla arar. Sunucuya
  gitmez; hesap silinince telefondan da silinir.

### D149 — Arka planda yerel bildirim (istek, davet, mesaj, dürt)
- **Sorun:** "Bitmiş uygulama" seviyesinde en büyük eksik bildirimdi. Uygulama arka plandayken
  gelen arkadaşlık isteği, buluşma daveti, mesaj ya da dürt ancak uygulama açılınca
  görünüyordu. Anlık bildirim (FCM) sunucu kodu ister; Spark planında Functions yok.
- **Karar:** sunucusuz yerel bildirim.
  - `EventAlerts` (`lib/state/event_alerts.dart`): uygulama arka plana geçer geçmez (D59'daki
    30 sn toleransı beklenmez: `AppVisibleNow`) yalnız seyrek değişen şeyleri dinler: gelen
    istek, isteğimin kabulü (yeni arkadaş), buluşma daveti, katıldığım buluşmada varış,
    birebir sohbet dizini, dürt kutusu, durumuma "Geliyorum"/"Ben de". Arkadaş konumları gibi
    sık değişenler arka planda yine dinlenmez (pil).
  - Yalnız arka plana geçtikten sonra gelenler bildirilir; aynı olay iki kez bildirilmez;
    engellenenlerden ve arkadaş olmayanlardan (eski arkadaş) gelenler bildirilmez.
  - Mesaj metni bildirimde yazmaz ("Ayşe sana mesaj yazdı"): kilit ekranında görünmesin.
  - Uygulamaya dönünce perdedeki bildirimler kalkar (rozetler zaten görünüyor).
  - Dokununca ilgili ekran açılır: istek → Arkadaşlar, davet → Buluşmalar, mesaj → o kişiyle
    sohbet.
  - Yerel taraf eklentisiz (D117'deki gibi küçük kanal, 'arkada/notifications'): Android'de
    ayrı "Arkadaşlardan" bildirim kanalı (kullanıcı yalnız bunu kapatabilir; konum
    paylaşımının kalıcı bildirimi ayrı), iOS'ta `UNUserNotificationCenter`.
  - Ayarlar > "Bildirimler" anahtarı. Android'de varsayılan açık (bildirim izni konum izin
    akışında zaten soruluyor); iOS'ta varsayılan kapalı, açınca izin istenir (uçtan uca
    testlerde beklenmedik izin penceresi çıkmasın).
- **Sınır:** uygulama çalışmıyorsa bildirim gelmez. Arka planda konum paylaşılırken süreç
  ayakta kaldığı için çoğu durumda çalışır; görev listesinden kaydırılınca durur (BLOCKERS §4).
  Gerçek anlık bildirim Blaze + Cloud Functions ile (GELISTIRME_PLANI §5.1).
- **Test:** `test/state/event_alerts_test.dart`: ön planda bildirim yok; arka planda dört olay
  dört bildirim (başlık, metin, yön); mesaj metni sızmıyor; öncekiler tekrar bildirilmiyor;
  dönünce perde temizleniyor; ayar kapalıyken bildirim yok.

### D150 — Demoda arkadaşlar mesaja yanıt verir, dürtene karşılık verir
- **Neden:** Demo (mock) modunda sahte arkadaşlar hareket ediyor, istek ve davet kabul
  ediyordu ama mesaja ya da dürte hiç karşılık vermiyordu. Hem uygulama ölü hissettiriyordu hem
  de bildirimler (D149) demoda denenemiyordu.
- **Karar:** `DemoWorld` (yalnız demo derlemesi, D61):
  - Demo kullanıcısı bir arkadaşa birebir yazınca arkadaş **12 sn** sonra kısa bir yanıt
    yazar (sırayla beş hazır cümle). Süre, uygulamayı arka plana alıp bildirimi görmeye
    yetecek kadar uzun.
  - Dürtülen arkadaş 12 sn sonra aynı tepkiyle karşılık verir.
  - Tohumdaki eski sohbet yanıtlanmaz; yalnız bu oturumda yazılanlar.
  - Uçtan uca testler `--dart-define=DEMO_BOT_CHAT=false` ile kapatır: kendiliğinden gelen
    kısa notlar test akışına karışmasın (D65'teki "Geliyorum" gecikmesiyle aynı gerekçe).
- **Demoda deneme:** Arkadaşlar → Ayşe → Mesaj → bir şey yaz → hemen uygulamadan çık (ana
  ekran tuşu) → ~12 sn sonra "Ayşe Yılmaz · Sana mesaj yazdı" bildirimi; dokununca sohbet
  açılır.

### D151 — Çevrimdışı harita: bulunduğun bölgeyi indir
- **Neden:** internet yokken (metro, yurt dışında veri kapalı) harita boş kalıyordu; yalnız
  son bakılan yerler MapLibre'nin kendi önbelleğinde kalıyordu (GELISTIRME_PLANI §8, BLOCKERS §5).
- **Karar:** Ayarlar → **Çevrimdışı harita** → "Bulunduğum bölgeyi indir".
  - MapLibre'nin çevrimdışı bölge veritabanı (`downloadOfflineRegion`): konumun çevresinde
    10 km yarıçaplı kare (≈ 20 × 20 km), yakınlaştırma 8–14 (OpenFreeMap vektör karoları z14'e
    kadar; daha yakını aynı karonun büyütülmesi). Yazı tipleri de iner.
  - Bölge tanımı bir stil adresi istiyor; stil uygulamada üretildiği için (D15):
    - iOS'ta stil çevrimdışı veritabanının yanına dosya olarak yazılıp `file://` adresiyle
      verilir.
    - Android'deki MapLibre indirme sırasında `file://` adresini açamıyor ("Unable to parse
      resourceUrl", CI #69'da indirme 90 sn'de bitmedi). Orada OpenFreeMap'in kendi stili
      (`styles/liberty`) verilir: aynı karo kaynağı (`/planet`) ve aynı yazı tipleri (Noto
      Sans Regular/Italic/Bold), yani aynı adresler iner.
    - Harita aynı karo adreslerini istediği için internet yokken veritabanından okunur; tema
      değişse de karolar aynı.
  - Ekranda tahmini boyut (~30 MB, "Wi-Fi önerilir"), indirme ilerlemesi (ekrandan çıkılsa da
    sürer), indirilen bölgeler (tarih, boyut, yarım kaldıysa "yarım kaldı") ve onaylı silme.
    Yarım kalan indirme silinir.
  - Arkadaş konumları, yol tarifi ve yer arama için yine internet gerekir (ekranda yazıyor).
- **Test:** birim/ekran testi (karo sayısı ve boyut tahmini; indir → ilerleme → listede →
  sil); uçtan uca testte gerçek MapLibre ile 300 m'lik bölge indirilip listelenir ve silinir
  (Android ve iOS, demo kolu).
- **Kalan:** şehir PMTiles dosyası (BLOCKERS §5) ileride. "Haritada baktığın bölge" D152'de geldi.

### D152 — Simge kısayolları ve haritadaki bölgeyi çevrimdışı indirme
- **Neden:** bitmiş bir uygulamada en sık işler tek dokunuşla açılır. Hayalet modu açmak için
  uygulamayı açıp düğmeyi aramak gerekiyordu. Çevrimdışı harita da yalnız bulunduğun yeri
  indiriyordu; gideceğin şehri önceden indirmek mümkün değildi.
- **Karar: simgeye uzun basma kısayolları.**
  - Üç kısayol: **Hayalet mod**, **Buluşmalar**, **Arkadaşlar**.
  - Android: `ShortcutManager` ile kodda kurulan dinamik kısayollar (API 25+), kendi pastel
    simgeleriyle. Statik `shortcuts.xml` seçilmedi: demo ve mağaza sürümünün paket adı farklı
    (`app.arkada.demo`), statik kısayol paket adını sabit ister.
  - iOS: Ana ekran hızlı eylemleri (`UIApplicationShortcutItem`, SF Symbols simgeleri). Seçim
    `FlutterSceneLifeCycleDelegate` ile alınır; sahne temsilcisini değiştirmeye gerek yok.
  - Seçilen kısayol bildirimlerle aynı yoldan gider (`takeRoute`, D149); yeni kanal yok.
  - "Hayalet mod": kapalıysa süre seçimi açılır (1 saat, 3 saat, sabaha kadar, ben kapatana
    kadar); açıksa kapatılır ve "arkadaşların seni yeniden görüyor" yazılır.
  - Kısayol adları telefonun diline göre (uygulama içi dil seçimi değil): başlatıcı adları
    uygulama açılmadan gösterir.
  - Android'de son uygulamalardan ya da süreç yeniden kurulunca açılışta eski yön (bildirim ya da
    kısayol) bir daha işlenmez.
- **Karar: haritada baktığın bölgeyi indir.**
  - Harita her durduğunda kamera merkezi akılda tutulur (yalnız bellekte).
  - Çevrimdışı harita ekranında, harita bulunduğun yerden 5 km'den uzaktaysa ikinci düğme:
    "Haritada baktığım bölgeyi indir", kendi boyut tahminiyle. Liste adı "Haritada seçilen bölge".
  - Örnek: yarın Ankara'ya gideceksen haritayı Ankara'ya kaydır, Ayarlar → Çevrimdışı harita.
- **Test:** ekran testleri: kısayol "ghost" (kapalıyken süre seçimi, açıkken kapatma ve not),
  "meetups"; haritadaki bölge yakındaysa düğme yok, başka şehirdeyse o merkez indirilir.

### D153 — İleri saatli buluşma ve hatırlatma
- **Neden:** buluşmalar hep "şimdi" başlıyordu. Arkadaşlar çoğu zaman akşam ya da ertesi gün
  için plan yapar; bitmiş bir uygulamada "19:00'da Moda'da" diyebilmek gerekir.
- **Karar:**
  - Buluşma belgesine isteğe bağlı `startsAt`. Yoksa eski davranış (hemen başlar).
  - Oluştururken "Ne zaman?": **Şimdi** ya da **Saat seç** (saat seçici, bir sonraki buçuk
    saat önerilir). Seçilen saat bugün geçtiyse yarın; şu ana 5 dakikadan yakınsa "şimdi"
    sayılır. Tarih seçici yok: planların çoğu bugün ya da yarın (sonrası için P3).
  - Bitiş süresi (1–24 sa) başlangıçtan sayılır. Kuraldaki "bitiş en çok 7 gün sonra" sınırı
    aynen geçerli.
  - Listede ve ayrıntıda kalan süre yerine "Başlangıç: bugün 19:00" ("yarın", sonra tarih).
    Türkçe ek sorunu ("19:00'da/'de") olmasın diye "Başlangıç:" kalıbı.
  - Hatırlatma: kabul ettiğim, bitirilmemiş buluşmada başlangıçtan 15 dk önce yerel bildirim
    "Sinema · Başlangıç 19:00 · yola çıkma vakti" (D149 kanalı; uygulama arka planda
    çalışırken). Bir kez: arka plana her geçişte yinelenmez. Reddedilen, bitirilen ya da
    silinen buluşmanın hatırlatması iptal edilir.
  - Haritada buluşma iğnesinin adı başlangıcı da yazar: "Sinema · bugün 19:00".
  - Arka planda gelen ileri saatli davet bildirimi saati de yazar: "Ayşe seni çağırıyor:
    Kahvaltı · Başlangıç: yarın 09:30".
- **Kurallar:** `startsAt` zaman damgası, sunucu saatine göre gelecekte ve `expiresAt`'ten önce.
  Güncelleme listesinde yok: sonradan değiştirilemez (davetliler kabul ettikleri saate güvenir).
  Kural kapsamı 2.109 ifade, hepsi iki yönde denendi.
- **Bilerek yapılmayan:** başlamamış buluşmada konum ya da ETA yayınını kısıtlamak. Yarış modu
  ve "yoldayım" başlangıçtan önce de çalışır; insanlar erken yola çıkar.
- **Test:** saat önerisi, geçmiş saatin yarına kayması, gün yazısı; oluşturma ekranında saat
  seçimi ve belgedeki başlangıç/bitiş; listede "Starts …"; arka planda tek hatırlatma ve
  yalnız kabul edilen buluşma için.

### D154 — Çevrimdışı bölgelere semt adı
- **Neden:** indirilen bölgeler "Konumumun çevresi" ya da "Haritada seçilen bölge" diye
  listeleniyordu. İki üç bölge olunca hangisinin nere olduğu anlaşılmıyordu.
- **Karar:** indirme başlarken bölgenin merkezi için Photon ters araması (`/reverse`,
  anahtarsız); ad "ilçe, il": "Kadıköy, İstanbul", "Altındağ, Ankara". İlçe yoksa semt; ikisi de
  yoksa ülke. 4 sn'de yanıt gelmezse ya da ağ yoksa eski ad kalır.
- **Gizlilik:** servise giden nokta yer aramadaki gibi ~1 km'ye yuvarlanır (D56); gizlilik
  politikasındaki Photon maddesine eklendi.
- **Test:** Photon yanıtından ad (gerçek iki yanıt örneğiyle), ekranda adla listelenme.

### D155 — Güncellemeden sonra "Yenilikler"
- **Neden:** yeni özellikler (kısayollar, ileri saatli buluşma, çevrimdışı harita) bilinmezse
  kullanılmaz. Demo sık güncelleniyor; test eden kişi neyin geldiğini uygulamada görmeli.
- **Karar:**
  - Uygulama yeni bir sürüme geçince ana ekranda bir kez "Yenilikler" penceresi: son gelen
    en çok 6 özellik, emoji + başlık + tek cümle. "Harika" ile kapanır.
  - Ayarlar → **Yenilikler** ile istenince tekrar açılır.
  - İlk kurulumda çıkmaz: açılışta (arayüz kurulmadan) karşılamayı bitirmemiş kullanıcı için
    sürüm "görüldü" yazılır. Karşılamayı bitirmiş ama kaydı olmayan kullanıcı (bu özellikten
    önceki sürümden güncelleyen) ilk açılışta görür.
  - Sürüm `APP_VERSION` derleme değişkeninden (CI demo ve mağaza derlemesi verir). Yerel ve
    test derlemesinde boş: pencere hiç çıkmaz, uçtan uca testler etkilenmez.
  - Liste kodda (`whatsNewItems`): yeni bir özellik eklenince başa bir satır, en eskisi çıkar.
- **Test:** ilk kurulum, güncelleyen eski kullanıcı, yerel derleme; liste dolu; pencere açılır
  ve kapanır.

### D156 — Buluşmayı paylaş
- **Neden:** buluşmaya Arkada'yı kullanmayan biri de gelebilir; noktayı ayrıca yazıp
  göndermek zahmetli.
- **Karar:** buluşma ayrıntısında üstte **Paylaş**: telefonun paylaşım menüsüyle "Buluşalım:
  Moda sahil · Başlangıç: bugün 19:00 · Google Maps bağlantısı" (koordinatla, D52'deki gibi).
  Yalnız kullanıcı dokununca; uygulama kimseye kendiliğinden göndermez. Davet bağlantısı değil:
  alan kişi buluşmaya katılmaz, yalnız yeri görür.
- **Test:** paylaşılan metnin biçimi (başlangıçlı ve başlangıçsız).

### D157 — Açık kaynak lisansı: MIT
- **Neden:** repo herkese açıktı ama lisanssızdı (D78: tüm hakları saklı). Lisanssız kod hukuken
  açık kaynak sayılmaz: kimse kopyalayamaz, değiştiremez, katkı da veremez. Açık kaynak destek
  programlarına başvuru için de OSI onaylı bir lisans gerekiyor.
- **Karar:** MIT. En kısa ve en yaygın serbest lisans; Flutter ekosisteminde de çoğunluk bu.
  Apache-2.0'ın ek patent maddesi bu proje için gerekli görülmedi. GPL gibi "aynı lisansla
  paylaş" şartı istenmedi: amaç, gizliliğe saygılı konum uygulamaları için başkalarının rahatça
  kullanabileceği bir örnek olmak.
- **Telif sahibi:** "Parziimal and Arkada contributors" (GitHub hesabı; gerçek ad yazılmadı).
- **Kapsam dışı:** Nunito yazı tipi (OFL 1.1), OpenStreetMap verisi (ODbL), OpenFreeMap/OpenMapTiles
  karoları ve paket bağımlılıkları kendi lisanslarıyla kalır (README §13).
- **Geri alınamaz:** bu sürüme kadarki kod MIT ile dağıtılmış sayılır. İleride lisans
  değiştirilse bile önceki sürümler MIT kalır. D78'in lisans maddesinin yerine geçer.

