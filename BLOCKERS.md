# Engeller ve geçici çözümler (BLOCKERS)

Henüz çözülemeyen ya da gerçek cihaz, gerçek Firebase projesi veya hesap gerektirdiği için
doğrulanamayan konular. Her birinin yanında kurulan geçici çözüm (varsa) yazıyor.
🧑 işareti hesap sahibinin elle yapacağı adımı gösterir (konsol, mağaza, cihaz).

## 1. Testler gerçek telefonda değil, Android emülatöründe
- **Durum:** Geliştirme makinesinde KVM olmadığı için emülatör GitHub Actions'ta açılıyor (Android 14).
  Her push'ta uygulama orada gerçekten kurulup kullanılıyor: kurulum/güncelleme, gerçek izin
  pencereleri, gerçek GPS, haritanın ekranda çizildiği (ekran görüntüsünün piksel analizi),
  avatarlar, 3B binalar, navigasyon, buluşmalar, gerçek dokunuş/uzun basma, arka planda paylaşım,
  arka plandan dönüş (README > Testler). Ekran görüntüleri her çalıştırmanın artifact'ında.
- **Kalan risk:** Üreticiye özel pil tasarrufu (Xiaomi, Huawei, Samsung vb.) arka planda paylaşımı
  durdurabilir; telefonda uygulamayı pil kısıtlamasından muaf tutmak gerekir. Emülatörün GPU'su
  yazılımsal: gerçek telefonda renkler aynı, akıcılık daha iyi olmalı. Görsel bir ayar gerekirse
  `lib/core/map_style/map_style.dart` içindeki `PastelPalette` tek yerden değişir.
- **Pil (D59):** arka planda dinleyicilerin kapanması ve GPS sapmasına dayanıklı hareketsizlik
  testlerle doğrulandı. Gerçek pil tüketimi ölçülemedi (gerçek telefon + Battery Historian
  gerekir).
  - En büyük kalan kazanç, hareketsizken GPS'i "dengeli güç"e indirmek. Ertelendi: Android 12+'da
    arka planda akış yeniden kurulamıyor (D35), yerli kodla telefonda denenmesi gerekiyor.
  - Geçici durum: GPS hep yüksek doğrulukta. Yükleme ve dinleme tarafı zaten seyreltildi.
- **Harita gömme modu (DECISIONS D36):** Android'de harita Hybrid Composition ile gömülü. Bir
  telefonda haritada beklenmedik bir çizim sorunu görülürse eski modlarla derlenebilir:
  `--dart-define=MAP_VIEW=texture` (TextureView) ya da `MAP_VIEW=virtual` (sanal ekran).

## 2. iOS: simülatörde derleniyor; gerçek iPhone için imza gerekiyor
- **Yapılan:** CI'daki iOS işi (macOS) uygulamayı iPhone simülatörü için derleyip uçtan uca testi
  çalıştırıyor (her push'ta; açık repoda macOS dakikaları ücretsiz, D83). İlk tam geçiş CI #42
  (12.12.2026; 68 denetim).
  Info.plist izin açıklamaları (TR/EN), `UIBackgroundModes: location`, bundle id
  `app.arkada`, en düşük iOS 15.5 (Xcode projesinde; eklentiler Swift paketi, D82, D84).
- **Kalan:** Gerçek iPhone'a kurmak için Apple geliştirici hesabı ve imzalama (Xcode → Signing &
  Capabilities) gerekiyor. iOS'ta test sürücüsünün dokunuşları yerel haritaya (UIKit) ulaşmadığı
  için haritaya dokunma/uzun basma iOS'ta elle denenmeli (akışın geri kalanı testte).
  Simge kısayolu (D152) uygulama tamamen kapalıyken seçilirse ekranı açması, motorun sahneden
  önce kurulmasına bağlı; simülatör testinde kısayol seçilemiyor, gerçek iPhone'da denenmeli
  (olmazsa uygulama haritada açılır, ikinci dokunuş çalışır).
  Arka planda paylaşırken iOS'un konum güncellemelerini kendiliğinden durdurması kapatıldı
  (DECISIONS D35): paylaşım donmaz ama pil tüketimi gerçek iPhone'da ölçülmedi.

## 3. Şifresiz giriş (D47): SMS için Blaze, bağlantı için tek seferlik kurulum
- **mock modu:** SMS kodu her zaman `123456`. E-posta bağlantısı bellekte tutulur ve "Demo"
  düğmesiyle açılır.
- **emulator modu:** SMS ya da e-posta gitmez. Kod ve bağlantı emülatörde tutulur; "Demo"
  düğmeleri bunları emülatörün REST ucundan alır. CI'daki Firebase emulator testi e-posta
  bağlantısıyla gerçek bir hesap açıyor.
- **gerçek Firebase:**
  - **E-posta bağlantısı** Spark'ta ücretsiz. Konsolda "Email link" açılmalı (README §5).
  - Bağlantının uygulamayı doğrudan açması için hosting'e `assetlinks.json` yüklenmeli
    (`ANDROID_CERT_SHA256`). Yoksa bağlantı tarayıcıda açılır ve kopyala-yapıştır gerekir.
    Bu yol test edildi; App Links doğrulaması gerçek projede test edilmedi.
  - **SMS kodu** Blaze planı ister (Türkiye'de SMS başına yaklaşık 0,03 $). Ayrıca:
    - Android'de SHA-1/SHA-256 eklenmeli (Play Integrity).
    - iOS'ta APNs anahtarı gerekir.
    - SMS region policy yalnız +90'a izin vermeli, bütçe uyarısı kurulmalı.
    - Spark'ta uygulama "Telefonla giriş şu an kullanılamıyor, e-postanla dene" der.
  - **iOS:** e-posta bağlantısının uygulamayı açması için Universal Links (Associated Domains
    ve Apple geliştirici hesabı) gerekir. O zamana kadar iOS'ta kopyala-yapıştır.
- **Hesap silmede yeniden doğrulama (D135):** Auth emülatörü "yakın zamanda giriş" kontrolü
  yapmadığı için çıkış yapmadan doğrulama akışı CI'da gerçek Firebase'le denenemiyor (mock ve
  birim testleriyle sınanıyor). İlk gerçek projede 🧑: giriş yaptıktan 5 dk sonra
  "Hesabımı sil" → Doğrula → e-postadaki bağlantı → silme onayı gelmeli.

## 4. Uygulama tamamen kapatılınca paylaşım durur
- Android'de ön plan servisi + bildirim, iOS'ta arka plan konum modu ile uygulama **arka plandayken**
  paylaşım sürüyor. Kullanıcı uygulamayı görev listesinden kaydırıp kapatırsa paylaşım duruyor.
- Bunu aşmak için ayrı bir "headless" servis veya iOS'ta önemli konum değişikliği izleme gerekir;
  ilk sürüm için kapsam dışı bırakıldı.
- Aynı sınır bildirimler için de geçerli (D149): istek, davet, mesaj ve dürt bildirimini
  uygulamanın kendisi gösteriyor. Uygulama çalışmıyorsa bildirim gelmez. Gerçek anlık bildirim
  Blaze + Cloud Functions + FCM ister (GELISTIRME_PLANI §5.1).

## 5. Çevrimdışı harita: bölge indirme var (D151), şehir dosyası yok
- ✅ Ayarlar → Çevrimdışı harita: bulunduğun yerin ya da haritada baktığın yerin
  ≈ 20 × 20 km'si telefona iner (D151, D152).
  İnternetsiz harita gerçek telefonda uçak modunda denenmeli (CI yalnız indirmenin
  tamamlandığını doğruluyor).
- `TILE_SOURCE=pmtiles://file:///...` ile PMTiles arşivi kullanılabiliyor (MapLibre Native `pmtiles://` destekler).
- Türkiye `.pmtiles` dosyası (OpenMapTiles şemasında, yüzlerce MB) repoya/APK'ya gömülmedi.
  Fontlar (glyph) hâlâ çevrimiçi. Adımlar README > "Çevrimdışı harita".

## 5b. Davet bağlantısı: uygulamayı doğrudan açması için kurulum gerekiyor (D63)
- **Durum:** Davet bağlantısı (`https://<proje>.web.app/i/<kod>`) ve QR kodu çalışıyor; açan kişi
  sahibine istek gönderiyor. Testler ve kurallar yerelde doğrulandı.
- **Android:** bağlantının tarayıcı yerine doğrudan uygulamada açılması için Hosting'de
  `/.well-known/assetlinks.json` gerekiyor (e-posta giriş bağlantısıyla aynı dosya;
  `ANDROID_CERT_SHA256` ile üretilir, README §5).
  - **Geçici çözüm:** dosya yoksa bağlantı tarayıcıda davet sayfasını açar. Oradaki
    "Arkada'da aç" düğmesi `arkada://i/<kod>` ile uygulamayı açar.
- **iOS:** Universal Links için Apple geliştirici ekibi ve "Associated Domains" yetkisi gerekiyor
  (BLOCKERS §2). Şimdilik yalnız `arkada://` şeması var: davet sayfasındaki düğme çalışır.
- **QR okuma:** uygulamada ayrı okuyucu yok; telefonun kendi kamerası bağlantıyı açıyor (kamera
  izni istemiyoruz). Kamerası QR okumayan eski telefonlarda bağlantı paylaşılır.
- **Emülatörde uçtan uca deneme:** henüz yok. Bağlantının uygulamayı açtığı E2E'ye
  `adb shell am start -d 'arkada://i/<kod>'` ile eklenebilir.

## 5c. Yarış modu: varış zamanını kişinin telefonu bildiriyor (D67)
- Varış zamanı sunucu saatiyle ve bir kez yazılıyor (kurallar zorluyor), ama "noktaya vardım"
  kararını telefon veriyor. Sahte GPS uygulamasıyla hile mümkün (arkadaşların kartında
  "konum doğrulanamadı" görünür, D133). Arkadaşlar arası eğlence olduğu için kabul edildi; sunucuda doğrulama Cloud Functions (Blaze) gerektirir.
- Uygulama tamamen kapatılmışsa (§4) ya da arka planda paylaşım kapalıysa varış, uygulama
  noktada açıldığında yazılır (gerçekte daha önce varılmış olabilir).
- Arka plan tahmini kuş uçuşu ×1,3; yol tarifi ekranı açık değilse ETA kaba.
- Yarış modu E2E'ye eklendi; ilk doğrulama repo açıldıktan sonraki ilk CI çalıştırmasında (§9).

## 6. Navigasyon: şerit bilgisi ve uygulama içi toplu taşıma yok
- ✅ Canlı yönlendirme (D147), sesli talimat (D117), dönüş okları ve yeniden rota (D119) var.
- Şerit bilgisi yok (OpenRouteService vermiyor). Toplu taşıma Google Maps'e devrediliyor (D52).

## 7. Üretim öncesi yapılması gerekenler
- ~~`android:usesCleartextTraffic="true"` kaldırılmalı/daraltılmalı~~ **Yapıldı (D39):** release'de
  HTTP yalnız emulator adreslerine; yedekleme kapalı.
- Gerçek Firebase projesinde (konsolda, bir kez):
  - Authentication → Settings → **E-posta numaralandırma koruması** açık kalsın (varsayılan).
  - Authentication → Templates → e-posta dilini Türkçe yap (giriş bağlantısı e-postası).
  - Giriş şifresiz (D47). Firebase'de "Email link" seçeneği Email/Password sağlayıcısının içinde
    olduğu için şifreyle giriş API'si de açık kalır. Uygulama şifre sormuyor.
    - Bu API'yi kullanmak isteyen biri kendi yazdığı istemciyle doğrulanmamış e-postayla hesap
      açabilir; bu, D37 öncesinde de mümkündü.
    - Böyle hesaplar arkadaş aramasında bulunamaz (doğrulanmış e-posta şartı).
    - **Password policy**'yi yine de en az 8 karakter + harf + rakam yap.
  - Kuralları ve indeksleri birlikte yükle: `npx firebase deploy --only firestore` (README §5,
    D37–D44 kuralları).
    Bu, `locations`, `meetups`, `friendRequests`, `statuses`, `invites` için **TTL politikalarını da açar** (D44,
    `firestore.indexes.json`). Gizlilik politikası bu otomatik silmeleri yazıyor.
  - Gizlilik politikası ve hesap silme sayfasını yayınla: `.env`'e `PRIVACY_CONTACT` yaz,
    `npx firebase deploy --only hosting` (README §5, D42). Play Console'da bu iki adresi gir.
  - **App Check** (D75): kod hazır; gerçek Firebase derlemesinde Android'de Play Integrity,
    iOS'ta DeviceCheck ile başlıyor. Konsol adımları 🧑 (README §5 adım 11):
    - Uygulamaları kaydet; Android için Play uygulama imzalama anahtarının SHA-256'sı, iOS
      için DeviceCheck anahtarı (`.p8`).
    - 1–2 hafta yalnız izle, sonra Firestore ve Authentication için Enforce.
    - Kaydedilene kadar istekler jetonsuz gider ve zorunluluk kapalı olduğu için geçer.
    - **Dikkat:** Enforce açıldıktan sonra Play dışından kurulan gerçek Firebase derlemeleri
      (sideload) ancak `APP_CHECK=debug` ve konsola eklenmiş debug jetonuyla çalışır.
    - App Attest yerine DeviceCheck: App Attest, Apple hesabında yetki ister. Hesap açılınca
      `AppleAppAttestWithDeviceCheckFallbackProvider`'a geçilir.
    - Gerçek projede jeton alındığı henüz denenmedi; ilk iç test derlemesinde App Check
      → APIs ekranındaki "doğrulanmış istek" sayısına bakılmalı.
  - **Crashlytics** (D73): konsolda Crashlytics → Get started. Kod hazır; toplama varsayılan
    kapalı, rıza ve Ayarlar'a göre açılıyor.
    - İlk iç test derlemesinde bir test çökmesinin konsola düştüğüne bakılmalı (gerçek proje
      ve cihaz henüz yok).
    - Dart yığınları için mağaza derlemesinde `UPLOAD_CRASHLYTICS_SYMBOLS=1` (README §5
      adım 10).
    - Play "Veri güvenliği" formu Firebase'in Crashlytics beyan sayfasıyla karşılaştırılmalı.
      Gizlilik politikasındaki "Google'da 90 gün" saklama süresi Firebase'in gizlilik
      sayfasıyla doğrulanmalı (ikisi de henüz kontrol edilmedi).
- Gizlilik politikası, rıza metni (D42) ve kullanım koşulları (D68) **taslak**: yayından önce bir
  avukata gösterilmeli.
  İletişim adresi ve (varsa) şirket/kişi adı eklenmeli.
- Uygulamadaki "Hesabımı sil", başkasının tarafında kalmış tek yönlü arkadaşlık belgesini
  (normalde oluşmaz) silemiyor (D38). Yönetici betiği bunu da temizliyor:
  `firebase/scripts/delete-user.mjs` (D76). Kendiliğinden temizlik için yine Cloud Function
  gerekir (Blaze).
- **Olay müdahalesi** (D76, `docs/OLAY_MUDAHALE.md`): 🧑 §7'deki hazırlık listesi.
  - `gcloud auth application-default login`.
  - Var olmayan bir uid ile `delete-user.mjs --project <id>` kuru çalıştırması.
  - Crashlytics hız uyarılarını açmak.
  - Belgenin bir kopyasını repodan bağımsız bir yerde tutmak.
  - KVKK bölümü taslak; avukata gösterilecekler arasında.
- Demo APK, GitHub gizli değişkenlerindeki **kalıcı anahtarla** imzalı (D48; README > "Kalıcı
  imza anahtarı"). Sürümler telefondaki Arkada Demo'nun üstüne kurulur.
  - Uygulama kimliği 11.12.2026'da `app.arkada.demo` oldu (D79): o sürüm eskisinin yanına ayrı
    bir uygulama olarak kurulur, eskisi silinebilir. Kalıcı anahtardan önceki bir APK de bir
    kerelik silinmeli.
  - Kalıcı anahtar okunamazsa derleme geçici anahtarla yapılır ama APK yayınlanmaz (D78).
  - Mağaza (Play Store) derlemesi ayrı bir yükleme anahtarıyla imzalanır (D61).
- **Mağaza derlemesi ve Play formları hazır, yükleme 🧑 (D61, D62):**
  - `scripts/release/build_store.sh` AAB'yi üretiyor. Yerelde sahte Firebase değerleri ve hata
    ayıklama anahtarıyla denendi.
  - Gerçek Firebase'le açılış ve giriş, yalnız gerçek proje kurulunca denenebilir.
  - Formların cevapları `docs/play/README.md`'de. Hesap, yükleme anahtarı, video ve ekran
    görüntüleri 🧑.
- ORS anahtarı derleme sırasında APK'ya gömülüyor (çıkarılabilir). Üretimde bir ara sunucu (proxy)
  ya da kendi OSRM sunucusu gerekir.
  - Repo açık olduğu için (D78) demo APK'yı herkes indirebilir; içindeki anahtar da herkese açık
    sayılır. Kabul edilen risk: ücretsiz anahtar, en kötü durumda günlük kota dolar ve demo düz
    çizgiye düşer. 🧑 Demo için ayrı bir ORS anahtarı; kötüye kullanılırsa
    account.heigit.org'dan yenilenip `ORS_API_KEY` gizli değişkeni güncellenir.

## 8. Geliştirme makinesinde yaşanan altyapı sorunları (çözüldü)
- `dl.google.com` başta erişilemiyordu. Flutter/Android SDK bir Docker imajından alındı, sonra ağ
  izinlerine `dl.google.com` eklendi (Gradle Google Maven ve NDK için).
- Maven Central zaman zaman 429 (hız sınırı) verdi; tekrar deneyerek çözüldü.

## 9. CI: ilk tam çalıştırma repo açılınca (D55, D78)
- **Ne oldu (10.12.2026):** özel repoda aylık ücretsiz Actions dakikası bitti, CI #37 hiç
  başlamadı. Çözüm olarak repo herkese açıldı (11.12.2026, D78): açık repolarda standart
  Actions dakikaları (Linux ve macOS) ücretsiz. İlk tam çalıştırma CI #38.
- **Çözüldü (12.12.2026):** CI #41'de Android'in tamamı geçti. 10 Aralık'tan beri bekleyen
  işler demo 0.1.41 olarak yayınlandı: normal modun kaldırılması, yer arama ve kategori
  çipleri, yol tarifi seçenekleri ve toplu taşıma, durum, GHSL bina yükseklikleri ve
  D57–D82'deki her şey.
  - Bu sürüm uygulama kimliği değiştiği için (D79) telefondaki eski **Arkada Demo**'nun
    yanına kurulur; eskisi silinebilir. Sonraki sürümler bunun üstüne kurulur (kalıcı anahtar).
- **Yerelde doğrulanan (11.12.2026):** `flutter analyze` temiz, 452 birim/widget testi geçiyor,
  63 Firebase testi geçiyor (59 kural + 4 yönetici silme betiği), normal ve demo APK
  derleniyor.
- **İlk CI çalıştırmasının doğrulayacakları (yalnız emülatörde ya da macOS'ta denenebilir):**
  - CI #36'nın bulduğu iki sorunun düzeltmesi: araç modunda yakınlık; alt sayfa animasyonu
    sırasında dokunuş. Ayrıca Levent 3B bina denetimi ve büyütülen durum rozeti.
  - Boş durum şeritleri (D64): Firebase modundaki yeni hesapların arkadaşı olmadığı için
    "Davet et" şeridi haritanın üstünde çıkar; testin dokunduğu düğmeleri örtmemeli (widget
    testlerinde örtmüyor).
  - D67–D72: yarış modu; rıza ekranında üçüncü kutu (kullanım koşulları); yeni izleyici
    şeridinin görünüp kapanması; ilerleme yazımının yeni kurallarla Firebase modunda geçmesi.
  - Crashlytics (D73): emulator modunda Firebase başlarken Crashlytics de başlıyor;
    uygulamanın açıldığını E2E gösterecek (toplama kapalı, rapor gitmez).
  - Yeni simge ve açılış ekranı (D74). Temalı simge ve bildirim simgesinin gerçek görünümüne
    telefonda bakmak 🧑.
  - App Check (D75): Android'de eklenti `activate` çağrılmadan bir şey kurmuyor; emulator
    modu etkilenmemeli.
  - Koyu tema (D77): Ayarlar'daki "Görünüm" kartı; harita ekranları açık temada. CI emülatörü
    açık modda olduğu için gece açılış ekranını görmez.
  - D78–D80: geçici imza anahtarı (yalnız gizli değişken yoksa), yalnız kalıcı anahtarla
    yayın, yeni uygulama kimliği `app.arkada.demo` (sürüm notunda bir kerelik "Uygulama
    kimliği değişti" uyarısı), `demo` etiketinin test edilen commit'e taşınması.
  - ✅ **iOS işi (CI #42'de geçti, D82):** gizlilik bildirimli, Crashlytics
    ve App Check'li ilk derleme; yeni simge ve açılış ekranı; yeni bundle id `app.arkada`.
    - App Check: iOS eklentisi DeviceCheck sağlayıcısını açılışta kendiliğinden kuruyor.
      Simülatör DeviceCheck desteklemediği için Firestore yer tutucu jetonla devam etmeli;
      emulator App Check'e bakmaz.
    - Açılış ekranı adlandırılmış renk kullanıyor (`LaunchBackground`); storyboard Xcode'suz
      düzenlendi. Derleme hata verirse `name="LaunchBackground"` sabit krem renge döndürülür.
- **Repoyu açmak ve GitHub ayarları** (ayarlar API'yle değiştirilemiyor). Hepsi yapıldı
  (11.12.2026):
  1. ✅ **Settings → General →** en altta **Danger Zone → Change repository visibility →
     Change to public.**
  2. ✅ **Settings → Actions → General:**
     - *Approval for running fork pull request workflows* → **Require approval for all
       external contributors**;
     - *Workflow permissions* → **Read repository contents and packages permissions**;
     - **Allow GitHub Actions to create and approve pull requests** kapalı.
  3. ✅ **Settings → Advanced Security** (bazı hesaplarda **Code security**):
     - **Private vulnerability reporting** → Enable (SECURITY.md bu yolu gösteriyor);
     - **Dependabot alerts** → Enable;
     - **Secret Protection** (secret scanning) ve **Push protection** → Enable.
  4. ✅ Repo adı `Parziimal/arkada` (D79, 11.12.2026). Eski adresler yeni ada yönlenir. Eski bir
     klonda: `git remote set-url origin https://github.com/Parziimal/arkada.git`.
  5. ✅ Commit geçmişinin yazarı Parziimal (D80). Eski bir klon
     `git fetch && git reset --hard origin/ccr-08a1e7d4-np27ef` ile güncellenir.
  6. İsteğe bağlı: **Actions → Caches →** `arkada-ci-keystore-v2` silinir. Silinmezse
     `old-key-cache-cleanup` işi bir gün içinde siler.
  7. ✅ **Dal koruması** (11.12.2026; API'den yazılamıyor, HTTP 403): **Settings → Rules → Rulesets → New
     ruleset → New branch ruleset.** Ad: `Ana dal`; Enforcement status: **Active**; Target
     branches → **Add target → Include default branch**. Kurallardan yalnız **Restrict
     deletions** ve **Block force pushes** işaretli kalsın → **Create.**
  8. ✅ İlk CI çalıştırması (#38) başlatıldı (11.12.2026). Sonuç (D82): kural testleri,
     analiz, birim testleri ve APK derlemesi geçti. Firebase emülatör işinde 70/72 geçti;
     kalan ikisi test akışı hatasıydı, düzeltildi. Ana işte emülatör kapandı. Betik artık
     takılmıyor ve emülatörü yeniden başlatabiliyor.
  9. CI #40 (12.12.2026, D82): kural testleri, analiz, birim testleri, APK ve firebase E2E
     işinin tamamı geçti. Ana işte emülatör `swangle` GPU modunda Flutter 3.50 ile "Illegal
     instruction" verip çöktü; ana iş de `swiftshader_indirect` moduna alındı. iOS derlemesi
     `macos-26` ile Swift paketlerini çözdü, ama gereksiz `ios/Podfile` yüzünden düştü;
     Podfile silindi.
  10. ✅ CI #41 (12.12.2026): kural testleri, analiz, birim testleri, APK, iki emülatör işi
     (ana işte 110 denetim) ve yayın geçti. Demo 0.1.41 yayınlandı (kalıcı anahtar, ORS
     çalışıyor). iOS derlemesi de geçti; iOS uçtan uca testi "Xcode build done" sonrası
     takıldı (D82): takılma bekçisi, yeniden deneme ve tanı kayıtları eklendi.
  11. ✅ CI #42 (12.12.2026): **her şey yeşil**, iOS dahil. iOS uçtan uca testi Xcode 26.6 /
     iPhone 17 simülatöründe 68 denetimin hepsini geçti; takılma olmadı. Demo 0.1.42 yayınlandı
     (uygulama kodu 0.1.41 ile aynı, yalnız CI betikleri değişti).
  12. ✅ CI #43 (12.12.2026): maplibre_gl 0.28 (D84) ile ana kol (243 denetim), Firebase kolu
     (76 denetim, uyarısız) ve iOS yeşil; demo 0.1.43 yayınlandı. Deneme kolları:
     - `main-swangle`: emülatör yine "Illegal instruction" ile çöktü (3 kez); kol kaldırıldı.
     - `main-api36`: akış testi geçti; izin ve duman testine Google "Location Accuracy"
       penceresi engel oldu (D89). Pencereye dokunma eklendi; bir tur daha deneme kolunda.
  13. CI #44 (12.12.2026, D85–D90): kural testleri, analiz, birim testleri ve APK geçti.
     Ana kolda 84 denetimden 83'ü geçti: karşılama, yarış modu, "Geliyorum", konum şeridi,
     Gece harita teması ve iki yeni piksel denetimi (koyu temada açık harita, Gece renkleri),
     release duman testindeki karşılamayı atlama dahil. Tek hata testin kendisinde: Ayarlar
     uzadığı için tema seçicisi ekran dışında kaldı, dokunuş boşa gitti. iOS'ta aynı yer
     "No element" verdi. Test artık seçiciye kaydırarak ulaşıyor.
     - `main-api36`: Location Accuracy penceresi artık kapanıyor (D89 çalıştı). Bu kez arka
       plan konumu ayar sayfası açıldı ama pencere betiğinin hiçbir kuralı eşleşmedi; "Her
       zaman izin ver"e dokunulamadı. Android 16'nın sayfasında ne yazdığı görülsün diye
       betik artık tanımadığı sistem pencerelerinin yazılarını ve ekran görüntüsünü
       kaydediyor. Kol deneme olarak kalıyor.
     - Firebase kolu: testin 5. saniyesinde uygulamanın ekranı (Activity) yeniden yaratıldı;
       test eski ekrana bağlı kalıp kare beklerken 23 dk hiç çıktı vermedi, 25 dk sınırında
       kesildi. Ana kolda aynı adım geçti; tek seferlik bir emülatör aksaklığı gibi. Artık
       takılma bekçisi var (D97): 8 dk çıktı gelmezse test durduruluyor ve bir kez baştan
       deneniyor.
     - Yerelde tam test takımında arkadaş kartı yatay ekranda 19 px taştı (D96'nın yeni
       satırı); kart artık kaydırılabiliyor.
  14. CI #45 (12.12.2026, D91–D97): **geçti, demo 0.1.45 yayınlandı.**
     - Ana kol 281 denetimin hepsi geçti: koyu tema seçicisi, iğnenin koyu çerçevesi ve
       boşluksuz damla (piksel), hesap silme dahil.
     - Firebase kolu 95/95. Hesap silindikten sonra yönetici denetimi Auth kaydını ve bütün
       verinin gittiğini doğruladı. Takılma olmadı; bekçi (D97) hiç devreye girmedi.
     - iOS 85/85.
     - `main-api36` (deneme kolu): yalnız izin testi düştü. Arka plan izni istenince bir pencere
       19:34:19'da uygulamanın önüne geçip bir saniye içinde kapandı. Pencere betiği ekrana
       2–3 sn'de bir baktığı için yazısını yakalayamadı; izin "uygulama kullanılırken" kaldı.
       Ana koldaki (API 34) aynı akış geçiyor. Android 16'da sayfanın neden kendiliğinden
       kapandığı gerçek bir telefonda denenmeli. Kol deneme olarak kalıyor.
     - **`demo` etiketi taşınamadı.** GitHub, iş akışı dosyaları varsayılan dalın ucundakinden
       farklı bir commit'e `GITHUB_TOKEN` ile etiket taşımayı reddediyor. CI #45 sürerken dala
       `ci.yml` değişikliği (D98, D99) gönderildi. APK ve notlar yine güncellendi; etiket bir
       önceki yayının commit'inde (o da bugünkü geçmişte). Bir CI sürerken iş akışı dosyası
       değiştirilmezse sonraki yayında taşınır.
  15. CI #46 (12.12.2026, D98–D104): **Android geçti, demo 0.1.46 yayınlandı; iOS düştü.**
     - Kural testleri ve yeni kapsam denetimi (D102) geçti: 1540 ifadenin hepsi denendi.
     - Analiz, 566 birim testi ve APK geçti. Yeni arm64 APK 34 MB (evrensel APK 92 MB, D98).
       Sürümde iki dosya da var; notlarda "Bu sürümde" listesi çıktı (D99). `demo` etiketi
       bu kez taşındı.
     - Ana kol ve Firebase kolu geçti: Nunito yazı tipi, rozetler, titreşim ve "Verilerimi
       indir" E2E'yi bozmadı.
     - **iOS:** harita stili yüklendi, avatarlar çizildi ama vektör karolarından hiçbir öğe
       çizilmedi (yol, bina, su, yazı = 0). Buna bağlı 12 denetim düştü. CI #45'teki iOS işi
       aynı makine görüntüsünde 50 dk önce 85/85 geçmişti. Arada haritaya dokunan bir kod
       değişikliği yok. Günlükte tile isteklerinin 200 döndüğü görülüyor; OpenFreeMap bugün
       aynı karoyu sorunsuz veriyor. Geçici bir ortam sorunu sanılıyor. Sonraki CI iOS açık
       çalıştırılıyor; tekrarlarsa ayrıca incelenecek.
     - `main-api36` (deneme kolu): yine yalnız izin testi düştü (CI #45'teki gibi).
  16. CI #47 (14.12.2026, elle, iOS açık; D105–D107): **Android geçti, demo yayınlandı; iOS
     başka bir nedenle düştü.**
     - Kural testleri, analiz, birim testleri ve APK geçti. Ana kol (89/89) ve Firebase kolu
       geçti; `demo` etiketi 72a9b89'a taşındı. Vurgu rengi (D106) ve avatar kayması (D107)
       E2E'yi bozmadı.
     - **iOS:** bu kez haritaya hiç gelinmedi. Yavaş simülatörde karşılamanın son "İleri"
       dokunuşu sayfa geçişinin ortasına denk geldi; karşılama kapanmadı, giriş ekranı
       bulunamadı. Ekran görüntüsü "Hazır mısın?" sayfasında. E2E düzeltildi: karşılama
       kapanana kadar (en çok sayfa sayısının iki katı) "İleri"ye dokunuyor. CI #46'daki boş
       karo sorunu bu yüzden bu koşuda denenemedi; bir sonraki iOS koşusunda bakılacak.
     - `main-api36`: yine yalnız izin testi.
  17. CI #48 (14.12.2026, elle, iOS açık; D108–D110): **iOS dahil hepsi geçti; demo
     yayınlandı.**
     - Kural testleri (kapsam tam), analiz, birim testleri ve APK geçti.
     - Ana kol 90/90, Firebase kolu geçti. Yeni E2E adımı "kişi kartından hızlı tepki"
       (D109) iki platformda da geçti. `demo` etiketi 087b5b6'ya taşındı.
     - **iOS 85/85.** Karşılama düzeltmesi (CI #47) işe yaradı. CI #46'daki boş karo sorunu
       tekrarlamadı: yol 947, bina 43, GHSL ile yükseltilen bina çizildi, Gece teması da
       tam. O koşudaki sorun geçici bir ortam sorunuymuş; kapatıldı.
     - `main-api36`: yine yalnız izin testi (deneme kolu, D84).
  18. CI #49 (14.12.2026, elle, iOS açık; D111–D114): **Android geçti, demo yayınlandı; iOS
     ve API 36 E2E'de birer adım düştü.**
     - Kural testleri (kapsam tam), analiz, birim testleri ve APK geçti. Ana kol 90/90,
       Firebase kolu 89/89. `demo` etiketi 369b9c2'ye taşındı.
     - **iOS 83/84:** "ayarlar + dil". Ayarlar'ın gizlilik kartı uzadı (Yerlerim, D111);
       kısa simülatör ekranında dil seçici tembel listede henüz kurulmamıştı. E2E artık
       seçiciye kaydırıyor. Ardından Bugün (D115) ve Pil (D116) satırları eklendi; Android'de
       de aynı sorun çıkacaktı.
     - **API 36:** izin testinin yanında "ayarlar açıldı (hesap silme)": arka plandan
       dönünce alt çubuktaki "Ayarlar" yazısının görünmeyen bir kopyası ağaçta kalmış,
       dokunma ona denk gelmiş. E2E artık yalnız dokunulabilir yazıyı seçiyor
       (`tapSettingsTab`).
     - Düzeltmeler CI #50'de denenecek.
  19. CI #50 (14.12.2026, push; D115–D117): **Android geçti, demo yayınlandı; iOS'ta bir adım
     düştü.**
     - Kural testleri (kapsam tam), analiz, birim testleri ve APK geçti: sesli yönlendirmenin
       Android kodu (`NavigationSpeech.kt`) derleniyor. Ana kol 92/92 ve izin akışı, Firebase
       kolu 89/89. `demo` etiketi 1a99647'ye taşındı.
     - CI #49'un iki düzeltmesi tuttu: iOS'ta "ayarlar + dil", API 36'da "ayarlar açıldı
       (hesap silme)" geçti. "Yalnız semt" adımı da üç kolda geçti.
     - **iOS:** derleme geçti, sesli yönlendirmenin Swift kodu derleniyor. E2E 86/87: "hesap
       silindi bildirimi". Test, giriş ekranı görünür görünmez bildirimi arıyordu; bildirim
       ise telefondaki kayıtlar (yerler D111, "Bugün" D115) silinince çıkıyor. Simülatörde
       bu biraz sürdü. E2E artık bildirimi 10 sn'ye kadar bekliyor.
     - **API 36:** ana E2E 92/92. Düşen yalnız bilinen izin akışı testi ("arka plan ayar
       sayfası 0 kez açıldı"; deneme kolu, CI #45'ten beri aynı, D84).
     - D118–D122 ve iOS düzeltmesi bir sonraki çalıştırmada denenecek.
  20. CI #51 (14.12.2026, elle; 8e6d2ba, D118–D122): **Her şey geçti, demo yayınlandı.**
     - Kural testleri (81, kapsam tam 1.829 ifade), analiz, birim testleri, APK geçti.
     - Android ana kol 92/92 ve izin akışı, Firebase kolu 89/89 (buluşma sohbeti ve
       kurallarıyla), iOS 87/87: CI #50'deki "hesap silindi bildirimi" düzeltmesi tuttu.
     - **API 36:** ana E2E 92/92; düşen yine yalnız bilinen izin akışı testi (D84).
     - D123–D126 (avatar kümeleme, çemberler, kare yer iğnesi, yön oku) sonraki koşuda
       denenecek; kümeleme için "avatara dokun" adımı önce Ayşe kümede mi diye bakıyor.
  21. CI #52 (14.12.2026; 3f401cb, D123–D126) ve CI #53 (84e1332, D127–D128): **İkisi de
     geçti, demo yayınlandı.**
     - CI #52: kural testleri, analiz, birim testleri, APK; Android ana kol 92/92, Firebase
       kolu 89/89 (kümeleme, çemberler, kare yer iğnesi, yön oku ile). iOS ilk denemede Flutter
       SDK indirilirken ağdan düştü (`curl` 56): altyapı sorunu, iş yeniden çalıştırıldı ve
       87/87 geçti. İş akışına "Flutter kurulamazsa bir kez daha dene" adımı eklendi.
     - CI #52'de `demo` etiketi taşınamadı (APK ve notlar güncellendi): CI sürerken dala
       `ci.yml` değişikliği gönderilmişti (CI #45'teki durum). CI #53'te 84e1332'ye taşındı.
     - CI #53: kural testleri (82, kapsam tam), Android ana kol 92/92, Firebase kolu 89/89,
       iOS 87/87 (konum kartı, yaylı alt pencereler, avatar zıplaması ile).
     - **API 36:** iki koşuda da ana E2E 92/92; düşen yine yalnız bilinen izin akışı testi
       (D84).
     - D129–D132 (harita temaları 5–10, birebir sohbet, pil rehberi, nabız dalgası) sonraki
       koşuda denenecek.
  22. CI #54 (14.12.2026, elle; 9438fd9, D129–D132): **Her şey geçti, demo yayınlandı.**
     - Kural testleri, analiz, birim testleri ve APK geçti: pil rehberinin Android kodu
       (`arkada/battery` kanalı) derleniyor.
     - Android ana kol 93/93 (yeni "pil kısıtlaması okunuyor" adımıyla), Firebase kolu 90/90,
       iOS 87/87. Harita temaları 5–10, birebir sohbet ve nabız dalgası emülatörde sorunsuz.
     - **API 36:** ana E2E 93/93; düşen yine yalnız bilinen izin akışı testi (D84).
     - `demo` etiketi 9438fd9'a taşındı. D133–D135 ve yeni E2E adımları (birebir sohbet,
       buluşma sohbeti, süreli hayalet) CI #55'te deneniyor.
  23. CI #55 (14.12.2026, push; bcfc3bf, D133–D135): **Android ana kol ve iOS geçti; Firebase
     kolunda bir adım düştü, demo yayınlanmadı.**
     - Kural testleri (87, kapsam tam), analiz, birim testleri, APK geçti. Android ana kol
       98/98 (birebir sohbet, buluşma sohbeti, süreli hayalet adımlarıyla), iOS 92/92.
     - **Firebase kolu 94/95:** "birebir mesaj gönderildi". Uygulama doğru çalıştı; test
       Ayşe'nin sohbet dizinini (`users/u_ayse/threads/u_demo`) benim adıma okumaya
       çalışıyordu, kurallar dizini yalnız sahibine okutuyor (doğrusu bu). Test artık kendi
       dizinimi okuyor: iki taraf aynı toplu yazımda, benimki sunucudaysa onunki de.
     - **API 36:** ana E2E 98/98; düşen yine yalnız bilinen izin akışı testi (D84).
     - Düzeltme ve D136–D140 CI #56'da denenecek.
  24. CI #56 (15.12.2026, push; 44f11d0, D136–D140): **Android ana kol ve iOS geçti; Firebase
     kolunda gerçek bir uygulama hatası çıktı, demo yayınlanmadı.**
     - Kural testleri (88, kapsam tam), gitleaks geçmiş taraması (sızıntı yok), analiz,
       birim testleri, APK geçti. SHA'ya sabitlenen eylemler (D140) sorunsuz çalıştı.
     - Android ana kol 101/101 ("durumumu kimler görsün" adımlarıyla), iOS 95/95.
     - **Firebase kolu:** buluşma sohbetinde mesaj gönderildikten hemen sonra ekrandan
       çıkılınca uygulama, kapanmış ekranın metin kutusunu temizlemeye çalıştı
       ("TextEditingController was used after being disposed"). Gerçek Firebase'de
       gönderimin onayı gecikir, kullanıcı o arada çıkarsa aynısı telefonda da olur.
       Düzeltildi: gönderim bitince ekran hâlâ açık mı diye bakılıyor (sohbet yazma kutusu,
       giriş ve kimlik doğrulama ekranlarındaki demo gelen kutusu). Yeni birim testi
       düzeltmesiz düşüyor, düzeltmeyle geçiyor.
     - **API 36:** ana E2E 101/101; düşen yine yalnız bilinen izin akışı testi (D84).
     - Aynı türden açıklar (arkadaş arama/istek, dürt, hesap silmede yerel kayıtlar) kodda
       tarandı ve düzeltildi (D141). Sohbet düzeltmesi CI #57'de, öbürleri sonraki CI'da.
  25. CI #57 (15.12.2026, push; 2e8eff3, sohbet düzeltmesi): **iOS geçti; Firebase kolunda bir
     test zamanlaması düştü, demo yayınlanmadı.**
     - Kural testleri, analiz, birim testleri, APK geçti. iOS 95/95.
     - **Firebase kolu 97/98:** CI #56'daki çökme düzeldi (buluşma sohbetinden hemen çıkmak
       artık sorunsuz). Düşen adım "mesaj sohbette görünüyor": mesaj sunucuya ulaştı ve ekranda
       da görünüyordu (denetim noktası görüntüsü), ama sunucu onayı ilk denemede geldiği için
       test ekran bir kare çizmeden baktı. Test artık 5 sn'ye kadar bekliyor.
     - Android ana kol ve API 36, yeni CI başlatıldığı için yarıda kaldı.
     - D141–D143 ve E2E düzeltmesi CI #58'de deneniyor; Firebase kolunda yeni bir adım da var:
       gerçek çevrimdışı sohbet (D142).
  26. CI #58 (15.12.2026, push; c35fcdd, D141–D143): **Her şey geçti, demo yayınlandı.**
     - Kural testleri, analiz, birim testleri ve APK geçti.
     - Android ana kol 101/101, Firebase kolu 100/100, iOS 95/95.
     - Firebase kolunda gerçek çevrimdışı sohbet (D142): `disableNetwork()` iken mesaj
       gönderildi, yazma kutusu açıldı ve temizlendi; bağlantı gelince mesaj sunucuya ulaştı.
     - **API 36:** ana E2E 101/101; düşen yine yalnız bilinen izin akışı testi (D84).
     - `demo` etiketi c35fcdd'ye taşındı. Sonraki iki küçük değişiklik (toplu yazımların aynı
       anda başlaması, navigasyonda ilerlemenin kuyruğu şişirmemesi) bir sonraki CI'da denenecek.
  27. CI #59 (15.12.2026, elle; b1081bd, D142 eki): **Her şey geçti, demo yayınlandı.**
     - Kural testleri, analiz, birim testleri, APK geçti. Android ana kol 101/101, Firebase
       kolu 100/100 (çevrimdışı sohbet dahil), iOS 95/95.
     - **API 36:** ana E2E 101/101; düşen yine yalnız bilinen izin akışı testi (D84).
     - `demo` etiketi b1081bd'ye taşındı. D143 eki (arkadaşlıktan çıkarma, isim, engel
       kaldırmada ret bildirimi) CI #60'ta deneniyor.
  28. CI #60 (15.12.2026, elle; 5ee5c7b, D143 eki): **Ana kollar geçti, demo yayınlandı.**
     - Kural testleri, analiz, birim testleri, APK geçti. Android ana kol 101/101, Firebase
       kolu 100/100, iOS 95/95. `demo` etiketi 5ee5c7b'ye taşındı.
     - **API 36:** ana E2E 101/101; bilinen izin akışı testinin (D84) yanında bu kez kurulum
       denetimleri de düştü. Neden uygulama değil emülatör: kurulum bölümü sırasında
       emülatörün sistem servisleri bir an çöküp yeniden başladı ("Broken pipe", ardından
       "Can't find service: package"). Ana kolda aynı denetimler geçti.
     - **Önlem:** `scripts/ci/e2e.sh` kurulumda bu servis hatalarını görünce paket
       yöneticisinin gelmesini (en çok ~60 sn) bekleyip bir kez daha deniyor. İmza ya da sürüm
       hatası gibi gerçek sonuçlar olduğu gibi raporlanıyor (yerelde sahte adb ile denendi).
  29. CI #61 (15.12.2026, push; 86683d0, kurulum yinelemesi): **Her şey geçti, demo yayınlandı.**
     - Kural testleri, analiz, birim testleri, APK geçti. Android ana kol 101/101, Firebase
       kolu 100/100, iOS 95/95. `demo` etiketi 86683d0'a taşındı.
     - **API 36:** kurulum ve güncelleme denetimleri yeniden geçti; ana E2E 101/101. Düşen
       yine yalnız bilinen izin akışı testi (D84).
  30. 🧑 **Repo açıklaması (About), ana sayfa ve konu etiketleri** (D144): oturumun ağ geçidi
     repo ayarı yazımını engelliyor (HTTP 403). Hazır metin ve etiketler
     [docs/YAPILACAKLAR.md](docs/YAPILACAKLAR.md) adım 0'da; About ⚙️ ile yapıştırılır.
  31. CI #62 (15.12.2026, push; 75a4a20, D144): **Her şey geçti, demo yayınlandı.**
     - Kural testleri, analiz, birim testleri, APK, Firebase kolu ve iOS geçti. `demo`
       etiketi 75a4a20'da.
     - Yeni sürüm notu düzgün görünüyor: slogan, demo açıklaması, kurulum, "Neler
       deneyebilirsin?", doğrulama; commit listesi katlanır "Geliştirici notları"nda.
     - **API 36:** ana E2E 101/101; düşen yine yalnız bilinen izin akışı testi (D84).
  32. CI #63 (15.12.2026, push; 79b3dc9, D145): **Android kolları geçti, demo yayınlandı.**
     - Ana kol 101/101, Firebase kolu 100/100. API 36: ana E2E 101/101, yine yalnız bilinen
       izin akışı testi (D84).
     - **iOS:** ilk denemede açılıştaki karo denetimleri düştü (roads=0; aynı koşunun gece
       teması bölümünde karolar çiziliydi). Yalnız iOS işi yeniden çalıştırıldı: 95/95.
       macOS makinesinde ilk karoların geç gelmesi; kodla ilgisi yok.
     - **Ölçüm (D145):** yeni buluşma duruma 12–350 ms'de geldi, haritada 2,1–2,6 sn'de
       bulundu (ilk yoklama 2 sn'lik sabit beklemeden sonra). Eski ~15 sn gecikme yok.
  33. CI #64 (16.12.2026, push; 136b171, D146): **Her şey geçti, demo yayınlandı.**
     - Ana kol, Firebase kolu, iOS geçti. API 36: ana E2E 101/101, yine yalnız bilinen izin
       akışı testi (D84).
     - Sürüm başlığı artık `Arkada Demo 0.1.64 · 16.12.2026 · son doğrulanmış sürüm`.
  34. CI #65 (16.12.2026, push; 64b1d39, D147–D148): **Her şey geçti, demo 0.1.65 yayınlandı.**
     - Firebase kolu ilk denemede emülatör imajı indirilirken düştü ("Premature EOF", test
       başlamadı); tek iş yeniden çalıştırıldı, 102/102 geçti.
     - Ana kol 103/103, iOS geçti. API 36: ana E2E 103/103, yine yalnız bilinen izin akışı
       testi (D84).
     - Yeni kontroller iki Android kolunda da geçti: "Başlat canlı yönlendirmeyi açtı (bant +
       Bitir)" ve "Bitir önizlemeye döndü, rota haritada kaldı".
  35. CI #69 (17.12.2026, push; b81adb9, D149–D151): **Android'de çevrimdışı indirme takıldı.**
     - iOS 100/100 (çevrimdışı bölge 7,4 MB indi, listelendi, silindi), Firebase kolu geçti.
     - İki Android kolunda tek hata: çevrimdışı bölge 90 sn'de inmedi. Günlükte
       `Mbgl-HttpRequest: Unable to parse resourceUrl file:///…/arkada_offline_style.json`:
       Android MapLibre indirmede `file://` stil adresini açamıyor. Düzeltme: Android'de
       OpenFreeMap'in kendi stili (aynı karo ve yazı tipi adresleri), D151. API 36'da ayrıca
       bilinen izin akışı testi (D84).
  36. CI #70 (17.12.2026, push; dd4d05d): **düzeltme doğrulandı, demo 0.1.70 yayında.**
     - Android main ve API 36'da çevrimdışı bölge indi (7,5 MB, tamam), listelendi, silindi.
     - API 36 ana E2E 106/0; tek hata yine bilinen izin akışı testi (D84). iOS, Firebase, kurallar geçti.
  37. CI #72 (17.12.2026, push; fc6d81c, D152–D153): **yeşil, demo 0.1.72 yayında.** CI #71
     yerine geçtiği için iptal edildi. Android ve iOS'ta simge kısayolu kodu derlendi; iOS, Android
     main ve Firebase kolları geçti; API 36'da tek hata bilinen izin akışı testi (D84, ana E2E
     106/0). D154–D156 sonraki çalıştırmada doğrulanır.
  38. CI #73 (17.12.2026, elle başlatıldı; f774577, D154–D156): **yeşil, demo 0.1.73 yayında.**
     iOS, Android main ve Firebase kolları geçti; API 36'da tek hata bilinen izin akışı testi
     (D84, ana E2E 106/0).
- **CI'ı elle başlatmak:** Actions → **CI** → **Run workflow** → dal `ccr-08a1e7d4-np27ef`. Son
  commit test edilir, geçerse APK yayınlanır.
