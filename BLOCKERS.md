# Engeller ve geçici çözümler (BLOCKERS)

Gerçekten çözülemeyen ya da bu ortamda doğrulanamayan konular. Her birinin yanında kurulan
geçici çözüm (varsa) yazıyor.

## 1. Testler gerçek telefonda değil, Android emülatöründe
- **Durum:** Bulut ortamında KVM olmadığı için emülatör GitHub Actions'ta açılıyor (Android 14).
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
  çalıştırıyor (commit mesajında `[ios]` ile; macOS dakikaları pahalı olduğu için her push'ta değil).
  Info.plist izin açıklamaları (TR/EN), `UIBackgroundModes: location`, bundle id
  `app.arkada`, Podfile `platform :ios, '15.0'`.
- **Kalan:** Gerçek iPhone'a kurmak için Apple geliştirici hesabı ve imzalama (Xcode → Signing &
  Capabilities) gerekiyor. iOS'ta test sürücüsünün dokunuşları yerel haritaya (UIKit) ulaşmadığı
  için haritaya dokunma/uzun basma iOS'ta elle denenmeli (akışın geri kalanı testte).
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

## 4. Uygulama tamamen kapatılınca paylaşım durur
- Android'de ön plan servisi + bildirim, iOS'ta arka plan konum modu ile uygulama **arka plandayken**
  paylaşım sürüyor. Kullanıcı uygulamayı görev listesinden kaydırıp kapatırsa paylaşım duruyor.
- Bunu aşmak için ayrı bir "headless" servis veya iOS'ta önemli konum değişikliği izleme gerekir;
  ilk sürüm için kapsam dışı bırakıldı.

## 5. Çevrimdışı harita: sadece yapı hazır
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
- **Emülatörde uçtan uca deneme:** yok (kota). İlk CI çalıştırmasında bağlantının uygulamayı
  açtığı `adb shell am start -d 'arkada://i/<kod>'` ile denenebilir.

## 5c. Yarış modu: varış zamanını kişinin telefonu bildiriyor (D67)
- Varış zamanı sunucu saatiyle ve bir kez yazılıyor (kurallar zorluyor), ama "noktaya vardım"
  kararını telefon veriyor. Sahte GPS uygulamasıyla hile mümkün. Arkadaşlar arası eğlence
  olduğu için kabul edildi; sunucuda doğrulama Cloud Functions (Blaze) gerektirir.
- Uygulama tamamen kapatılmışsa (§4) ya da arka planda paylaşım kapalıysa varış, uygulama
  noktada açıldığında yazılır (gerçekte daha önce varılmış olabilir).
- Arka plan tahmini kuş uçuşu ×1,3; yol tarifi ekranı açık değilse ETA kaba.
- Uçtan uca (emülatör) testi CI kotası dönünce eklenecek (13 Aralık).

## 6. Sesli/adım adım navigasyon yok
- Rota, kalan mesafe, tahmini varış süresi ve (ORS varsa) sıradaki talimat metni var. Sesli yönlendirme
  ve şerit bilgisi yok.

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
    - Gerçek projede jeton alındığı bu ortamda denenemedi; ilk iç test derlemesinde App Check
      → APIs ekranındaki "doğrulanmış istek" sayısına bak.
  - **Crashlytics** (D73): konsolda Crashlytics → Get started. Kod hazır; toplama varsayılan
    kapalı, rıza ve Ayarlar'a göre açılıyor.
    - İlk iç test derlemesinde bir test çökmesinin konsola düştüğüne bak. Bu ortamda gerçek
      proje ve cihaz yok.
    - Dart yığınları için mağaza derlemesinde `UPLOAD_CRASHLYTICS_SYMBOLS=1` (README §5
      adım 10).
    - Play "Veri güvenliği" formunu Firebase'in Crashlytics beyan sayfasıyla karşılaştır.
      Gizlilik politikasındaki "Google'da 90 gün" saklama süresini Firebase'in gizlilik
      sayfasıyla doğrula. İkisi de bu ortamdan açılamadı.
- Gizlilik politikası, rıza metni (D42) ve kullanım koşulları (D68) **taslak**: yayından önce bir
  avukata gösterilmeli.
  İletişim adresi ve (varsa) şirket/kişi adı eklenmeli.
- Uygulamadaki "Hesabımı sil", başkasının tarafında kalmış tek yönlü arkadaşlık belgesini
  (normalde oluşmaz) silemiyor (D38). Yönetici betiği bunu da temizliyor:
  `firebase/scripts/delete-user.mjs` (D76). Kendiliğinden temizlik için yine Cloud Function
  gerekir (Blaze).
- **Olay müdahalesi** (D76, `docs/OLAY_MUDAHALE.md`): 🧑 §7'deki hazırlık listesi.
  - `gcloud auth application-default login` yap.
  - Var olmayan bir uid ile `delete-user.mjs --project <id>` kuru çalıştırmasını dene.
  - Crashlytics hız uyarılarını aç.
  - Belgenin bir kopyasını repodan bağımsız bir yerde tut.
  - KVKK bölümü taslak; avukata gösterilecekler arasında.
- Demo APK, GitHub gizli değişkenlerindeki **kalıcı anahtarla** imzalı (D48; README > "Kalıcı
  imza anahtarı"). Bundan sonraki sürümler telefondaki Arkada Demo'nun üstüne kurulur.
  - Kalıcı anahtardan önceki (CI önbellek anahtarıyla imzalı) bir APK yüklüysen bir kerelik
    silip kurman gerekir.
  - Kalıcı anahtar okunamazsa derleme geçici anahtarla yapılır ama APK yayınlanmaz (D78).
  - Mağaza (Play Store) için yine kendi yükleme anahtarın gerekir.
- **Mağaza derlemesi ve Play formları hazır, yükleme senin elinde (D61, D62):**
  - `scripts/release/build_store.sh` AAB'yi üretiyor. Yerelde sahte Firebase değerleri ve hata
    ayıklama anahtarıyla denendi.
  - Gerçek Firebase'le açılış ve giriş, yalnız gerçek proje kurulunca denenebilir.
  - Formların cevapları `docs/play/README.md`'de. Hesap, yükleme anahtarı, video ve ekran
    görüntüleri 🧑.
- ORS anahtarı derleme sırasında APK'ya gömülüyor (çıkarılabilir). Üretimde bir proxy ya da kendi OSRM sunucun önerilir.
  - Repo açık olduğu için (D78) demo APK'yı herkes indirebilir; içindeki anahtar da herkese açık
    sayılır. Kabul edilen risk: ücretsiz anahtar, en kötü durumda günlük kota dolar ve demo düz
    çizgiye düşer. 🧑 Demo için ayrı bir ORS anahtarı kullan; kötüye kullanılırsa
    account.heigit.org'dan yenile ve `ORS_API_KEY` gizli değişkenini güncelle.

## 8. Bu ortamda yaşanan altyapı sorunları (çözüldü)
- `dl.google.com` başta kapalıydı. Flutter/Android SDK bir Docker imajından alındı, sonra ortamın ağ
  izinlerine `dl.google.com` eklendi (Gradle Google Maven ve NDK için).
- Maven Central zaman zaman 429 (hız sınırı) verdi; tekrar deneyerek çözüldü.

## 9. GitHub Actions dakika kotası doldu: CI ve yeni sürüm bekliyor (D55)
- **Durum (10.12.2026):** CI #37 hiç başlamadı. GitHub, aylık ücretsiz dakikanın bittiğini bildirdi.
  - Özel repolarda ücretsiz plan ayda 2.000 dakika veriyor. 8–10 Aralık'taki yoğun çalışmada
    doldu.
  - Bu yüzden 10 Aralık öğleden sonraki özellikler **henüz yayınlanmış APK'da yok**:
    - Normal modun kaldırılması;
    - yer arama;
    - yol tarifi seçenekleri ve toplu taşıma;
    - durum;
    - GHSL bina yükseklikleri;
    - yer aramada kategori çipleri ve "Haritadaki bölgede" (D56).
  - İndirme bağlantısındaki APK, CI #35'in sürümü (commit `72f505f`).
- **Yerelde doğrulanan (11.12.2026):** `flutter analyze` temiz, 452 birim/widget testi geçiyor,
  63 Firebase testi geçiyor (59 kural + 4 yönetici silme betiği), APK derleniyor.
- **Yalnız CI'da doğrulanabilen:** Android emülatöründe uçtan uca test.
  - CI #36'nın bulduğu iki sorun düzeltildi; düzeltmeler bu testi bekliyor:
    - araç modunda yakınlık;
    - alt sayfa animasyonu sırasında dokunuş.
  - Ayrıca yeni Levent 3B bina denetimi ve büyütülen durum rozeti de bu testi bekliyor.
  - Boş durum şeritleri (D64) E2E'de ilk kez görünecek: Firebase modundaki yeni hesapların
    arkadaşı olmadığı için "Davet et" şeridi haritanın üstünde çıkar. Testin dokunduğu
    düğmeleri örtmemesi gerekiyor; widget testlerinde örtmüyor.
  - D67–D72 de E2E'yi bekliyor:
    - yarış modu;
    - rıza ekranında üçüncü kutu (kullanım koşulları; `e2e.sh` güncellendi);
    - yeni izleyici şeridinin görünüp kapanması (D71);
    - ilerleme yazımının yeni kurallarla Firebase modunda geçmesi (D72).
  - iOS işi (`[ios]`) gizlilik bildirimli ilk derlemeyi doğrulayacak (D72).
  - Crashlytics'li ilk çalıştırma (D73): emulator modunda Firebase başlarken Crashlytics de
    başlıyor; uygulamanın açıldığını E2E gösterecek (toplama kapalı, rapor gitmez). iOS'ta
    Crashlytics pod'uyla ilk derleme de iOS işinde.
  - App Check (D75): iOS eklentisi DeviceCheck sağlayıcısını açılışta kendiliğinden kuruyor;
    emulator modunda da. Simülatörde DeviceCheck desteklenmediği için Firestore günlüğe
    "App Check token" uyarısı yazıp yer tutucu jetonla devam etmeli; emulator App Check'e
    bakmaz. iOS işi bunu doğrulayacak. Android'de eklenti `activate` çağrılmadan hiçbir şey
    kurmuyor.
  - Koyu tema (D77): iOS açılış ekranı artık adlandırılmış renk kullanıyor
    (`LaunchBackground`, gece moduna göre krem ya da koyu). Storyboard elle düzenlendi;
    Xcode'suz derlenemediği için ilk doğrulama iOS işinde. Derleme hata verirse
    storyboard'daki `name="LaunchBackground"` eski sabit krem renge döndürülür. Android
    gece açılışı yerelde derlendi; CI emülatörü açık modda olduğu için E2E onu görmez.
  - Yeni simge ve açılış ekranı (D74): E2E uygulamayı yeni simgeyle kurup açacak; iOS
    simge ve açılış görselleri iOS işinde derlenecek. Temalı simge ve bildirim simgesinin
    gerçek görünümüne telefonda bakmak 🧑.
- **Seçenekler (hesap sahibi seçer):**
  1. **Ay dönümünü beklemek:** kota faturalama döneminin başında yenilenir.
  2. **Küçük bir bütçe tanımlamak:** GitHub → Settings → Billing and licensing → Budgets.
     - Linux dakikası 0,006 $, bir tam CI ≈ 80 dakika ≈ 0,5 $.
     - 5 $ yaklaşık 10 çalıştırmaya yeter.
     - GitHub ödeme yöntemiyle ilgili bir uyarı gösterirse önce o düzeltilmeli.
  3. **Repoyu herkese açık yapmak — SEÇİLDİ (D78, 11.12.2026):** açık repolarda standart
     Actions dakikası ücretsiz.
     - Kod ve demo verisi herkese görünür olur.
     - Gizli değişkenler (ORS, imza anahtarı) gizli kalır; repoda gizli bilgi yok, CI'daki tarama
       bunu her push'ta denetliyor. Açmadan önce tüm geçmiş gitleaks ile de tarandı.
     - CI açık repo için sertleştirildi (önbellekte anahtar yok, dışarıdan gelen PR yayımlayamaz).
     - macOS (iOS işi) dakikası açık repoda da ücretsiz; yine de yalnız `[ios]` ile çalışıyor.
     - 🧑 **Repoyu açmak ve ayarlar senin elinde.** Bu ortam GitHub ayarlarını değiştiremiyor
       (proxy ayar yazmayı kapatıyor). Hazırlık commit'i (`d02e7eb`) push edildi; sırayla:
       1. **Settings → General →** en altta **Danger Zone → Change repository visibility →
          Change to public.** Onay kutularını işaretle ve repo adını yaz.
       2. **Settings → Actions → General:**
          - *Approval for running fork pull request workflows* → **Require approval for all
            external contributors**;
          - *Workflow permissions* → **Read repository contents and packages permissions**;
          - **Allow GitHub Actions to create and approve pull requests** kapalı kalsın.
       3. **Settings → Advanced Security** (bazı hesaplarda **Code security**):
          - **Private vulnerability reporting** → Enable (SECURITY.md bu yolu gösteriyor);
          - **Dependabot alerts** → Enable;
          - **Secret Protection** (secret scanning) ve **Push protection** → Enable.
       4. **Repo adı (D79):** Settings → General → **Repository name** → `arkada` → **Rename**.
          Eski adresler yeni ada yönlenir. Bilgisayarında klon varsa:
          `git remote set-url origin https://github.com/Parziimal/arkada.git`.
       5. İsteğe bağlı: **Actions →** soldaki **Caches →** `arkada-ci-keystore-v2` → çöp kutusu.
          Yapmazsan `old-key-cache-cleanup` işi bir gün içinde siler.
       6. Bana "açtım" yaz. Sonrası bende: dal koruması (API), CI'ı tetikleyen push, yeni APK,
          E2E sonuçları.
- **Kota açılınca:** Actions → **CI** → **Run workflow** → dal `ccr-08a1e7d4-np27ef`. Son commit
  test edilir, geçerse APK yayınlanır.
