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
- **Harita gömme modu (DECISIONS D36):** Android'de harita Hybrid Composition ile gömülü. Bir
  telefonda haritada beklenmedik bir çizim sorunu görülürse eski modlarla derlenebilir:
  `--dart-define=MAP_VIEW=texture` (TextureView) ya da `MAP_VIEW=virtual` (sanal ekran).

## 2. iOS: simülatörde derleniyor; gerçek iPhone için imza gerekiyor
- **Yapılan:** CI'daki iOS işi (macOS) uygulamayı iPhone simülatörü için derleyip uçtan uca testi
  çalıştırıyor (commit mesajında `[ios]` ile; macOS dakikaları pahalı olduğu için her push'ta değil).
  Info.plist izin açıklamaları (TR/EN), `UIBackgroundModes: location`, bundle id
  `com.arkadatakip.app`, Podfile `platform :ios, '15.0'`.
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
    Bu, `locations`, `meetups`, `friendRequests` için **TTL politikalarını da açar** (D44,
    `firestore.indexes.json`). Gizlilik politikası bu otomatik silmeleri yazıyor.
  - Gizlilik politikası ve hesap silme sayfasını yayınla: `.env`'e `PRIVACY_CONTACT` yaz,
    `npx firebase deploy --only hosting` (README §5, D42). Play Console'da bu iki adresi gir.
  - **App Check** (Play Integrity / App Attest) henüz yok: Firebase API anahtarı APK'dan
    çıkarılıp sahte istemci yazılabilir. Kurallar veriyi korur ama kota kötüye kullanılabilir.
    Plan: GELISTIRME_PLANI.md §2.1.
- Gizlilik politikası ve rıza metni (D42) **taslak**: yayından önce bir avukata gösterilmeli.
  İletişim adresi ve (varsa) şirket/kişi adı eklenmeli.
- Hesap silmede başkasının tarafında kalmış tek yönlü arkadaşlık belgesi (normalde oluşmaz)
  silinemiyor. Tam temizlik için Cloud Function gerekir (Blaze planı) (D38).
- Demo APK, CI önbelleğinde tutulan sabit bir CI anahtarıyla imzalı (repoya girmez, 2 günde bir
  tazelenir). **Önbellek bir kez silindi (D46):** CI #25'ten sonraki demo APK telefondaki
  Arkada Demo'nun üstüne kurulmaz. Bir kerelik eskisini silip kur. Önbellek taşması düzeltildi,
  ama tam kalıcı çözüm README > "Kalıcı imza anahtarı" (4 gizli değişken). Mağaza (Play Store)
  için zaten kendi keystore'un gerekir.
- ORS anahtarı derleme sırasında APK'ya gömülüyor (çıkarılabilir). Üretimde bir proxy ya da kendi OSRM sunucun önerilir.

## 8. Bu ortamda yaşanan altyapı sorunları (çözüldü)
- `dl.google.com` başta kapalıydı. Flutter/Android SDK bir Docker imajından alındı, sonra ortamın ağ
  izinlerine `dl.google.com` eklendi (Gradle Google Maven ve NDK için).
- Maven Central zaman zaman 429 (hız sınırı) verdi; tekrar deneyerek çözüldü.
