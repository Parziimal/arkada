# Kararlar (DECISIONS)

Her önemli karar, gerekçesiyle. En yenisi en altta.

### D1 — Mevcut private repo kullanıldı
`Parziimal/arkada-takip` zaten private olarak mevcuttu ve oturuma bağlıydı; yeni repo açmak yerine
bu kullanıldı. Çalışma dalı: `ccr-08a1e7d4-np27ef`.

### D2 — Flutter SDK kaynağı
Bulut ortamında `dl.google.com` erişime kapalı olduğu için Android SDK resmî yoldan indirilemedi.
Flutter 3.41.6 + Android SDK 36 içeren `instrumentisto/flutter:3.41.6` Docker imajından SDK dosyaları
çıkarıldı. Senin makinende normal `flutter` kurulumu kullanılır; bunun projeye etkisi yok.

### D3 — Uygulama kimliği
`applicationId` / bundle id: `com.arkadatakip.app`. Gerçek Firebase'e geçerken Firebase konsolunda bu
kimlikle Android/iOS uygulaması eklenmeli. minSdk 23 (Firebase ve geolocator gereksinimi).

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
`distanceFilter` kullanılır.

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
Firebase Emulator HTTP (şifresiz) konuştuğu için `android:usesCleartextTraffic="true"` açık.
Harita, ORS ve gerçek Firebase zaten HTTPS. Mağazaya çıkmadan önce kaldırılmalı ya da
`network_security_config` ile sadece emulator IP'sine daraltılmalı (BLOCKERS'ta).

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
İkinci APK telefonda "Uygulama yüklenmedi" dedi. Sebep: CI her çalıştırmada yeni bir makinede,
o makinenin rastgele ürettiği debug anahtarıyla imzalıyordu; Android aynı paket adına farklı
imzalı bir güncellemeyi reddeder (`INSTALL_FAILED_UPDATE_INCOMPATIBLE`). Telefondaki eski
"Arkada"nın anahtarı artık yeniden üretilemez. Bu yüzden CI'ın demo APK'sı
`ARKADA_DEMO_APP=true` ile ayrı bir kimlik ve "Arkada Demo" adıyla derleniyor: eski uygulama
silinmese bile yanına kurulur. Normal derlemeler (`flutter run/build`, gerçek Firebase) yine
`com.arkadatakip.app` kullanır; Firebase'e kayıtlı paket adı değişmez.
Ayrıca sürüm kodu = CI çalıştırma numarası (her APK bir öncekinin üstüne güncelleme olarak kurulur).

### D27 — Sabit imza anahtarı: CI önbelleği (+ isteğe bağlı gizli değişkenler)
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
- Avatarlar ~24 dp yerine ~37 dp (Zenly'deki gibi belirgin, parmakla rahat dokunulur).

### D32 — Emülatör testinde iki GPU modu ve gerçek dokunuşlar
GitHub makinesinde GPU yok; emülatör yazılımsal GPU kullanıyor ve iki modun da farklı bir
kusuru var (gerçek telefonda ikisi de görülmez):
- `-gpu swangle` (SwiftShader + ANGLE): avatarlar ve sokak/mahalle adları ekranda çiziliyor;
  ama uygulama arka plandan dönünce emülatörün EGL katmanı `EGL_BAD_MATCH` verip haritayı boş
  bırakıyor.
- `-gpu swiftshader_indirect`: arka plandan dönüş doğru çiziliyor; ama MapLibre'nin yazı/simge
  katmanları ekrana hiç çizilmiyor (sorgu sonuçları doğru).
Bu yüzden ana iş (kurulum, izin akışı, mock akışlar, release APK) `swangle` ile, Firebase
emulator işi `swiftshader_indirect` ile koşuyor ve "arka plandan dönünce harita yeniden
çiziliyor mu" kontrolü ekran görüntüsünün piksel analiziyle ikinci işte zorunlu, ilkinde bilgi
amaçlı. Haritaya dokunma ve uzun basma testleri `adb shell input` ile gerçek Android
dokunuşlarıyla yapılıyor (sahte test dokunuşlarının zaman damgası 0 olduğu için yerel harita
onları uzun basma sanıyordu); gerçek dokunuş olmazsa zaman damgalı sahte dokunuşa düşülüyor.
