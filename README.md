# Arkada 🗺️💕

**Arkadaşlarını haritada gör, buluş, yol tarifi al. Kimin göreceğini sen seç.**

Arkada, arkadaşlarının ve ailenin nerede olduğunu pastel renkli, sevimli bir haritada gösteren
bir uygulama (Android ve iOS, Flutter ile). "Neredesin?" diye yazmana gerek kalmaz: haritaya
bak, buluşma noktası koy, yola çık.

**[⬇️ Demo APK'yı indir](https://github.com/Parziimal/arkada/releases/tag/demo)** ·
[Nasıl kurulur?](#1-en-hızlı-deneme-apkyı-kur) ·
[Yayına çıkış için yapılacaklar](docs/YAPILACAKLAR.md)

### Neler var?
- 📍 **Canlı harita:** arkadaşların avatarlarıyla haritada; yürürken 3B binalar, araçtayken
  geniş görünüm. On harita teması, güneş batınca kendiliğinden gece haritası.
- 🤝 **Buluşmalar:** haritaya uzun bas, nokta koy, arkadaşlarını çağır; hemen ya da akşam 19:00
  için (başlamadan 15 dk önce hatırlatma). Kimin ne kadar uzakta olduğunu canlı gör; istersen
  yarış modu: kim önce varacak?
- 💬 **Sohbet ve durum:** birebir ve buluşma sohbeti, konum kartı. "📖 Kitap okuyorum",
  "🙋 Müsaitim, gelin!" gibi durumlar; tek dokunuşla "Geliyorum 👋", "Ben de ☕" ya da dürt.
  Uygulama arka plandayken gelen istek, davet, mesaj ve dürt telefona bildirim olarak düşer.
- 🧭 **Yol tarifi:** arkadaşına, buluşma noktasına ya da aradığın yere. **Başlat** ile canlı
  yönlendirme: kamera seni izler, büyük dönüş bandı, sesli talimat, yürürken tahmini adım.
  Yakındaki kafe, yemek, park, sinema araması; açılış saatleri.
- 👻 **Gizlilik sende:** hayalet mod (süresiz ya da 1 saat, 3 saat, sabaha kadar), kişi başına
  kapatma ya da yalnız semti gösterme, "konumumu kim görüyor" ekranı, durumunu kimlerin
  göreceği. Konum geçmişi sunucuda tutulmaz. Engelle, şikâyet et; verilerini indir ya da
  hesabını sil.
- 📥 **Çevrimdışı harita:** bulunduğun ya da haritada baktığın bölgeyi (≈ 20 × 20 km) telefona
  indir; metroda ya da yurt dışında internet yokken harita yine görünür.
- ⚡ **Simge kısayolları:** uygulama simgesine uzun bas: hayalet mod, buluşmalar, arkadaşlar.
- 🔋 **Pil dostu:** dururken seyrek, hareket ederken sık güncelleme; arka planda paylaşım
  isteğe bağlı. İnternet koptuğunda uygulama kilitlenmez, gönderdiklerin bağlantı gelince gider.
- 🔐 **Şifresiz giriş:** telefonuna gelen SMS koduyla ya da e-postana gelen bağlantıyla.

Ücretsiz ve açık bileşenlerle yapıldı: MapLibre + OpenFreeMap (OpenStreetMap verisi),
OpenRouteService (isteğe bağlı) ve Firebase'in ücretsiz Spark planı. Arkada 13 yaş ve üzeri
içindir.

> Mimari: [PLAN.md](PLAN.md) · Yol haritası: [GELISTIRME_PLANI.md](GELISTIRME_PLANI.md) ·
> Kararlar ve gerekçeleri: [DECISIONS.md](DECISIONS.md) · Engeller ve eksikler:
> [BLOCKERS.md](BLOCKERS.md) · Güvenlik açığı bildirimi: [SECURITY.md](SECURITY.md) ·
> Lisans: [§13](#13-güvenlik-ve-lisans)

---

## İçindekiler
1. [En hızlı deneme: APK'yı kur (kurulum gerektirmez)](#1-en-hızlı-deneme-apkyı-kur)
2. [Geliştirme ortamı](#2-geliştirme-ortamı)
3. [Çalıştırma modları: mock / emulator / firebase](#3-çalıştırma-modları)
4. [Firebase Emulator Suite ile çalıştırma](#4-firebase-emulator-suite-ile-çalıştırma)
5. [Gerçek Firebase'e geçiş (adım adım)](#5-gerçek-firebasee-geçiş)
6. [Yol tarifi: OpenRouteService anahtarı](#6-yol-tarifi-openrouteservice-anahtarı)
7. [Testler](#7-testler)
8. [Demo senaryosu: neyi nasıl denerim?](#8-demo-senaryosu)
9. [Ne çalışıyor, ne eksik?](#9-ne-çalışıyor-ne-eksik)
10. [iOS](#10-ios)
11. [Çevrimdışı harita (PMTiles) için hazırlık](#11-çevrimdışı-harita-pmtiles)
12. [Proje yapısı](#12-proje-yapısı)
13. [Güvenlik ve lisans](#13-güvenlik-ve-lisans)

---

## 1. En hızlı deneme: APK'yı kur

Varsayılan mod **`mock`**: Firebase'in sahtesi uygulamanın içinde çalışır. Hazır kullanıcılar ve
**hareket eden sahte arkadaşlar** vardır, hiçbir sunucu ya da anahtar gerekmez.

### Hazır APK'yı GitHub'dan indir (önerilen)
1. Telefonun tarayıcısında repo → **Releases** → **Arkada Demo — son doğrulanmış sürüm**
   (repo açık, giriş gerekmez). Doğrudan adres:
   `https://github.com/Parziimal/arkada/releases/latest`
2. **Arkada-Demo.apk**'ya dokun → indir → aç → **Yükle** ("bilinmeyen uygulamaları yükleme"
   izni istenirse ver; Play Protect sorarsa **Yine de yükle**). Zip açmaya gerek yok.
   Daha küçük indirme: **Arkada-Demo-arm64.apk** (~33 MB, büyüğü ~90 MB) son yıllardaki
   hemen bütün telefonlarda çalışır; kurulmazsa büyük olanı al. İkisi aynı sürüm ve aynı
   imza, birbirinin üstüne kurulur (D98).
3. Uygulamanın adı **Arkada Demo**. Giriş ekranındaki **Demo hesaplar** çiplerinden birine dokun
   (ör. *Demo*); şifre gerekmez. İstersen kendi e-postanı/numaranı yaz: gerçek e-posta/SMS
   gitmez, ekrandaki **Demo** düğmesi kodu doldurur ya da bağlantıyı açar.

Releases'taki dosya yalnızca Android emülatöründeki testlerin **hepsi** geçince güncellenir; yani
orada her zaman doğrulanmış son sürüm durur. İstersen her çalıştırmanın APK'sı da
**Actions → CI → çalıştırma → Artifacts → Arkada-Demo-APK** altında (zip) bulunur.

> **"Uygulama yüklenmedi" hatası alırsan:** Eski sürümlerde her CI çalıştırması APK'yı farklı
> bir anahtarla imzalıyordu; Android, telefondaki uygulamayı başka imzalı bir dosyayla
> güncellemeyi reddeder. Artık demo APK ayrı bir uygulama (**Arkada Demo**,
> `app.arkada.demo`) olarak, her seferinde **aynı** anahtarla ve artan sürüm
> numarasıyla derleniyor: eskisinin yanına kurulur, sonrakiler de üstüne güncelleme olarak kurulur.
> Telefonda kalan eski **Arkada** uygulamasını silebilirsin (gerekli değil).
> 11 Aralık'ta kimlik `com.arkadatakip.app.demo` → `app.arkada.demo` oldu (D79). O sürüm eski
> Arkada Demo'nun yanına ayrı bir uygulama olarak kurulur; eskisini silebilirsin. Sonrakiler yine
> üstüne kurulur.
> Yine de hata alırsan **Arkada Demo**'yu kaldırıp tekrar kur (bkz.
> [Kalıcı imza anahtarı](#kalıcı-imza-anahtarı)).

Her CI çalıştırması aynı APK'yı bir **Android emülatöründe** kurup açar ve haritanın gerçekten
çizildiğini ekran görüntüleriyle kontrol eder (bkz. [Testler](#7-testler)).

### Kendin derlemek istersen

```bash
flutter build apk --release        # çıktı: build/app/outputs/flutter-apk/app-release.apk (Arkada)
ARKADA_DEMO_APP=true flutter build apk --release   # CI'daki gibi "Arkada Demo"
```

> Daha küçük APK için: `flutter build apk --release --target-platform android-arm64`
> (çoğu telefon) ya da hazır APK'dan `scripts/ci/arm64_apk.sh` (CI böyle yapıyor, D98).
> `--split-per-abi` sürüm koduna mimari başına 1000–4000 ekler: o APK'yı kuran telefona
> sonra normal APK kurulamaz.
>
> Mağaza (Google Play) derlemesi ayrı: `scripts/release/build_store.sh` (yalnız gerçek Firebase,
> demo kodu yok, yükleme anahtarıyla imzalı AAB; D61, D62). Play Console formlarının
> cevapları: [docs/play/README.md](docs/play/README.md).

- Sahte arkadaşlar Kadıköy çevresinde dolaşır. Telefonun 20 km'den uzaktaysa ilk konum alındığında
  senin yanına taşınırlar.
- Mock modda veriler bellekte tutulur; uygulama kapanınca sıfırlanır. Her telefon kendi
  "dünyasını" görür, yani iki gerçek telefon birbirini göremez. Bunun için emulator veya gerçek
  Firebase gerekir.

### Kalıcı imza anahtarı
Demo APK her zaman **kalıcı anahtarla** imzalanır. Anahtar dört GitHub gizli değişkeninde durur
(`ARKADA_KEYSTORE_BASE64`, `ARKADA_KEYSTORE_PASSWORD`, `ARKADA_KEY_ALIAS`,
`ARKADA_KEY_PASSWORD`); repoya da CI önbelleğine de girmez. Sürüm notunda **İmza: kalıcı
anahtar** ve sertifikanın SHA-256'sı yazar.

- Gizli değişkenler okunamazsa testler ve derleme yine çalışır, APK bu çalıştırmaya özel
  **geçici** bir anahtarla imzalanır ama **yayınlanmaz**. İndirme bağlantısındaki önceki APK
  yerinde kalır; CI özetinde **hangi değerin** yanlış olduğu yazar (D48, D78).
- Dışarıdan gelen PR'lar gizli değişkenleri göremez; onların derlemesi de geçici anahtarla olur.
- CI yaygın yapıştırma hatalarını kendisi düzeltir: satır sonları, boşluk, Windows satır sonu,
  `certutil -encode` başlıkları, eksik `=`, tek anahtarlı dosyada yanlış takma ad.
- Eskiden yedek anahtar Actions önbelleğinde dururdu. Açık repoda dışarıdan gelen PR'lar ana
  dalın önbelleğini okuyabildiği için kaldırıldı; kalan kaydı
  [old-key-cache-cleanup](.github/workflows/old-key-cache-cleanup.yml) siler (D78).

<details><summary>Anahtarı yeniden üretmek gerekirse (Java gerekir)</summary>

Yalnız anahtar kaybolursa ya da değiştirilecekse. Değişirse telefondaki Arkada Demo'nun bir kez
silinip yeniden kurulması gerekir. **"Kalıcı imza anahtarı üret" iş akışı açık repoda çalışmaz**:
açık repoda Artifacts herkes tarafından indirilebilir (D78). Anahtarı kendi bilgisayarında üret.

Komutları terminalde **çalıştır** ve gizli değişkene ikinci komutun **çıktısını** yapıştır
(komutun kendisini değil):

```bash
keytool -genkeypair -keystore arkada.jks -alias arkada -keyalg RSA -keysize 2048 -validity 10000
base64 -w0 arkada.jks        # macOS: base64 -i arkada.jks
```

Windows (PowerShell), çıktıyı doğrudan panoya kopyalar:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("arkada.jks")) | Set-Clipboard
```

`keytool` bugün PKCS12 üretir: `ARKADA_KEY_PASSWORD` depo şifresiyle aynıdır. `ARKADA_KEY_ALIAS`
= `arkada`. `arkada.jks` dosyasını ve şifreyi güvenli bir yerde (ör. şifre yöneticisi) sakla,
repoya koyma (`.gitignore` `*.jks` dosyalarını zaten dışarıda tutar).
</details>

## 2. Geliştirme ortamı

| Araç | Sürüm (test edilen) |
|---|---|
| Flutter | 3.50.3 (Dart 3.14) |
| Android SDK | platform 36, build-tools 36, NDK 28.2 (Gradle otomatik indirir) |
| Android derleme | Gradle 9.5, Android Gradle Plugin 9.3, Kotlin 2.4 (wrapper ile gelir) |
| JDK | 25 (CI). 21 ile de derlenir; Firebase emulator'ın sonraki sürümü 25 isteyecek |
| Node.js | 26 LTS (CI), 22+ çalışır (sadece Firebase emulator, seed ve kural testleri için) |
| Xcode | 26.2+ (iOS derlemesi, Firebase iOS SDK 13 istiyor; CI `macos-26`) |

Uygulama Android 7.0+ (API 24) ve iOS 15.5+ cihazlarda çalışır; hedef SDK 36.

```bash
git clone https://github.com/Parziimal/arkada.git && cd arkada
flutter pub get
cp .env.example .env               # ayarları burada yap (gitignore'da, commit EDİLMEZ)
flutter run --dart-define-from-file=.env
```

> `.env` olmadan `flutter run` de çalışır; o zaman tüm ayarlar varsayılan olur (mock + düz çizgi rota).

> **Gizli bilgi koruması:** CI her push'ta `scripts/ci/secret_scan.sh` ile anahtar/şifre/imza
> dosyası arar (D45), ardından gitleaks bütün commit geçmişini tarar (D140). Commit etmeden
> önce yakalamak için bir kez
> `git config core.hooksPath scripts/hooks` çalıştır.

## 3. Çalıştırma modları

`.env` içindeki `BACKEND` değeri:

| Mod | Ne işe yarar | Gerekenler |
|---|---|---|
| `mock` (varsayılan) | Tek telefonda tüm özellikleri hemen dene | Hiçbir şey |
| `emulator` | Gerçek Firebase SDK'ları + güvenlik kuralları, **birden fazla telefon** aynı veriyi görür | Bilgisayarda Firebase Emulator Suite |
| `firebase` | Gerçek kullanım | Firebase projesi (ücretsiz Spark) |

Kod üç modda da aynı; sadece `lib/core/backend/backend.dart` bağlantıyı değiştirir.

İki giriş noktası var (D61):
- `lib/main.dart` (varsayılan): yukarıdaki üç mod. Demo APK ve uçtan uca testler bunu kullanır.
- `lib/main_prod.dart`: **mağaza derlemesi**. `BACKEND` ne olursa olsun yalnız gerçek Firebase.
  Sahte Firestore, demo dünyası ve demo hesapları bu derlemeye hiç girmez; yanlışlıkla demo
  modunda yayın yapılamaz. Bir test bunu her çalıştırmada denetler.

## 4. Firebase Emulator Suite ile çalıştırma

```bash
cd firebase
npm install                         # firebase-tools, firebase-admin, test kütüphaneleri

# Terminal 1: emülatörler (Auth :9099, Firestore :8080, UI :4000)
npm run emulators

# Terminal 2: seed kullanıcıları yaz ve sahte arkadaşları hareket ettir
npm run seed
npm run simulate                    # Ctrl+C ile durur
# Kendi şehrinde denemek için:  npm run simulate -- --lat 39.93 --lng 32.85
# (seed'i de aynı merkezle çalıştır: npm run seed -- --lat 39.93 --lng 32.85)
```

Uygulama tarafında `.env`:

```dotenv
BACKEND=emulator
# Android emülatörü için boş bırak (10.0.2.2). Gerçek telefon için bilgisayarının yerel IP'si:
EMULATOR_HOST=192.168.1.20
```

```bash
flutter run --dart-define-from-file=.env
```

- Telefon ve bilgisayar aynı Wi-Fi ağında olmalı. `firebase.json` emülatörleri `0.0.0.0` adresinde
  dinletir. Bilgisayarın güvenlik duvarı 8080 ve 9099 portlarına izin vermeli.
- Emulator UI: <http://localhost:4000>. Firestore verisini ve kullanıcıları buradan izleyebilirsin.
- Giriş şifresiz (D47). Emulator SMS ya da e-posta göndermez. Kod ve e-posta bağlantısı Emulator
  UI > Authentication'da görünür; uygulamadaki **Demo: kodu doldur** ve **Demo: e-postadaki
  bağlantıyı aç** düğmeleri bunları emülatörden kendisi alır.
- Simülatör botları kendilerine gelen arkadaşlık isteklerini ~4 sn sonra, buluşma davetlerini
  ~5 sn sonra kabul eder.

## 5. Gerçek Firebase'e geçiş

Kod değişikliği gerekmez, sadece `.env` doldurulur.

1. <https://console.firebase.google.com> adresinde **proje oluştur** (Analytics gerekmez). Plan: **Spark (ücretsiz)**.
2. **Authentication → Sign-in method** (giriş şifresiz, D47):
   - *Email/Password* sağlayıcısını aç ve içindeki **Email link (passwordless sign-in)**
     seçeneğini de aç. Kullanıcıya e-postayla giriş bağlantısı gider; şifre hiç sorulmaz.
   - *Phone*: telefona SMS kodu. **SMS göndermek Blaze (kullandıkça öde) planı ister**
     (Türkiye'de SMS başına yaklaşık 0,03 $). Spark'ta kalırsan telefonla giriş "kullanılamıyor"
     der ve kullanıcı e-postayla girer.
     - Blaze'e geçersen bir **bütçe uyarısı** kur.
     - Authentication → Settings → **SMS region policy** ile yalnız Türkiye'ye (+90) izin ver.
       Bu, sahte numaralara toplu SMS dolandırıcılığına karşı korur.
3. **Firestore Database → Create database** (production mode, sana yakın bir bölge, ör. `europe-west`).
4. **Kuralları ve indeksi yükle:**
   ```bash
   cd firebase && npx firebase login
   npx firebase use --add            # projeni seç
   npx firebase deploy --only firestore --config ../firebase.json
   ```
   Kurallar her güncellemede yeniden yüklenmeli. Arkadaş bulma artık `lookup/` özetleriyle
   çalışıyor ve kullanıcı listesi kapalı (DECISIONS D37).
   - E-postayla kayıt olanlara doğrulama e-postası gider. Doğrulanana kadar arkadaşları onu
     e-postayla bulamaz.
   - Authentication → Templates bölümünden e-posta dilini Türkçe yapabilirsin.
   - Bu komut, eski verileri kendiliğinden silen **TTL politikalarını** da açar (D44): 7 gün
     güncellenmeyen konum, bitişten 1 gün sonra buluşma, 30 günlük istek.
   - **Gizlilik politikası ve hesap silme sayfası** (Play Store bu iki adresi ister, ücretsiz
     Firebase Hosting'de yayınlanır, DECISIONS D42): `.env`'e `PRIVACY_CONTACT=destek@...` yaz,
     sonra `npx firebase deploy --only hosting --config ../firebase.json`. Adresler:
     `https://<proje-id>.web.app/gizlilik`, `/privacy`, `/kosullar`, `/terms`, `/hesap-silme`. Sayfalar uygulamadaki
     metinden (`assets/legal/`) kendiliğinden üretilir.
   - **E-postadaki giriş bağlantısı uygulamayı doğrudan açsın** (Android App Links, D47):
     `.env`'e `ANDROID_CERT_SHA256=<imza sertifikanın SHA-256'sı>` yaz ve hosting'i yeniden
     yükle. Değeri `cd android && ./gradlew signingReport` verir; Play App Signing kullanıyorsan
     Play Console'daki "uygulama imzalama" SHA-256'sını da virgülle ekle. Site
     `/.well-known/assetlinks.json` dosyasını üretir. Bu yapılmazsa bağlantı tarayıcıda açılır;
     kullanıcı bağlantıyı kopyalayıp uygulamadaki **Kopyaladığım bağlantıyı kullan** düğmesine
     dokunur.
5. **Proje ayarları → Uygulamalarınız → Android uygulaması ekle**
   - Paket adı: `app.arkada`
   - `google-services.json` indirmen **gerekmez**. Ekrandaki değerleri `.env`'e yazacaksın.
   - Telefonla giriş için SHA-1 ve SHA-256 ekle (`cd android && ./gradlew signingReport`).
     SMS'ten önce Play Integrity ile uygulama doğrulanır.
6. (iOS için) **iOS uygulaması ekle**, bundle id: `app.arkada`.
7. `.env` dosyasını doldur (değerler: Proje ayarları → Genel → Uygulamalarınız → SDK yapılandırması):
   ```dotenv
   BACKEND=firebase
   FIREBASE_API_KEY=AIza...
   FIREBASE_PROJECT_ID=arkada-xxxxx
   FIREBASE_MESSAGING_SENDER_ID=1234567890
   FIREBASE_ANDROID_APP_ID=1:1234567890:android:abc123
   FIREBASE_IOS_APP_ID=1:1234567890:ios:def456
   FIREBASE_IOS_BUNDLE_ID=app.arkada
   ```
8. `flutter run --dart-define-from-file=.env`. Mağaza için (yalnız Firebase, demo kodu yok):
   `flutter build appbundle -t lib/main_prod.dart --dart-define-from-file=.env`
   (APK gerekirse `flutter build apk --release -t lib/main_prod.dart ...`).
   Asıl mağaza derlemesi için `scripts/release/build_store.sh` kullan: sürüm kodunu uygulamaya
   da verir (`APP_BUILD`).
9. **Eski sürümleri durdurmak (zorunlu güncelleme, D69):** Firestore → `config` koleksiyonu →
   `app` belgesi → `minBuild` (sayı) alanı. Bunun altındaki mağaza sürümleri açılınca
   "Güncelleme gerekiyor" ekranı çıkar ve konum gönderimi durur; değişiklik açık uygulamalara
   da anında ulaşır. İsteğe bağlı `storeUrl` (https) mağaza düğmesinin adresi; iPhone için
   App Store adresi yayından sonra buraya yazılır. Geliştirme/demo/CI derlemeleri (sürüm
   kodu verilmemiş) hiç engellenmez. Kuralları uyumsuz değiştirmeden **önce** `minBuild`'i
   yükselt.
10. **Çökme raporları (Crashlytics, D73):** konsolda **Crashlytics → Get started** ile aç (Spark'ta
    ücretsiz). Uygulama yalnız mağaza derlemesinde, açık rızadan sonra ve Ayarlar → Çökme
    raporları açıkken gönderir; demo, emulator, CI ve hata ayıklama derlemeleri hiç göndermez.
    Dart yığınlarını okunur yapmak için mağaza derlemesinde
    `UPLOAD_CRASHLYTICS_SYMBOLS=1 scripts/release/build_store.sh` (önce
    `cd firebase && npx firebase login`). Android eşleme dosyası (`mapping.txt`) sembollerle
    birlikte `build/store-symbols/<sürüm kodu>/` altında saklanır.
11. **App Check (D75):** isteğin değiştirilmemiş Arkada'dan geldiğini kanıtlar; APK'dan çıkarılan
    ayarlarla yazılmış sahte istemci kotayı tüketemez. Kod hazır, yalnız gerçek Firebase
    derlemesinde çalışır. Konsolda:
    - **App Check → Apps → Android:** Play Integrity'yi seç, uygulama imzası SHA-256'sını gir.
      Play App Signing kullanıyorsan Play Console → Test ve yayınla → Uygulama bütünlüğü'ndeki
      **uygulama imzalama anahtarı**nın SHA-256'sı gerekir. Aynı sayfadan Play Integrity API'yi
      Firebase'in Cloud projesine bağla.
    - **iOS:** DeviceCheck'i seç. Apple Developer → Keys'te DeviceCheck yetkili bir anahtar
      oluşturup `.p8` dosyasını ve Key ID'yi buraya yükle. `.p8` gizlidir, repoya girmez.
    - **Önce yalnız izle:** 1–2 hafta App Check → APIs'te Firestore ve Authentication için
      "doğrulanmış istek" oranına bak. Oran yüksekse ikisinde de **Enforce**.
    - **Play dışından kurulan gerçek Firebase derlemeleri** (kendi derlediğin APK) Play
      Integrity'yi geçemez. Hata ayıklama derlemesi kendiliğinden debug sağlayıcı kullanır.
      Sürüm derlemesi için `.env`'e `APP_CHECK=debug` yaz. İlk açılışta günlüğe yazılan jetonu
      (Android'de `adb logcat | grep -i "debug secret"`) App Check → Apps → ⋮ → **Manage debug
      tokens**'a ekle. Jeton gizlidir; repoya ya da paylaşılan bir yere yazma.
    - Acil durumda istemci tarafında kapatmak için `APP_CHECK=off` ile derle. Asıl kapatma
      konsolda Enforce'u geri almaktır; yeni sürüm gerekmez.

> **Spark plan sınırları:** günde 50.000 okuma / 20.000 yazma. Pil dostu yükleme politikası
> (hareket varken ~15 sn, dururken 10 dk; arka plandayken arkadaşlar dinlenmez) ile 10-20 kişilik bir test grubu rahatça sığar.
> Telefonla giriş için SMS Blaze planı ister. Test için Authentication → Phone → *test numaraları*
> tanımla: bunlara SMS gitmez, sabit kod kullanılır ve ücret yoktur.

## 6. Yol tarifi: OpenRouteService anahtarı

1. <https://account.heigit.org> adresinden ücretsiz hesap aç. **API Key** sekmesindeki **Basic Key**
   ücretsiz anahtardır (günde 2.000 yol tarifi, dakikada 40). Yanındaki kopyala simgesiyle kopyala.
2. **Demo APK (CI) için:** GitHub → repo → **Settings → Secrets and variables → Actions → New
   repository secret** → ad `ORS_API_KEY`, değer kopyaladığın anahtar.
   - Sonraki derlemeden itibaren demo APK gerçek yollarla tarif verir. Hemen yeni APK için:
     Actions → **CI** → **Run workflow** (kod değişmeden derler, testler geçince yayımlar).
   - Sürüm notunda **Yol tarifi:** satırı anahtarın çalışıp çalışmadığını yazar. CI, derlemeden
     önce bir deneme isteği atıyor.
3. Kendi bilgisayarında derlerken: `.env` → `ORS_API_KEY=...` (`.env` repoya girmez).
   - Anahtar APK'nın içine gömülür ve APK'dan çıkarılabilir (BLOCKERS §7). Demo için sorun değil.
   - Repo açık olduğu için demo APK'yı herkes indirebilir; içindeki anahtar da herkese açık
     sayılır (D78). Demo için ayrı bir anahtar kullan; kötüye kullanılırsa yenile.
   - Mağaza sürümünde bir ara sunucu (proxy) ya da kendi OSRM sunucun önerilir.
   - Adres `https://api.heigit.org/openrouteservice`. Eski `api.openrouteservice.org` 2026'da
     kapatıldı (D49).
4. Anahtar yoksa ya da ORS hata verirse uygulama **düz çizgi + mesafe + tahmini süre** gösterir.
   Navigasyon ekranında "yaklaşık" etiketi ve kesikli çizgi çıkar.
5. Kendi OSRM sunucuna geçmek için: `ROUTING_PROVIDER=osrm`, `OSRM_BASE_URL=https://osrm.senin-sunucun.com`.
   Rota servisi soyut bir katman (`lib/core/routing/route_service.dart`). Yeni bir servis eklemek tek bir sınıf yazmak demek.

## 7. Testler

```bash
flutter analyze                     # statik analiz: temiz
flutter test                        # 865 test: geo, rota, pil politikası, hayalet mod, izin akışı,
                                    # arka planda kesintisiz paylaşım, navigasyon, repolar,
                                    # demo dünyası, ekranlar, erişilebilirlik, koyu tema,
                                    # mağaza görselleri, release güvenliği
flutter test test/screenshots/      # gerçek yazı tipiyle ekran görüntüleri (TR/EN dikey ve yatay,
                                    # TR koyu); PNG'ler build/screenshots/<dil>/ altında (D66)
cd firebase && npm install && npm run test:rules
                                    # 84 Firestore kural testi + 4 yönetici silme betiği testi;
                                    # ardından kural kapsamı denetimi (D102): her kural dalı iki
                                    # yönde de denenmiş olmalı (emulator'ü kendisi açar)
flutter test integration_test/app_test.dart -d <cihaz>
                                    # uçtan uca: gerçek cihaz/emülatörde tüm akışlar
flutter test integration_test/permissions_test.dart -d <cihaz>
                                    # gerçek ilk açılış izin akışı (sistem diyaloglarına
                                    # elle ya da scripts/ci/system_dialogs.py ile dokunulur)
```

**Harita temasını emülatörsüz görmek** (D93): uygulamanın stil JSON'u, maplibre-gl-js ile
başsız Chromium'da gerçek karolar üzerinde çizilir. Renk denemeleri için emülatör gerekmez.

```bash
npm --prefix tool/map_preview ci                  # bir kez (maplibre-gl)
dart run tool/map_preview/export_styles.dart      # build/map_preview/<tema>.json
node tool/map_preview/render.mjs build/map_preview/night.json gece.png            # Kadıköy, 2B
node tool/map_preview/render.mjs build/map_preview/night.json gece3b.png 29.0287 40.9876 16 60 1
                                                  # boylam enlem zoom eğim 3B-binalar
```

Playwright ve Chromium kurulu olmalı (`npx playwright install chromium`).

Kural testleri şunları doğrular: kabul edilmeden konum okunamıyor, istek gönderen kişi kendini
karşı tarafın arkadaşı yapamıyor, paylaşım tek kişiye kapatılınca o kişi okuyamıyor, buluşma
davetlisi sadece kendi durumunu/ETA'sını yazabiliyor, vb.

### Android emülatöründe uçtan uca test (CI'da otomatik)
GitHub Actions'taki **Android emulator** işleri her push'ta Android 14 emülatörü açar
([scripts/ci/e2e.sh](scripts/ci/e2e.sh)). İki iş paralel çalışır:

**main**
1. **Kurulum ve güncelleme:** telefondaki eski APK (CI #3) yüklüyken CI #5'in neden
   "Uygulama yüklenmedi" dediğini birebir yeniden üretir; yeni demo APK'nın eski uygulamanın
   yanına ve bir önceki demo APK'nın **üstüne** (güncelleme olarak) kurulduğunu doğrular.
2. **Gerçek ilk açılış** ([integration_test/permissions_test.dart](integration_test/permissions_test.dart)):
   sahte konum yok. Açıklama diyalogları (📍, 🌙), Android'in kendi izin pencereleri
   ("Uygulama kullanılırken", "Her zaman izin ver" ayar sayfası — tam bir kez, bildirim izni),
   gerçek GPS'ten konum, ön plan servisi + kalıcı bildirim, uygulama arka plandayken yüklemenin
   sürmesi (1,5 dakika; takipçinin dakikalık "kalp atışı" arka planda geçtikten sonra da — bkz.
   DECISIONS D35), hayalet modda servisin kapanması.
3. **Bütün akışlar** ([integration_test/app_test.dart](integration_test/app_test.dart)):
   temiz kurulumda 4 karşılama sayfasını geçer (D85). MapLibre'ye "ekranda hangi katmandan
   kaç öğe çizili" diye sorarak vektör karoları, yazıları,
   avatarları, 3B binaları, rota çizgisini ve buluşma iğnelerini doğrular; avatara dokunma,
   *Yanına git*, kalan mesafenin azalması, buluşma kabulü, uzun basarak buluşma oluşturma
   (yarış modunda, sıralama kartıyla), durum paylaşımı, müsait arkadaşa "Geliyorum 👋" ve geri
   alma, konum izni kapanınca çıkan şerit, hayalet mod, arkadaşlık isteği, kişi bazında gizleme,
   dil değişimi, koyu temayı (harita açık renkli kalmalı; ekran görüntüsünün piksel analiziyle)
   ve çalışırken Gece harita temasına geçip dönmeyi (karolar, avatarlar, iğneler geri gelmeli;
   gece renkleri piksel analiziyle) dener (D86, D87). Haritaya
   dokunma ve uzun basma `adb shell input` ile gerçek Android dokunuşlarıdır. Yeni buluşma
   iğnesinin ekranda gerçekten çizildiğini ekran görüntüsünün piksel analiziyle de doğrular
   (harita görüntüsü donarsa yakalanır, bkz. DECISIONS D36). Sonda uygulamayı arka plana alıp
   geri getirir ve haritanın yeniden çizildiğini doğrular. En son ayarlardan **hesabı siler**:
   giriş ekranına dönülmeli ve hesabın verisi kalmamalı (D94).
4. **Release APK duman testi:** indirilecek dosyanın kendisi; gerçek GPS ile açar, karşılamayı
   atlar, demo hesabıyla girer, ekran görüntüsünde haritanın çizildiğini piksel analiziyle kontrol eder; ön plan
   servisini, bildirimi, arka planda paylaşımı (1 dakikadan uzun), arka plandan dönünce
   haritanın yeniden çizildiğini ve çökme olmadığını doğrular.

**firebase:** 3. adımdaki bütün akışlar Firebase Emulator Suite'e karşı (gerçek Firebase
SDK'ları + güvenlik kuralları, `simulate.mjs` ile hareket eden arkadaşlar). Hesap silindikten
sonra `firebase/scripts/check_deleted.mjs` emulator'e yönetici yetkisiyle bakar: Auth kaydı,
profil, konum, durum, arama kayıtları, iki taraflı arkadaşlıklar, istekler, buluşmalar, davet
bağlantıları ve şikâyetler gerçekten silinmiş olmalı (D94).

İki iş de emülatörü `swiftshader_indirect` yazılımsal GPU moduyla açar: `swangle` modu
Flutter 3.50 ile emülatörü çökertti (DECISIONS D32, D82, D84). Deneme kolu `main-api36`
(Android 16) CI'ı durdurmadan yanında koşar (D84, D89). Sonuçlar: çalıştırma sayfasında özet + **e2e-results-main /
e2e-results-firebase** artifact'larında ekran görüntüleri. Aynı rapor ve ekran görüntüleri iş
loguna da yazılır (`scripts/ci/extract_from_log.py` ile geri çıkarılabilir). Bütün işler geçerse
ve APK kalıcı anahtarla imzalıysa CI, test edilen APK'yı **Releases → Arkada Demo — son
doğrulanmış sürüm** olarak yayınlar ve `demo` etiketini o commit'e taşır (D78, D80).

## 8. Demo senaryosu

Temiz kurulumda önce 4 karşılama sayfası gelir (D85); **İleri** ile geç ya da **Atla**'ya
dokun. Sonra mock modda *Demo* hesabıyla gir. Girişten sonraki ilk ekran açık rıza ekranıdır:
üç kutuyu işaretleyip
**Kabul ediyorum**'a dokun (mock modda veriler her açılışta sıfırlandığı için bu ekran her
girişte gelir; gerçek Firebase'de bir kez gelir).

| Deneyeceğin şey | Nasıl |
|---|---|
| Canlı hareket eden arkadaşlar | Ayşe (dairesel yürüyüş), Mehmet (ileri-geri), Can (araçla büyük daire), Zeynep (sabit) |
| Hayalet moddaki arkadaş | Elif listede var ama haritada yok ("konumunu paylaşmıyor") |
| Konumunu senden gizleyen arkadaş | Selin listede var, haritada yok |
| Gelen arkadaşlık isteği | Arkadaşlar → Deniz'in isteğini kabul et. Hemen haritada belirir |
| Arkadaş ekleme | Arkadaşlar → Arkadaş ekle → `burak@arkada.app` veya `+905550000008` → istek gönder → Burak ~4 sn sonra kabul eder |
| Yanına git | Haritada avatara dokun → **Yanına git** → uygulama içi rota, kalan mesafe/ETA. Arkadaş hareket ettikçe hedef güncellenir, rota ~30 sn'de bir ve hedef 50 m kayınca yeniden hesaplanır |
| 2D / 3D | Üstteki **Yürüyüş / Araç** seçimi. Yürüyüşte 60° eğik kamera ve kat yüksekliğine göre yükseltilmiş binalar; Araç'ta 2B kuş bakışı |
| Yer arama | Üstteki arama çubuğu → bir yer adı yaz (ya da yazmadan ☕ **Kafe** çipine dokun) → en yakını en üstte → dokun → haritada iğne + kart → **Yol tarifi** (yürüyüş/araç, rota seçenekleri, adımlar, 🚇 toplu taşıma Google Maps'te) → **Başlat** (canlı yönlendirme; **Bitir** rotayı bırakmadan önizlemeye döner) ya da **Burada buluşma ayarla**. Yol tarifi aldığın yer arama çubuğunda "En sık: …" olarak görünür |
| Durum | Arama çubuğunun sağındaki kendi avatarına dokun → ör. **🙋 Müsaitim, gelin!** + 1 saat → Paylaş. Zeynep 📖, Mehmet 🙋, Ayşe ☕ durumlarını haritada avatar rozetinde ve kartlarında görürsün |
| Hayalet mod | Sağ üstteki 🙂 / 👻 düğmesi. Açıkken konum hiç gönderilmez, sunucudaki konum silinir |
| Süreli hayalet mod | Ayarlar → **Süreli hayalet mod** ya da haritadaki 👻 şeridine dokun: 1 saat, 3 saat, sabaha (08:00) kadar ya da ben kapatana kadar. Şeritte bitiş saati; süre dolunca kendiliğinden kapanır (D134) |
| Konumumu kimler görüyor | Ayarlar → Konumumu kimler görüyor → kişi bazında aç/kapat; açık olanın altında **Yalnız semt (~1 km)**: o kişi tam yerini değil yaklaşık 1 km'lik bir alanı görür. Deniz'i kabul edince haritada "👀 Deniz Koç artık konumunu görebilir" şeridi çıkar → dokun → listede **Yeni** etiketi |
| Buluşma | Ayşe'nin "Kahve ☕" davetini Buluşmalar'dan kabul et → pin haritada belirir → katılımcı mesafe/ETA listesi → Yol tarifi al |
| Buluşma oluşturma | Haritaya **uzun bas** → başlık, süre, davetliler → Oluştur. Süre dolunca ya da "Buluşmayı bitir" ile pin kaybolur |
| Engelle / şikâyet et | Arkadaşlar → bir arkadaşın yanındaki ⋮ → Engelle ya da Şikâyet et. Gelen istekte de ⋮ var. Geri almak için Ayarlar → Engellenenler |
| Davet bağlantısı / QR | Arkadaşlar → Ekle → **Davet bağlantısı / QR kod** → paylaş ya da QR'ı göster |
| Yarış modu | Buluşma oluştururken **🏁 Yarış modu**. Arkadaşlar noktaya vardıkça varış sırası ve farkları listelenir |
| Yerlerim | Ayarlar → Yerlerim → Ev / İş / Okul için **Buradayım**. Yerler yalnız telefonda kalır; arkadaşların avatarında 🏠 ve kartında "evde" görür |
| Sesli yönlendirme | Yol tarifinde üst çubuktaki **🔇** düğmesi. Açınca talimatlar sesli okunur ("350 metre sonra, sağa dönün"); seçim hatırlanır. Üst çubukta dönüş oku ve adıma kalan uzaklık; yoldan çıkınca "Rota yeniden hesaplandı" (D119) |
| Pil durumu | Ayarlar → **🔋 Pil durumumu paylaş** (varsayılan kapalı). Konumunu tam görenler kartında "🔋 %40" görür; %15'in altında avatarında 🔋 |
| Pil tasarrufu (Android) | Arka planda paylaşım açıkken telefon Arkada'yı pil için kısıtlıyorsa Ayarlar'da **Pil tasarrufu paylaşımı kesebilir** satırı: genel yol, telefonunun markasına göre adımlar ve **Ayarları aç** (D131) |
| Bugün | Ayarlar → **Bugün** → Günün rotasını tut. Rota ve duraklar yalnız telefonda, 7 gün sonra silinir |
| Hızlı tepki | Haritada bir arkadaşa dokun → kartta **👋 ❤️ 😂 🔥 🤗**. Arkadaşın uygulamayı açınca haritada görür |
| Görünüm | Ayarlar → Görünüm → Sistem / Açık / Koyu; altında **vurgu rengi** (6 pastel renk) ve harita teması: Pastel, Gece, Kâğıt, **Yüksek kontrast**, Okyanus, Orman, Gün batımı, Neon, Retro atlas, Kış; **Mevsimsel tema**; Kış'ta isteğe bağlı **kar yağışı** (D139). Neon'da arkadaş halkaları camgöbeği (D138) |
| İleri saatli buluşma | Buluşma kurarken **Ne zaman? → Saat seç** (bugün geçtiyse yarın). Listede "Başlangıç: bugün 19:00", haritada iğnenin adında saat; kabul edenlere 15 dk önce hatırlatma (D153) |
| Buluşmayı paylaş | Buluşma ayrıntısında sağ üstte **Paylaş**: başlık, başlangıç ve Google Maps bağlantısı; uygulaması olmayan biri de yeri görür (D156) |
| Simge kısayolları | Ana ekranda Arkada simgesine uzun bas → **Hayalet mod** (kapalıysa süre seçimi, açıksa kapatır), **Buluşmalar**, **Arkadaşlar** (D152) |
| Çevrimdışı harita | Ayarlar → **Çevrimdışı harita** → bulunduğun bölgeyi ya da haritayı kaydırdığın bölgeyi indir; liste semt adıyla ("Kadıköy, İstanbul") (D151, D152, D154) |
| Yenilikler | Güncellemeden sonra bir kez açılır; istersen Ayarlar → **Yenilikler** (D155) |
| Dil | Giriş ekranı veya Ayarlar → TR / EN |

## 9. Ne çalışıyor, ne eksik?

### ✅ Çalışıyor (kodda var, testlerle doğrulandı)
- Şifresiz giriş: telefona SMS kodu ya da e-postaya tek kullanımlık bağlantı (hesap ilk girişte
  açılır), profil (isim + fotoğraf)
- Arkadaşlık isteği → **kabul edilmeden konum görünmez** (hem uygulama mantığı hem Firestore kuralı)
- Onaylı arkadaşların canlı konumu, fotoğraflı/emoji'li yuvarlak avatarlar, eski konum soluk gösterilir
- Hayalet mod, arka planda paylaşım (Android ön plan servisi + bildirim, iOS arka plan konum modu)
- İzinler iki adımlı ve her adımda nedeni açıklanarak isteniyor (önce "kullanırken", sonra "her zaman")
- Pil dostu güncelleme: hareketsizken 10 dk'da bir, hareketliyken ~15 sn, araçta ~10 sn.
  Bina içi GPS sapması "yürüyor" sayılmaz; uygulama arka plandayken arkadaş konumları dinlenmez (D59)
- Konumumu kimler görüyor ekranı (kişi bazında kapatma)
- Arkadaş listesi yakından uzağa: "Ayşe · 350 m kuzeydoğuda · 3 dk önce" (D58; ekran okuyucuyla
  haritanın yerini de tutar). Ekran okuyucu açıkken haritada en yakın arkadaşı söyleyen ve
  listeyi açan bir şerit var; buluşmalar listesinde de uzaklık ve yön yazar (D92)
- **Davet bağlantısı ve QR kod** (D63): Arkadaşlar → Ekle → "Davet bağlantısı / QR kod". Bağlantıyı
  gönder ya da QR'ı yanındakinin kamerasına okut; açan kişi sana istek gönderir, sen kabul edersin.
  E-posta/telefon paylaşılmaz, bağlantı 48 saat geçerli, "Yeni bağlantı" eskisini iptal eder
- **"Geliyorum 👋"** (D65): arkadaşın durumu "🙋 Müsaitim" ise kartından tek dokunuşla yanıt
  ver; o, haritadaki durum şeridinde "Ayşe geliyor" görür (arka plandaysa bildirim olarak, D149).
  Öbür durumlara "Ben de ☕" (D118): o, "☕ Ayşe: ben de!" görür
- **Çemberler** (D124): Ayarlar → Çemberlerim → "Aile", "Okul"… Arkadaş listesinde çembere
  dokun: liste ve harita yalnız onları gösterir ("👪 Haritada yalnız Aile", dokununca herkes).
  Çemberin ekranından konumunu o çemberdekilerin hepsiyle tek seferde aç/kapat. Çemberler
  yalnız telefonunda; arkadaşların hangi çemberde olduklarını görmez
- **Yön oku** (D126): yürürken ya da araçtayken kendi avatarının ucunda, gittiğin yöne bakan
  küçük bir ok (vurgu renginde); durunca kaybolur. Yalnız sende görünür
- **Sahte konum işareti** (D133): bir arkadaşın telefonu konumu sahte konum uygulamasından
  alıyorsa kartında "⚠️ Konum doğrulanamadı" yazar
- **Nabız dalgası** (D132): yürüyen ya da araçtaki arkadaşın konumu her güncellendiğinde
  avatarının dibinde onun renginde bir halka genişleyip söner. "Animasyonları kaldır" açıksa
  yok
- **Kalabalıkta avatarlar** (D123): haritada üst üste binen arkadaşlar tek avatarda toplanır
  ("+2" rozeti). Dokununca harita onları ayıracak kadar yaklaşır; aynı masadaysalar "Burada 3
  arkadaş" listesinden birini seçersin. Kendi avatarın hiç toplanmaz
- **Buluşma sohbeti** (D122): buluşma ekranında "Sohbet" (okunmamışlar rozetle). Hazır
  mesajlar ("Yoldayım 🚶", "Biraz gecikeceğim ⏰", "Vardım 📍", "Tamam 👍") ya da kendi metnin.
  Yalnız davetliler görür; kendi mesajına uzun bas → sil, başkasınınkine → şikâyet et.
  📍 düğmesi o anki konumunu kart olarak gönderir (onay ister; gelen kartta uzaklık ve "Yol
  tarifi", D127).
  Mesajlar buluşmayla birlikte bittikten 1 gün sonra silinir
- **Birebir sohbet** (D130): arkadaş kartında **Mesaj**. Hazır mesajlar ("Neredesin? 👀",
  "Yoldayım 🚶"…), metin ya da 📍 konum kartı. Yalnız ikiniz görürsünüz; yeni mesaj Arkadaşlar
  listesinde "💬 Yeni mesaj" ve ana ekrandaki rozetle görünür. Mesajlar 7 gün sonra silinir;
  arkadaşlık biterse sohbet kapanır
- **Bildirimler** (D149): uygulama arka plandayken gelen arkadaşlık isteği, isteğinin kabulü,
  buluşma daveti, buluşmada "X vardı", birebir mesaj, dürt ve "Geliyorum"/"Ben de" telefona
  bildirim olarak düşer; dokununca ilgili
  ekran açılır. Mesajın metni bildirimde yazmaz. Ayarlar → **Bildirimler** ile kapatılır (iOS'ta
  açınca izin ister). Sunucusuz: uygulama çalışırken (arka planda konum paylaşırken) gelir,
  görev listesinden kaydırılınca gelmez. **Demoda:** arkadaşlar mesaja ~12 sn'de yanıt verir,
  dürtene karşılık verir (D150): Ayşe'ye yaz, hemen uygulamadan çık, bildirimi bekle
- **Buluşmaya varış sırası ve 🏁 yarış modu** (D67): katılımcılar noktaya varış sırasıyla
  dizilir ("Varış 18:42"). Oluştururken "Yarış modu" seçilirse ilk gelen 🥇, diğerleri
  "+3 dk 20 sn"; yoldakilerin mesafe/ETA'sı uygulama arka plandayken de güncellenir, biri
  varınca bildirim çıkar. Sürerken bakılmasın diye navigasyonda canlı sıra yok
- **Boş ve hata durumları** (D64): arkadaşın yoksa haritada "Davet et" şeridi; konum izni
  kapalıysa "Aç" şeridi (ayarlardan dönünce paylaşım kendiliğinden başlar); bağlantı uzun süre
  koparsa "Çevrimdışı" şeridi
- Uygulama içi navigasyon: canlı hedef, periyodik/sapma/hedef kayması ile yeniden hesaplama, kalan mesafe ve ETA
- **Yer arama** (D51, D56): üstteki arama çubuğuna "mcdonalds" yaz → yakındakiler mesafesiyle
  listelenir. Yazmadan ☕ Kafe, 🍔 Yemek, 🌳 Park… çiplerine de dokunabilirsin. Harita başka
  semtteyse arama orada yapılır ("Haritadaki bölgede"). "Hepsini haritada göster" sonuçları
  küçük iğnelerle haritaya koyar; iğneye dokununca kartı açılır (D121).
  Seçilen yer haritada kare iğneyle (içinde ☕, 🍔… simgesi; buluşma iğnesi pembe damla, D125)
  gösterilir; kartında açık/kapalı ve saati ("🟢 Açık · kapanış
  23:00", D120), **Yol tarifi**, **Burada buluşma ayarla**, **Google Maps'te aç**
- **Yol tarifi** (D52): yürüyüş ve araç için en çok 3 rota seçeneği (en hızlısı ⚡), adım adım
  talimat listesi; toplu taşıma (metro, vapur, otobüs) tek dokunuşla Google Maps'te
- **Durum** (D53): arama çubuğunun sağındaki avatarına ya da haritada kendine dokun → "📖 Kitap
  okuyorum", "🙋 Müsaitim, gelin!", "🎧 Yalnız kalmak istiyorum" ya da kendi metnin, 1/3/8 saat.
  Arkadaşların haritada avatarındaki rozette ve kartında görür. **Kimler görsün** ile bazı
  arkadaşlardan ya da bir çember dışındakilerden gizlenir; konumları değişmez (D136).
- ORS → düz çizgi fallback, OSRM'e hazır soyut rota katmanı
- Buluşma noktası: oluştur, davet et, kabul/ret, pin sadece kabul edenlerde, katılımcı mesafe/ETA listesi, manuel ve süreli bitiş
- Pastel MapLibre stili (OpenFreeMap): Araç modu 2B, Yürüyüş modu 3B (fill-extrusion; OSM
  yükseklik/kat verisi, verisi yoksa 12 m ≈ 4 kat, D50; İstanbul, Ankara, İzmir, Bursa ve
  Antalya'da bilgisi olmayan binalar uydu verisinden hücre ortalamasıyla yükseltiliyor, D54)
- TR / EN arayüz, uygulama içinden değiştirilebilir
- **Görünüm** (D77): Ayarlar → Görünüm → Sistem / Açık / Koyu. Koyu tema gece moru zemin;
  haritanın üstündeki denetimler açık kalır. Açılış ekranı telefonun gece moduna uyar
- **Vurgu rengi** (D106): Ayarlar → Görünüm → Pembe (varsayılan), Lavanta, Nane, Şeftali,
  Gökyüzü, Limon. Düğmeleri, seçimleri ve haritada kendi avatarının halkasını boyar
- **Harita temaları** (D87, D113, D129): Ayarlar → Görünüm → Harita teması: Pastel
  (varsayılan), Gece, Kâğıt, Yüksek kontrast, Okyanus, Orman, Gün batımı, Neon, Retro atlas,
  Kış; önizlemeli kartlar. **Otomatik gece haritası** (varsayılan kapalı): güneş battıktan
  30 dk sonra Gece, doğduktan 30 dk sonra seçili tema; saatler konumdan telefonda hesaplanır.
  **Mevsimsel tema** (varsayılan kapalı): kış aylarında gündüz Kış
- Mock / Emulator / Firebase modları, seed ve hareket simülatörü
- Gizlilik ve güvenlik (güvenlik denetimi, D37–D40):
  - E-posta ve telefon profilde tutulmuyor. Arkadaş bulma, listelenemeyen özetlerle çalışıyor;
    yalnızca e-postanı ya da telefonunu tam bilen biri seni bulabiliyor. Başkası adına kayıt
    açılamıyor.
  - **Hesabımı sil**: bütün veri ve hesap silinir. Firebase yakın zamanda giriş isterse kimlik
    çıkış yapmadan, e-postaya bağlantı ya da SMS koduyla aynı yerde doğrulanır (D135). Çıkışta son
    konum silinir.
  - Android'de HTTP kapalı, yedekleme kapalı.
  - Giriş şifresiz (D47): SMS kodu ya da e-posta bağlantısı; sızabilecek bir şifre yok.
  - **Karşılama sayfaları** (D85): ilk açılışta girişten önce 4 kaydırmalı sayfa (haritadaki
    arkadaşlar, kontrol sende, buluşma, onay ve izinler); bir kez gösterilir, atlanabilir.
  - **Açık rıza ekranı** (KVKK): girişten sonra, profil ve konumdan önce; 13+ beyanı; kayıt
    sunucuda. Uygulama içinde ve web'de **gizlilik politikası** (TR/EN) ve hesap silme sayfası (D42).
  - **Kullanım koşulları** (TR/EN, D68): yasak içerik, ısrarlı takip yasağı, trafik uyarısı.
    Rıza ekranında ayrı kutuyla kabul edilir; Ayarlar'dan ve web'den okunur.
  - **Engelle / şikâyet et** (arkadaş listesi, arkadaş kartı, gelen istek); Ayarlar →
    Engellenenler (D43).
  - **Çökme raporları** (Firebase Crashlytics, D73): yalnız mağaza derlemesinde, açık rızadan
    sonra ve Ayarlar'dan kapatılabilir; rapora konum, ad, e-posta, telefon ya da kullanıcı
    kimliği eklenmez.
  - **Israrlı takibe karşı** (D71): konumunu görebilen yeni biri eklenince haritada uyarı
    şeridi; kapatılsa da bir hafta sonra, sonra da 30 günde bir "Konumunu N kişi görebiliyor".
  - **App Check** (D75): gerçek Firebase derlemesi isteklerini Play Integrity (Android) /
    DeviceCheck (iOS) ile doğrular; konsolda zorunlu kılınınca sahte istemci kotayı tüketemez
    (kurulum: §5 adım 11).
  - 7 gün güncellenmeyen konum, biten buluşma ve eski istekler kendiliğinden silinir (TTL, D44).
  - Her push'ta gizli bilgi taraması (D45).
  - **Olay müdahale planı** (`docs/OLAY_MUDAHALE.md`, D76): anahtar sızıntısı, kötüye
    kullanım, hatalı kural, kota saldırısı, KVKK 72 saat bildirimi. Yönetici betiği
    `firebase/scripts/delete-user.mjs` bir hesabı kapatır ya da bütün izini siler (önce
    yalnız plan gösterir).
- `flutter analyze` temiz, 865 Dart testi (153'ü erişilebilirlik: %200 yazı, dokunma hedefi,
  etiket, açık ve koyu temada kontrast; 155'i gerçek yazı tipiyle dikey, yatay ve koyu tema ekran
  görüntüsü), 89 Firebase testi (85 kural + 4 yönetici silme betiği; kural kapsamı tam, D102),
  Android APK derleniyor
- Android 14 emülatöründe uçtan uca (CI, her push'ta): kurulum/güncelleme, gerçek izin pencereleri,
  haritanın ekranda çizildiği (piksel analizi), avatarlar, 3B binalar, navigasyon, buluşmalar,
  hayalet mod, durum, yer arama → yer kartı → yol tarifi, birebir ve buluşma sohbeti, arka planda
  paylaşım, arka plandan dönüş; mock ve Firebase Emulator modlarında. Firebase kolunda gerçek
  çevrimdışı sohbet de deneniyor (D142). iOS simülatöründe ve Android 16 (API 36) emülatöründe de
  aynı akış koşuyor
- Çevrimdışıyken arayüz kilitlenmez: mesaj, buluşma, dürt ve durum yanıtı kuyrukta bekleyip
  bağlantı gelince gider (D142); sunucu bir işlemi reddederse "Yapılamadı" bildirimi (D143)

### ⚠️ Eksik / doğrulanmadı (ayrıntılar [BLOCKERS.md](BLOCKERS.md))
- İndirme bağlantısındaki demo APK, bütün testleri geçen son CI çalıştırmasından; sonraki
  özellikler bir sonraki tam çalıştırmayla yayınlanır (BLOCKERS §9).
- Testler gerçek telefonda değil, Android 14 emülatöründe koşuyor. Üreticiye özel pil tasarrufu
  (Xiaomi, Samsung vb.) arka planda paylaşımı durdurabilir: telefonda uygulamayı pil
  kısıtlamasından muaf tut (Ayarlar'daki "Pil tasarrufu paylaşımı kesebilir" satırı telefona
  göre adımları gösterir, D131).
- iOS: CI'da simülatörde derlenip test ediliyor (bkz. [iOS](#10-ios)); gerçek iPhone'a kurmak için
  Apple geliştirici hesabıyla imzalama gerekiyor.
- Uygulama görev listesinden kaydırılıp kapatılınca paylaşım durur.
- Dönüş talimatları (yazılı ve sesli) yalnız ORS anahtarı varken gösterilir.
- Çevrimdışı harita: bulunduğun bölgeyi indirme var (D151); Türkiye PMTiles dosyası gömülü değil.
- Sunucudan anlık bildirim (FCM) yok: Spark planında Cloud Functions yok. Uygulama arka planda
  çalışırken istek, davet, mesaj ve dürt yerel bildirimle geliyor (D149); uygulama tamamen
  kapalıyken gelmiyor. `meetups.progress.arrived` alanı varış bildirimi için hazır.

## 10. iOS

iOS derlemesi için Mac gerekir. GitHub Actions'taki **iOS simulator** işi (macOS makinesi) her
push'ta ve elle başlatmada uygulamayı iPhone simülatörü için derler ve
uçtan uca testi orada çalıştırır ([scripts/ci/ios_e2e.sh](scripts/ci/ios_e2e.sh)). iOS'ta test
sürücüsünün dokunuşları yerel haritaya ulaşmadığı için haritaya dokunma/uzun basma orada elle
denenmeli. Kendi Mac'inde:

```bash
flutter pub get                      # iOS eklentileri Swift paketi; CocoaPods gerekmez (D82)
open ios/Runner.xcworkspace          # Signing & Capabilities → kendi Team'ini seç
flutter run --dart-define-from-file=.env
```

- Minimum iOS 15.5 (maplibre_gl 0.28, D84). Info.plist'te konum izni açıklamaları (TR/EN) ve `UIBackgroundModes: location` tanımlı.
- Xcode'da *Signing & Capabilities → Background Modes → Location updates* işaretli olmalı (Info.plist'ten gelir).

## 11. Çevrimdışı harita (PMTiles)

Harita kaynağı tek bir ayardan gelir (`TILE_SOURCE`). Stil OpenMapTiles şemasını kullanır.

1. OpenMapTiles şemasında bir Türkiye arşivi üret. Örneğin [Planetiler](https://github.com/onthegomap/planetiler)
   ile `turkey.osm.pbf` → `--output=turkey.pmtiles`.
2. Dosyayı telefona koy (ör. uygulamanın dosya klasörüne indir).
3. `.env` → `TILE_SOURCE=pmtiles://file:///data/user/0/app.arkada/files/turkey.pmtiles`
4. Tam çevrimdışı için glyph'leri de yerel bir klasöre koyup `TileSource.pmtiles(..., glyphs: ...)` ile ver.

## 12. Proje yapısı

```
lib/
  main.dart       geliştirme/demo giriş noktası (mock/emulator/firebase)
  main_prod.dart  mağaza giriş noktası (yalnız Firebase, demo kodu yok; D61)
  bootstrap.dart  ikisinin ortak açılışı
  core/        config, backend (mock/emulator/firebase, App Check), auth, geo, routing,
               location, navigation, map_style, places (yer arama), monitoring (Crashlytics)
  data/        modeller + Firestore repoları
  demo/        seed verisi okuma + hareket eden sahte arkadaşlar + mock arka uç (yalnız main.dart)
  features/    onboarding (karşılama), auth, map, friends, navigation, meetups, places,
               status, settings, sharing
               (izin akışı), legal (rıza, politika, koşullar), safety (engelle, şikâyet),
               update (zorunlu güncelleme)
  state/       Riverpod provider'ları, ayarlar, konum takipçisi
  theme/       açık ve koyu tema (D77)
  widgets/     avatar çizimi, zaman biçimi
  l10n/        app_en.arb, app_tr.arb (+ gen/)
assets/seed/seed_data.json   tek kaynak seed (uygulama + emulator scriptleri)
firebase/      firestore.rules, indeksler, kural testleri, seed.mjs, simulate.mjs,
               delete-user.mjs (hesabı kapat / verisini sil; olay müdahalesi, D76)
docs/OLAY_MUDAHALE.md  olay müdahale planı: hızlı frenler, senaryolar, KVKK 72 saat (D76)
docs/play/     Play Console form cevapları (D62); fastlane/metadata/ mağaza metinleri ve görselleri
SECURITY.md   güvenlik açığı bildirimi (GitHub özel bildirim), kapsam (D78)
.github/workflows/  ci.yml (analiz, test, APK, kurallar, emülatör E2E, yayın, iOS),
               signing-key.yml (yalnız özel repoda), building-heights.yml,
               old-key-cache-cleanup.yml (eski imza önbelleğini siler; D78)
scripts/brand/make_icons.py  simge, açılış ve Play görsellerini üretir (D74):
               python3 scripts/brand/make_icons.py (Pillow + numpy; Roboto Flutter SDK'dan)
```

Harita: © [OpenFreeMap](https://openfreemap.org) · © [OpenMapTiles](https://www.openmaptiles.org/) ·
Veri © [OpenStreetMap](https://www.openstreetmap.org/copyright) katkıcıları.

## 13. Güvenlik ve lisans

- **Güvenlik açığı bulursan** herkese açık issue açma: **Security → Report a vulnerability**
  (ayrıntılar [SECURITY.md](SECURITY.md)).
- **Lisans: [MIT](LICENSE) (D157).** Kodu kullanabilir, değiştirebilir, dağıtabilir ve kendi
  projende (ticari dahil) kullanabilirsin; tek şart lisans ve telif notunun kopyada kalması. Garanti
  yoktur. Kodun içindeki üçüncü taraf parçalar kendi lisanslarıyla gelir: Nunito yazı tipi SIL Open
  Font License 1.1 ([OFL.txt](assets/fonts/OFL.txt)), harita verisi © OpenStreetMap katkıcıları
  (ODbL), harita karoları OpenFreeMap/OpenMapTiles, bağımlılıklar kendi lisanslarıyla (uygulamada
  Ayarlar → Lisanslar).
- **Gizli bilgiler repoda yok:** API anahtarları ve imza anahtarı yalnız GitHub gizli
  değişkenlerinde ya da yerel `.env` dosyasında durur (`.env` repoya girmez). CI her push'ta
  `scripts/ci/secret_scan.sh` ile repoyu, gitleaks ile bütün geçmişi tarar (D140).
- **Dış GitHub eylemleri commit'e sabit** (D140): `subosito/flutter-action` ve
  `reactivecircus/android-emulator-runner` etiket yerine commit SHA'sıyla çağrılır; etiket
  sonradan başka koda taşınsa da CI aynı kodu çalıştırır.
- **Dışarıdan gelen PR'lar** CI'da gizli değişkenleri göremez, APK yayımlayamaz. Önbellekte gizli
  bilgi tutulmaz (D78).
