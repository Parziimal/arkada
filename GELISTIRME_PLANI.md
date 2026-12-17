# Arkada: Geliştirme Planı (Yol Haritası)

Bu belge, gece yapılan güvenlik ve gizlilik denetiminin sonucunu ve uygulamanın bundan sonra
nasıl büyüyeceğini anlatıyor. Kapsam: güvenlik altyapısı, gizlilik ve yasal konular, yeni
özellikler, tema ve harita tasarımı, erişilebilirlik, performans, test, yayın ve ölçekleme.
Acil olanlar bu gece yapıldı (✅). Gerisi öncelik sırasıyla aşağıda; zamanla birlikte yaparız.

Kararların gerekçeleri [DECISIONS.md](DECISIONS.md), bilinen sınırlar [BLOCKERS.md](BLOCKERS.md)
dosyasında.

---

## İçindekiler

0. [Nasıl okunur](#0-nasıl-okunur)
1. [Bu gece yapılanlar](#1-bu-gece-yapılanlar)
2. [Güvenlik altyapısı](#2-güvenlik-altyapısı)
3. [Gizlilik ve yasal (KVKK, GDPR, mağazalar)](#3-gizlilik-ve-yasal-kvkk-gdpr-mağazalar)
4. [Tasarım: uygulama teması, harita temaları, görsel dil](#4-tasarım-uygulama-teması-harita-temaları-görsel-dil)
5. [Yeni özellikler (canlı sosyal harita)](#5-yeni-özellikler-canlı-sosyal-harita)
6. [Erişilebilirlik](#6-erişilebilirlik)
7. [Performans, pil ve boyut](#7-performans-pil-ve-boyut)
8. [Çevrimdışı ve dayanıklılık](#8-çevrimdışı-ve-dayanıklılık)
9. [Test ve kalite](#9-test-ve-kalite)
10. [Yayın ve operasyon](#10-yayın-ve-operasyon)
11. [Arka uç ve ölçekleme (maliyet hesabıyla)](#11-arka-uç-ve-ölçekleme-maliyet-hesabıyla)
12. [Kod ve mimari bakımı](#12-kod-ve-mimari-bakımı)
13. [Önerilen sıra (sprintler)](#13-önerilen-sıra-sprintler)
14. [Elle yapılacaklar](#14-elle-yapılacaklar)
15. [Gözden kaçanlar (11 Aralık taraması)](#15-gözden-kaçanlar-11-aralık-taraması)

---

## 0. Nasıl okunur

| Etiket | Anlamı |
|---|---|
| **P0** | Mağazaya çıkmadan önce şart (yasal zorunluluk ya da ciddi güvenlik riski) |
| **P1** | İlk herkese açık sürümde olmalı |
| **P2** | Büyüme: kullanıcı geldikçe |
| **P3** | Sonra / deneysel |
| **S** | ≤ 1 gün iş |
| **M** | 2–4 gün |
| **L** | 1–2 hafta |
| **XL** | 2 haftadan fazla |
| ☁️ | Firebase **Blaze** (kullandıkça öde) planı ya da başka bir sunucu gerekir. Spark'ta olmaz. |
| 🧑 | Hesap açmak ya da konsolda elle bir adım gerekir (bkz. §14) |
| ✅ | Bu gece yapıldı, testlerle doğrulandı |

---

## 1. Bu gece yapılanlar

Denetimde bakılanlar:
- Firestore kuralları, veri modeli ve depo kodu
- Android manifesti, iOS ayarları
- Git geçmişinde gizli bilgi
- CI yetkileri, günlüklere kişisel veri yazılıp yazılmadığı, çıkış davranışı

| # | Bulgu | Önem | Yapılan | Karar |
|---|---|---|---|---|
| 1 | Giriş yapmış **herkes bütün kullanıcıları listeleyip e-posta ve telefonlarını çekebiliyordu** | 🔴 Kritik | `users` listelenemez; e-posta/telefon profilden çıkarıldı | ✅ D37 |
| 2 | Profildeki e-posta/telefonu kimse doğrulamıyordu: biri başkası gibi görünüp aramalarda onun yerine çıkabiliyordu | 🔴 Kritik | Arama artık `lookup/` özetleriyle çalışıyor. Kural özeti Auth jetonundaki **doğrulanmış** e-postadan/telefondan kendisi hesaplıyor | ✅ D37 |
| 3 | Hesap silme yoktu (KVKK/GDPR ihlali; Play ve App Store reddeder) | 🔴 Kritik | Ayarlar → **Hesabımı sil**: bütün veri ve Auth hesabı silinir | ✅ D38 |
| 4 | Çıkış yapınca son konum arkadaşlarda süresiz görünüyordu | 🟠 Orta | Çıkışta konum siliniyor | ✅ D38 |
| 5 | Release APK'da şifresiz HTTP açıktı | 🟠 Orta | HTTP yalnız emulator adreslerine; debug derlemesi serbest | ✅ D39 |
| 6 | Uygulama verisi (oturum jetonu) Google yedeğine ve başka cihaza gidiyordu | 🟠 Orta | Yedekleme ve cihaz aktarımı kapalı | ✅ D39 |
| 7 | İstek/buluşma alanları doğrulanmıyordu: başkası adına "kabul etti" yazılabiliyor, geçmiş/gelecek tarih ve sınırsız başlık girilebiliyordu | 🟡 Düşük | Alan listeleri, uzunluklar, sunucu zamanı, 7 gün sınırı | ✅ D40 |
| 8 | CI jetonunun yetkisi gereğinden genişti | 🟡 Düşük | `permissions: contents: read` | ✅ D40 |
| 9 | Şifre sıfırlama yoktu; kayıtta 6 karakterlik şifre yetiyordu; isim/başlık sınırı yalnız kuralda vardı | 🟡 Düşük | "Şifremi unuttum", 8 karakter + harf + rakam, alan sınırları ekranda | ✅ D41 |
| 10 | KVKK açık rızası, yaş beyanı ve gizlilik politikası yoktu (mağazalar reddeder) | 🔴 Kritik (yasal) | Rıza ekranı + 13+ beyanı (sunucuda kayıt), uygulama içi politika, web'de politika ve hesap silme sayfası | ✅ D42 |
| 11 | Gerçek Firebase'de arkadaş isteği gönderilemiyordu (ters istek okuması kurala takılıyordu; mock'ta görünmüyordu) | 🟠 Orta (hata) | Sorguyla arama; kural testi akışı birebir deniyor | ✅ D43 |
| 12 | Engelleme ve şikâyet yoktu (Play kullanıcı içeriği politikası) | 🟠 Orta | Engelle / şikâyet et, engellenenler listesi; kurallarla zorunlu | ✅ D43 |
| 13 | Uygulamayı bırakanın son konumu, biten buluşmalar ve yanıtsız istekler sonsuza dek kalıyordu | 🟡 Düşük | `expireAt` alanları (konum 7 gün, buluşma +1 gün, istek 30 gün); konsolda TTL açılınca silinir | ✅ D44 |
| — | Git geçmişinde anahtar/şifre var mı? | — | Yok: `.env`, keystore, `google-services` hiç commit edilmemiş; `.gitignore` doğru | ✅ kontrol |
| — | Günlüklere konum/kişisel veri yazılıyor mu? | — | Hayır: yalnız harita hata kodları | ✅ kontrol |

Doğrulama:
- 44 Firestore kural testi (öncesi 20)
- 62 Dart testi (öncesi 45): hesap silme, rıza, engelleme ve şikâyet ekran testleri dahil
- Gerçek Auth emulator jetonlarıyla ayrı bir istemci betiği
- Yerel release APK derlemesi
- CI'da emülatörde uçtan uca test (mock + Firebase emulator modu)

---

## 2. Güvenlik altyapısı

### 2.1 Firebase App Check: P0 · M · 🧑 (kod ✅ D75)
**Sorun:** APK'nın içindeki Firebase yapılandırması gizli değildir, olamaz da. Biri bunu çıkarıp
kendi programıyla Firestore'a istek atabilir. Kurallar veriyi korur, ama sahte istemci:
- Spark kotasını tüketebilir (günde 50 bin okuma),
- sahte hesaplar açıp istek spam'i yapabilir.

**Çözüm:** App Check, isteğin gerçekten mağazadan yüklenmiş ve değiştirilmemiş Arkada'dan
geldiğini kanıtlar. Ücretsizdir.
- Android: Play Integrity sağlayıcısı (günde 10 bin standart istek ücretsiz).
- iOS: şimdilik DeviceCheck (D75). App Attest, Apple hesabında yetki (entitlement) açılınca.
- Hata ayıklama derlemesi: "debug provider". Jeton konsola elle eklenir, repoya girmez.
  CI'daki testler emulator modunda çalıştığı için App Check'e hiç girmez.

**Adımlar:**
1. ✅ `firebase_app_check` paketi; `Backend.initFirebase` içinde, `Firebase.initializeApp`'ten
   hemen sonra (yalnız `BACKEND=firebase`). `APP_CHECK=auto|debug|off` (D75).
2. 🧑 Konsolda App Check → uygulamaları kaydet (Android için SHA-256 imza parmak izi;
   iOS için DeviceCheck anahtarı). README §5 adım 11.
3. **Önce yalnız izle** (metrics): 1–2 hafta "doğrulanmamış istek" oranına bak.
4. Sonra Firestore ve Auth için **Enforce** aç.

**Dikkat:** Play Integrity, Play'den yüklenmemiş APK'larda (bizim demo APK'mız) başarısız olur. Bu
yüzden demo derlemesi mock modda kalmalı; gerçek Firebase derlemesi Play iç test kanalından dağıtılmalı.

### 2.2 Firebase API anahtarını kısıtlama: P0 · S · 🧑
Google Cloud Console → APIs & Services → Credentials → anahtarı seç:
- **Application restrictions:** Android apps → paket adı `app.arkada` + imza SHA-1;
  iOS apps → bundle id.
- **API restrictions:** yalnızca Identity Toolkit, Token Service, Cloud Firestore, Firebase
  Installations, (ileride) FCM Registration, App Check.

Bu, anahtar çalınsa bile başka uygulamadan ya da başka API'ye kullanılmasını zorlaştırır.

### 2.3 Kimlik doğrulama sertleştirmesi: P0/P1
| İş | Öncelik | Not |
|---|---|---|
| E-posta doğrulaması | ✅ | Doğrulanmadan e-postayla bulunamaz (D37). E-posta bağlantısıyla girenin adresi kendiliğinden doğrulanmış sayılır (D47). |
| Şifre politikası | ✅ (gereksiz) | Şifre yok: giriş SMS kodu ya da e-posta bağlantısıyla (D47). Konsolda yalnız demo/tohum hesapları için e-posta/şifre sağlayıcısı açık kalabilir; gerçek projede kapatılabilir. |
| E-posta numaralandırma koruması | P0 · 🧑 | Açık kalsın (yeni projelerde varsayılan): "bu e-posta kayıtlı mı" sorusu dışarıdan yanıtlanamaz. |
| **SMS pompalama (toll fraud) koruması** | P0 · S · 🧑 ☁️ | Telefon girişi açılırsa: Authentication → Settings → **SMS region policy** → yalnız Türkiye (+90) ve gerçekten gereken ülkeler. Saldırganlar pahalı ülkelere SMS gönderterek fatura şişirir. Blaze'de **bütçe uyarısı** şart. |
| Şifresiz giriş | ✅ | Telefona SMS kodu (Blaze, ~0,03 $/SMS) ya da e-postaya tek kullanımlık bağlantı (Spark, ücretsiz). Hesap ilk girişte açılıyor; "Şifremi unuttum" kaldırıldı (D47). |
| iOS Universal Links | P1 · S · 🧑 | E-posta bağlantısı iOS'ta bugün tarayıcıda açılıyor; kullanıcı "Bağlantıyı yapıştır" ile tamamlıyor. `apple-app-site-association` (Hosting) + Associated Domains (Xcode, Apple Team ID) ile doğrudan uygulamada açılır. |
| Android bağlantı doğrulaması | P1 · S · 🧑 | `.env`'e yayın anahtarının SHA-256'sını `ANDROID_CERT_SHA256` olarak yaz → `npm run deploy:hosting`. Yoksa bağlantı tarayıcıda açılır, yapıştırma yolu çalışır. |
| Hassas işlemde yeniden giriş | ✅ | Hesap silmede (D38): çıkış yapmadan, aynı yerde açılan ekranda oturumdaki e-postaya bağlantı ya da telefona SMS kodu; doğrulanınca silme onayı sürer (D135). Numara/e-posta değiştirme eklenince aynı ekran kullanılacak. |
| Oturum iptali | P2 · S ☁️ | Numara/e-posta değişince veya "tüm cihazlardan çık" denince diğer cihazlardaki oturumları kapat (`revokeRefreshTokens`, Admin SDK). |
| Google / Apple ile giriş | P2 · M | Şifresiz girişe tek dokunuşla ek. Google girişi eklenirse App Store kuralı gereği **Apple ile giriş** de eklenmeli. Aynı kişinin telefon + e-posta yöntemlerini tek hesaba bağlamak (`linkWithCredential`) da burada. |
| İki adımlı doğrulama (MFA) | P3 · M ☁️ | Identity Platform'a yükseltme gerekir. Konum uygulaması için iyi bir isteğe bağlı seçenek. |

### 2.4 Kötüye kullanımı sınırlama ve engelleme: P1 · M (engelleme + şikâyet ✅ D43; hız sınırı kaldı)
Spark'ta sunucu kodu yok, ama kurallarla da hız sınırı konabilir.

**Teknik:** her kullanıcının `rate/{uid}` belgesinde `lastRequestAt` alanı tutulur. İstek
oluşturma ile aynı toplu yazımda bu belge de güncellenir. Kural `getAfter()` ile ikisinin aynı
anda yazıldığını ve önceki değerin en az 10 sn önce olduğunu denetler:

```
// friendRequests create içinde:
&& getAfter(/databases/$(database)/documents/rate/$(me())).data.lastRequestAt == request.time
&& (!exists(/databases/$(database)/documents/rate/$(me()))
    || get(/databases/$(database)/documents/rate/$(me())).data.lastRequestAt
         < request.time - duration.value(10, 's'))
```

**Bu gece denendi, bilinçli olarak ertelendi. Tasarım tuzakları:**
- *Gün sınırı ve telefon saati:* Kural yalnız sunucu saatini (`request.time`) bilir. Uygulama
  "bugün" ya da "pencere doldu mu" kararını telefonun saatiyle verirse, saati yanlış bir telefon
  hiç istek gönderemeyebilir. Çözüm: sayaca `at: serverTimestamp()` yazmak. Kural reddederse
  diğer dalla (sayaç sıfırla / artır) bir kez yeniden denemek.
- *Toplu yazımla aşma:* Tek bir sayaç artışıyla aynı toplu yazıma 500 istek konabilir. Çözüm:
  sayaç belgesine o anki istek kimliğini (`last = rid`) yazmak; kural
  `getAfter(rate).data.last == rid` diye denetler. Böylece toplu yazım başına tek istek geçer.
- *Sıfırlama hilesi:* Sayaç belgesini silip yeniden oluşturmak. Çözüm: aynı gün içinde sayaç
  azalamaz; silme yalnız profil silindikten sonra (hesap silme).
- *Asıl savunma:* App Check (§2.1). O olmadan saldırgan yeni hesaplar açıp sınırı aşar. Sıra:
  önce App Check, sonra (Blaze varsa) Cloud Function ile sunucu tarafı sayaç; kurallarla sınır
  ancak bunlar yoksa.

**Engelleme:** ✅ D43
- `users/{uid}/blocked/{otherUid}` belgeleri.
- Kurallar:
  - Engellediğim kişi bana istek gönderemez (`!exists(.../users/$(to)/blocked/$(me()))`).
  - Beni buluşmaya davet edemez (davetli listesi döngüsüz kontrol edilemediği için davet kabul
    edilirken istemci + kural birlikte).
  - Engellenince arkadaşlık iki taraftan silinir.
- Arayüz: arkadaş kartında "Engelle". Ayarlar → Engellenenler.

**Şikâyet:** ✅ D43. `reports/{id}` (yalnız oluşturma, kimse okuyamaz; Firebase konsolundan bakılır).
Play politikası, kullanıcı içeriği (isim, fotoğraf, buluşma başlığı) olan uygulamalarda şikâyet
yolu ister.

### 2.5 OpenRouteService anahtarını uygulamadan çıkarma: P1 · M
Şu an ORS anahtarı derlemede APK'ya gömülüyor ve çıkarılabilir (BLOCKERS §7). Seçenekler:

| Seçenek | Maliyet | Artı | Eksi |
|---|---|---|---|
| **Cloudflare Worker vekil** (önerilen) | Ücretsiz (günde 100 bin istek) | Anahtar Worker gizli değişkeninde. Worker Firebase ID jetonunu Google'ın açık anahtarlarıyla doğrular, kişi başı hız sınırı uygular (KV). | Ayrı bir hesap 🧑 |
| Cloud Functions vekil | ☁️ Blaze (ayda 2 milyon çağrı ücretsiz) | Her şey Firebase'de | Faturalandırma açılmalı |
| Kendi OSRM sunucun | Küçük bir VPS (~5 $/ay) | Anahtar yok, sınırsız | Bakım; Türkiye verisini güncel tutmak |

Uygulamada `RouteService` zaten soyut. `ProxyRouteService` tek bir sınıf olarak eklenir, ID
jetonunu `Authorization` başlığında gönderir.

### 2.6 Gizli bilgi yönetimi: P1 · S

> **Durum:** Basit tarama ✅ (D45): `scripts/ci/secret_scan.sh` CI'da her push'ta; commit öncesi
> kanca için `git config core.hooksPath scripts/hooks`. Geçmiş taraması temiz.
- Kural aynen sürüyor: gizli bilgi **asla** repoya girmez. `.env` + `.gitignore`, CI'da GitHub
  Secrets.
- `--dart-define` ile APK'ya giren her değer **çıkarılabilir**. Oraya yalnız herkese açık
  yapılandırma konur (Firebase ayarları gibi). Gerçek sırlar (ORS anahtarı, servis hesabı)
  sunucu tarafında durur (§2.5).
- **gitleaks** taraması:
  - Yerelde `scripts/hooks` kancası (kendi tarayıcımız); gitleaks istenirse elle.
  - ✅ CI'da (D140): kural işinde, sürümü ve SHA-256'sı sabit ikiliyle bütün commit geçmişi
    (~3 sn).
- Anahtar sızarsa: hemen döndür (yenisini üret, eskisini sil), git geçmişinden temizle
  (`git filter-repo`), etkisini kontrol et (§2.12).

### 2.7 Bağımlılık ve tedarik zinciri: P1/P2 · S
- **Dependabot yalnız güvenlik uyarıları** (pub, npm, github-actions; açma adımı BLOCKERS §9 🧑).
  Haftalık sürüm güncellemeleri çok sayıda PR açar. Ayda bir elle `flutter pub outdated`.
- GitHub Action'larını commit SHA'sına sabitleme (`actions/checkout@<sha> # v4`). ✅ Dış
  (üçüncü taraf) eylemler sabit (D140): `subosito/flutter-action` v2.24.0,
  `reactivecircus/android-emulator-runner` v2.38.0. GitHub'ın kendi `actions/*` eylemleri ana
  sürüm etiketinde kaldı (güncellemeleri kendiliğinden gelsin). Sabit SHA'ları güncellemek elle:
  ayda bir `git ls-remote --tags` ile yeni sürüme bakılır.
- `osv-scanner` ile `pubspec.lock` ve `package-lock.json` taraması (P2, CI'da ayda bir zamanlı).
- `third_party/fake_cloud_firestore` yamalı kopyası: üst sürüm yeni sürüm çıkarınca yamanın hâlâ
  gerekip gerekmediğine bak.

### 2.8 Uygulama ikilisini sertleştirme: P1 · S
- ✅ `flutter build appbundle --obfuscate --split-debug-info=build/symbols`: Dart kodu karıştırılır
  (`scripts/release/build_store.sh`).
  Sembol dosyaları Crashlytics'e yüklenir, repoya değil.
- R8 küçültme (Android tarafı, varsayılan açık).
- Demo/mock kodu (`DemoWorld`, `fake_cloud_firestore`, seed) **üretim derlemesinden
  çıkarılmalı** (§12.2): saldırı yüzeyini ve boyutu küçültür.
- Sertifika sabitleme (pinning) **önerilmez**: Google sertifikaları sık döner, uygulama kırılır.
  Firebase SDK'ları zaten TLS ve Google kök sertifikalarını kullanıyor.
- Root/jailbreak tespiti: P3. Konum uygulamasında sahte GPS (mock location) tespiti daha anlamlı:
  ✅ D133: `isMocked` ise belgede `mock: true`, arkadaşın kartında "konum doğrulanamadı".

### 2.9 Konumun uçtan uca şifrelenmesi (E2EE): P3 · XL
Bugün Firestore konumu Google sunucularında şifreli saklıyor (at rest) ve TLS ile taşıyor. Ancak
proje sahibi (ve Google) konumu okuyabilir. Tam gizlilik için:
1. Her kullanıcı cihazda bir X25519 anahtar çifti üretir; açık anahtar profilde durur.
2. Konumu paylaştığım her arkadaş için ortak bir simetrik anahtar türetilir.
3. `locations/{uid}` bunun yerine `sharedLocations/{uid}/to/{friendUid}` = şifreli
   `{lat, lng, ...}` olur. Her arkadaş için ayrı yazım: N arkadaş = N yazım.
4. Arkadaşlıktan çıkınca o kişinin belgesi silinir; anahtar artık işe yaramaz.

**Bedelleri:**
- Yazım sayısı arkadaş sayısıyla çarpılır (Spark'ta imkânsız; Blaze'de pahalı).
- Çoklu cihaz desteği zorlaşır (anahtar yedekleme).
- Sunucu tarafında "vardı" bildirimi hesaplanamaz.

Öneri: ürün oturana kadar ertele. Bunun yerine §3'teki şeffaflık ve saklama süreleri, ayrıca
"yaklaşık konum" seçeneği (§5.9, ✅ D110).

### 2.10 Günlük, izleme, alarm: P1 · S · 🧑
- ✅ **Crashlytics** (D73; konsolda açmak 🧑). Rızaya bağlı, Ayarlar'dan kapatılır, varsayılan
  kapalı. Günlüğe konum, e-posta, telefon yazılmaz; uid de yazılmaz (rapor hesaba bağlı değil).
- Firebase konsolunda kullanım uyarıları. Blaze'de **bütçe uyarısı** (ör. 5 $ / 20 $ / 50 $).
- Firestore "Usage" sekmesi: okuma/yazma sıçramaları kötüye kullanımın ilk belirtisidir.
- Bir gün Blaze'e geçilirse: Cloud Audit Logs (yönetici işlemleri) ve Firestore PITR (7 günlük
  geri alma).

### 2.11 Güvenlik testleri: P1 · S (sürekli)
- Kural testleri her kural değişikliğinde genişler (şu an 88; ayrıca yönetici silme betiğinin
  testleri).
- ✅ Kural kapsamı (D102): `npm run test:rules` testlerden sonra emulator'ün kapsam raporunu
  denetliyor (`firebase/scripts/rules_coverage.mjs`). Hiç denenmemiş ya da hep aynı sonucu veren
  bir kural ifadesi varsa CI'ın kural işi düşer. Görsel rapor:
  `http://localhost:8080/emulator/v1/projects/demo-arkada-rules:ruleCoverage.html`.
- Yılda bir **OWASP MASVS L1** kontrol listesiyle elden geçirme: depolama, ağ, kimlik, kod
  kalitesi, platform etkileşimi.
- ✅ Firebase modunda uçtan uca "hesabı sil" testi (D94): CI'ın Firebase emulator kolunda
  hesap silinip sunucuda verinin kalmadığı denetleniyor.

### 2.12 Olay müdahale planı: P1 · S ✅ (D76)
`docs/OLAY_MUDAHALE.md`: kim, ne zaman, ne yapar. Gerekenler:
- Anahtar sızarsa döndürme adımları (Firebase API anahtarı, ORS, imza anahtarı yükleme kodu).
- Kötü niyetli kullanıcıyı kapatma (konsol → Authentication → Disable; verisini silme betiği).
- Kural hatası canlıya çıkarsa geri alma (`firebase deploy` geçmişinden önceki kurallar).
- KVKK'ya göre veri ihlalinde **72 saat** içinde Kurul'a bildirim. İlgili kişilere bildirim
  metni şablonu.

---

## 3. Gizlilik ve yasal (KVKK, GDPR, mağazalar)

> Hukuki danışmanlık değildir. Yayından önce bir avukata gösterilmeli.

### 3.1 Gizlilik politikası ve aydınlatma metni: ✅ taslak (D42) · 🧑 avukat okuması

> **Durum:** Aşağıdakilerin hepsini içeren TR/EN taslak `assets/legal/` altında. Uygulamada
> Ayarlar → Gizlilik politikası; web'de Firebase Hosting (`/gizlilik`, `/privacy`).

İçermesi gerekenler:
1. Veri sorumlusu: uygulamayı yayınlayan kişi (iletişim e-postası).
2. İşlenen veriler:
   - İsim, fotoğraf.
   - E-posta/telefon: yalnız Firebase Auth'ta. Firestore'da yalnız özeti tutulur.
   - **Anlık konum** (son konum; geçmiş tutulmaz), hız, yön, doğruluk.
   - Arkadaş listesi, buluşmalar.
3. Amaçlar: arkadaşlarla konum paylaşımı, buluşma, yol tarifi.
4. Hukuki sebep: açık rıza (konum) ve sözleşmenin ifası (hesap).
5. **Yurt dışına aktarım:** Firebase/Google sunucuları. KVKK md. 9: açık rıza ya da standart
   sözleşme. Firestore bölgesi olarak `europe-west` seçmek GDPR açısından da iyi.
6. Hizmet sağlayıcılar: Google Firebase, OpenFreeMap (harita karoları: IP adresi görür),
   OpenRouteService (yol tarifi: başlangıç ve bitiş noktası gönderilir).
7. Saklama süreleri (§3.3).
8. Haklar: erişim, düzeltme, silme (**uygulama içinde var**, D38), itiraz. Başvuru yolu.
9. 13 yaş altı kullanamaz (§3.7).

Barındırma: GitHub Pages (ücretsiz) → `https://<kullanıcı>.github.io/arkada/gizlilik`. Uygulamada
Ayarlar → Hakkında → "Gizlilik politikası" bağlantısı ve kayıt ekranında onay kutusu.

### 3.2 Açık rıza akışı: ✅ D42

> **Durum:** Rıza ekranı girişten sonra, profil ve konum izninden önce geliyor; kayıt
> `users/{uid}/private/consent` içinde (plandaki `{version, acceptedAt, locale}` + `ageConfirmed`).

- İlk açılışta (konum izninden önce) kısa ve anlaşılır bir ekran:
  - Ne paylaşılıyor, kimle, ne zaman.
  - Yurt dışına aktarım cümlesi.
  - "Kabul ediyorum" düğmesi.
- Rıza kaydı `users/{uid}/private/consent` içinde: `{version, acceptedAt, locale}`. Yalnız sahibi
  okur.
- Politika değişince sürüm artar, yeniden onay istenir.
- Mevcut izin akışı (önce "kullanırken", sonra "her zaman", her adım açıklamalı) Google'ın
  "belirgin açıklama" şartıyla zaten uyumlu.

### 3.3 Saklama süreleri ve otomatik silme (TTL): ✅ D44 (`deploy --only firestore` ile açılır)
Firestore **TTL politikaları**, belgedeki bir zaman damgası geçince belgeyi kendiliğinden siler.
Silmeler kotadan sayılır; Spark'ta kullanılabilirliği konsolda kontrol edilmeli.

| Koleksiyon | Alan | Süre | Neden |
|---|---|---|---|
| `locations` | `expireAt` = updatedAt + 7 gün | 7 gün | Uygulamayı bırakan kişinin konumu sonsuza dek durmasın |
| `meetups` | `expireAt` = expiresAt + 1 gün | Bitişten 1 gün sonra | Eski buluşmalar birikmesin |
| `friendRequests` | `expireAt` = createdAt + 30 gün | 30 gün | Yanıtsız istekler |
| (ileride) `pokes`, `notifications` | | 1–7 gün | |

Kod değişikliği küçük: yazımlara `expireAt` alanı eklenir, kurallarda alan listesine girer.

### 3.4 "Verilerimi indir": ✅ D104
Ayarlar → Verilerimi indir: profil, arkadaş listesi, istekler, buluşmalar ve son konum tek bir JSON
dosyasında, paylaşım menüsüyle. KVKK md. 11 / GDPR md. 15 ve 20 (erişim ve taşınabilirlik).
Hesap silmenin dokunduğu bütün yollar okunuyor; başkalarının verisi (konumu, hakkımdaki şikâyet)
yok. Gizlilik politikasının "Hakların" bölümünde anlatılıyor.

### 3.5 Google Play şartları: P0 · 🧑
| Şart | Durum / yapılacak |
|---|---|
| **Uygulama içinden hesap silme** | ✅ D38 |
| **Web'den hesap silme isteği bağlantısı** (Data safety formunda zorunlu URL) | ✅ D42: `https://<proje-id>.web.app/hesap-silme` (Firebase Hosting; `npx firebase deploy --only hosting`) |
| **Arka planda konum** beyan formu + video | ✅ Metin ve 30 sn'lik video senaryosu hazır: `docs/play/README.md` §4 (D62). Videoyu 🧑 çeker. |
| **Ön plan servisi türü (Android 14)**: `location` | Manifestte var. Play Console'da FGS beyanı ve video. |
| **Data safety** formu | ✅ Cevaplar hazır: `docs/play/README.md` §3 (D62). Kesin + yaklaşık konum, ad, e-posta, telefon, kullanıcı kimliği, fotoğraf, kullanıcı içeriği. Paylaşım: yok (hizmet sağlayıcılar ve kullanıcının başlattığı aktarım sayılmaz). |
| Hedef SDK | Flutter'ın `targetSdk` değeri her yıl Play şartına göre yükseltilmeli (Ağustos sonu). |
| **Yeni kişisel hesaplarda kapalı test** | En az **12 test kullanıcısı, 14 gün** kapalı testte kalmadan üretime çıkılamıyor. Arkadaş grubunla erkenden başla. |
| Kullanıcı içeriği politikası | ✅ Şikâyet ve engelleme (D43) |

### 3.6 App Store şartları: P1 · 🧑
- Konum izin metinleri (`NSLocationWhenInUseUsageDescription`,
  `NSLocationAlwaysAndWhenInUseUsageDescription`) var. Türkçe/İngilizce `InfoPlist.strings`
  eklenmeli (P1 · S).
- Hesap silme ✅. Gizlilik etiketleri (nutrition labels) formu.
- İnceleme notu: demo hesabı (`demo@arkada.app`) ve arka plan konumunun nasıl test edileceği.

### 3.7 Yaş sınırı: ✅ D42 (13+ beyanı rıza ekranında)

- Kayıtta doğum yılı ya da "13 yaşından büyüğüm" onayı.
- 13–18 arası için KVKK'da veli onayı tartışmalı. En güvenli yol: politika ve mağaza
  sınıflandırmasında **13+** (konum paylaşma uygulamalarında yaygın sınır), açık rıza metninde vurgu.

### 3.8 Tasarımdan gizlilik ilkeleri (korunacak)
- **Konum geçmişi sunucuda tutulmaz**: yalnız son konum. Bu ilke yeni özelliklerde de korunmalı;
  §5.10'daki geçmiş cihazda kalır.
- Varsayılanlar gizlilikten yana:
  - Yeni arkadaşla paylaşım açık başlıyor (arkadaş olmanın amacı bu), ama tek dokunuşla kapanıyor.
  - Hayalet mod ve "kimler görüyor" ekranı ön planda.
- Her yeni alan için "gerçekten gerekli mi?" sorusu sorulur (veri minimizasyonu).

---

## 4. Tasarım: uygulama teması, harita temaları, görsel dil

### 4.1 Bugünkü durum
- **Uygulama:** pastel; açık, koyu ve sistem teması (D77).
  - `AppColors`: pembe `#FF8FAB`, lavanta `#CDB4DB`, nane `#B9FBC0`, krem `#FBF6EF`,
    mürekkep `#4A3F55`.
  - Material 3, yuvarlak kartlar (20 px), hap düğmeler.
- **Harita:** tek stil, `PastelPalette` (`lib/core/map_style/map_style.dart`). Renkler sabit;
  yaklaşık 27 renk belirteci. 2B/3B bina modu var.
- Avatarlar: fotoğraf ya da emoji, renkli halka. Buluşma iğnesi pembe damla.

**Kavram görselleri** (`docs/temalar/`, `node docs/temalar/render.cjs` ile yeniden üretilir; renk
kaynağı `docs/temalar/temalar.json`):

![Görünüm ayarları: açık ve koyu](docs/temalar/gorunum-ayarlari.png)

### 4.2 Tema altyapısı (önce bu): P1 · M · kısmen ✅ (D77: uygulama renkleri ve tema ayarı; harita teması kalan)
Bütün tema işlerinin temeli. Tek seferde yapılır, sonra her tema yalnız bir renk tablosu ekler.

1. **Renk belirteçleri** (önerilen değerlerin tamamı `docs/temalar/temalar.json` içinde):
   - `MapPalette` sınıfı `PastelPalette`'in bütün alanlarını içerir (değerleri sabit değil, örnek
     alanı).
   - `MapTheme { id, ad (TR/EN), palet, koyu mu, 3B bina opaklığı, yazı tipi yığını, iğne rengi,
     avatar halkası rengi, rota çizgisi rengi, doğruluk dairesi rengi }`.
2. `MapStyleBuilder(source, theme)`: stil JSON'u temadan üretilir. Katman yapısı aynı kalır.
3. **Uygulama renkleri:** `ThemeExtension<ArkadaColors>`:
   - `pin`, `avatarRing`, `mapScrim`, `sheetBg`, `success`, `warning`, `ghost`.
   - Koddaki sabit `AppColors.*` ve `Colors.white` kullanımları bu belirteçlere taşınır. Böylece
     koyu tema "beyaz kart" sürprizleri yaşamaz.
4. **Ayarlar** (SharedPreferences):
   - `themeMode`: sistem / açık / koyu.
   - `accent`: vurgu rengi.
   - `mapTheme`: harita teması kimliği.
   - `mapThemeAuto`: gece otomatik geçiş.
5. **Sağlayıcı:** `mapStyleProvider` temayı izler. Tema değişince MapLibre stili yeniden yüklenir.
   Avatar resimleri ve katmanlar `onStyleLoaded` ile yeniden eklenmeli. Mevcut kodun bunu
   yaptığı **test edilmeli**: CI'da "tema değiştir → iğne hâlâ ekranda" piksel kontrolü.
6. **CI piksel kontrolü** iğne rengine bakıyor (`#FF8FAB`). Ya iğne rengi temalar arasında sabit
   kalır, ya da test temanın iğne rengini `E2E_PIN` satırıyla bildirir.

### 4.3 Uygulama teması: açık / koyu / sistem: P1 · M ✅ (D77)
**Koyu pastel paleti (öneri):**

| Belirteç | Açık (bugün) | Koyu (öneri) |
|---|---|---|
| Zemin (scaffold) | `#FBF6EF` krem | `#17141F` |
| Yüzey (kart, alt pencere) | `#FFFFFF` | `#221D2E` |
| Yüzey üstü yazı | `#4A3F55` | `#EDE7F6` |
| İkincil yazı | `#6B5E70` | `#B9AFC8` |
| Birincil (vurgu) | `#FF8FAB` | `#FF8FAB` (koyu zeminde 7,8:1) |
| İkincil | `#CDB4DB` | `#B79CED` |
| Üçüncül (başarı) | `#B9FBC0` | `#7EDC9B` |
| Hata | Material varsayılanı | `#FF6B81` |
| Girdi alanı dolgusu | `#FFFFFF` | `#2A2438` |

`ColorScheme.fromSeed(seedColor: accent, brightness: ...)` kullanılır, sonra yüzeyler bu tabloyla
ezilir. Sistem modunda harita teması da otomatik "Gece"ye geçebilir (§4.5).

### 4.4 Vurgu rengi seçimi: P2 · S ✅ D106 (Material You hariç)
Ayarlarda 6 renk noktası:
- Pembe `#FF8FAB`, Lavanta `#B79CED`, Nane `#5FD3A0`, Şeftali `#FFA987`, Gökyüzü `#6EC1FF`,
  Limon `#F7D35C`.
- Android 12+'da "Sistem renkleri" (Material You, `dynamic_color` paketi) seçeneği. *Yapılmadı:*
  yeni bir paket ve iOS'ta karşılığı yok; altı renk şimdilik yeterli (D106).
- Vurgu rengi düğmeleri, seçili sekmeyi ve kendi avatarımın halkasını boyar. Arkadaşların
  avatarları kendi seçtikleri rengi korur.

### 4.5 Harita temaları: ✅ D87, D113, D129 (on tema)
![On harita teması aynı mahallede](docs/temalar/harita-temalari.png)

**Kontrast ölçütleri:**
- Bütün temalar WCAG kontrastına göre seçildi.
- Etiket/zemin hedefi ≥ 4,5:1 (küçük metin). Gece temasında yazı açık, zemin koyu.
- Harita iğnesinin zemine karşı kontrastı 3:1'in altında kalırsa iğnenin etrafına koyu bir
  çerçeve konur.

| # | Tema | Karakter | Zemin | Su | Park | Bina (2B) | Bina (3B yüksek) | Ana yol | Otoyol | Etiket | Su etiketi | İğne |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | **Pastel** (varsayılan) | Bugünkü, şekerleme tonlar | `#FBF6EF` | `#BFE3F2` | `#CFEFC9` | `#EADFF2` | `#C9B3E0` | `#FFE3B8` | `#FFC9B9` | `#6B5E70` (5,6) | `#355F75` (5,1)¹ | `#FF8FAB` + `#C2185B` çerçeve² |
| 2 | **Gece** | Koyu lacivert, yumuşak mor; gece otomatik | `#1E1B2E` | `#22385A` | `#1F3B33` | `#2E2A45` | `#4A4170` | `#5B4B6E` | `#7A5C7E` | `#E3DAF2` (12,4) | `#9CC3E6` (6,4) | `#FF8FAB` (7,8) |
| 3 | **Kâğıt** (minimal) | Gri-beyaz, sade; avatarlar öne çıkar | `#F7F7F5` | `#D6E2EA` | `#E6EDE3` | `#E4E4E0` | `#CFCFCA` | `#ECE8DF` | `#E3DACB` | `#4F5358` (7,2) | `#3D5E73` (5,2) | `#E84A6F` (3,5) |
| 4 | **Yüksek kontrast** ✅ D113 | Erişilebilirlik; kalın yol kenarları | `#FFFFFF` | `#5AA9F5` | `#7FD17F` | `#BDBDBD` | `#8A8A8A` | `#FFD400` (siyah kenar) | `#FF7A00` (siyah kenar) | `#000000` (21) | `#002E5E` (5,4) | `#C2005A` (6,1) |
| 5 | **Okyanus** ✅ D129 | Maviler, ferah | `#EEF6FA` | `#86CBEA` | `#CDEBDF` | `#D3E3EE` | `#9FC3DB` | `#BEE3F8` | `#8DC9EE` | `#24506B` (7,9) | `#1D4F6E` (4,9) | `#E0487A` (3,6) |
| 6 | **Orman** ✅ D129 | Toprak ve yeşil | `#F3F1E7` | `#A7D3D9` | `#A9D8A0` | `#D9D3C1` | `#B8AE92` | `#F2D59A` | `#E7B56F` | `#3E4A35` (8,3) | `#245860` (4,9) | `#C94B3B` (4,1) |
| 7 | **Gün batımı** ✅ D129 | Şeftali, pembe, mor | `#FFEFE5` | `#C3B8F0` | `#FAD6C4` | `#F7C8C2` | `#E89BB1` | `#FFC59E` | `#FF9E8C` | `#6A3E5A` (7,6) | `#4E3F8F` (4,7) | `#E2557E` (3,2) |
| 8 | **Neon** ✅ D129 | Koyu, parlak yollar | `#0D0F1A` | `#0F2A44` | `#0F2B22` | `#191D33` | `#2C2F5A` | `#00E5FF` | `#FF2BD6` | `#E6E9FF` (15,9) | `#6FD3FF` (8,7) | `#FF2BD6` (6,0) |
| 9 | **Retro atlas** ✅ D129 | Sepya, eski harita | `#F4E9D2` | `#A9C7C4` | `#CFD8A8` | `#DCC9A6` | `#BFA780` | `#E9C98F` | `#D99A6C` | `#5A4632` (7,4) | `#244B48` (5,4) | `#C8553D` (3,6) |
| 10 | **Kış** (mevsimsel) ✅ D129 | Karlı, buz mavisi; Aralık–Şubat | `#F4F8FB` | `#BFD9EA` | `#E3EEF2` | `#E8EEF5` | `#C8D6E5` | `#DCE8F3` | `#C7D9EA` | `#425566` (7,2) | `#2D5675` (5,3) | `#D94A7A` (3,8) |

¹ Pastel su etiketi `#5C8FA8` sadece 2,6:1 kontrasttaydı (küçük yazı için düşük); bu gece
`#355F75` yapıldı ✅.
² Pembe iğne krem zeminde 2,0:1. İğnenin etrafına 3 px `#C2185B` çerçeve (5,5:1) eklendi ✅
(D91). CI piksel kontrolü bozulmadı (gövde rengi aynı). Bu sırada damladaki boşluk da düzeltildi.

**Yapıldı (D87):** Pastel, Gece, Kâğıt; otomatik gece (varsayılan kapalı); Ayarlar → Görünüm'de
önizlemeli kartlar. Önizlemeler PNG değil, temanın paletiyle çizilen küçük bir widget (aşağıdaki
Playwright adımına gerek kalmadı). İğne çerçevesi ✅ (D91). Koyu harita denetimleri ✅ (D88). Gece dokunuşları ✅ (D93: kıyı
parıltısı, sıcak tonlu yüksek binalar). Yüksek kontrast ✅ (D113). **5–10 ✅ (D129):**
Okyanus, Orman, Gün batımı, Neon (koyu; yollarda parıltı), Retro atlas (kahverengi yol kenarı),
Kış (karlı park) ve "Mevsimsel tema" anahtarı. Ara renkler (arazi, yol kenarı, hale…)
temanın karakterine göre seçildi; etiket kontrastı testli. Paletler tablodakinden ayrı
iğne rengi kullanmıyor: iğnenin koyu çerçevesi (D91) her zeminde yetiyor. Kalanlar aşağıda
*henüz yok* diye işaretli.

**Temaya özel dokunuşlar:**
- **Gece:** ✅ D93
  - Bina pencerelerine benzeyen ince ışık noktaları (3B modda `fill-extrusion` üst rengi biraz
    sarı). Yapılan: yüksek binalar sıcak leylak tonuna (`#6E5A7A`) kayıyor; gerçek pencere
    deseni için sprite gerekir, ileride.
  - Su üstünde yumuşak parıltı. Yapılan: kıyı boyunca bulanık açık mavi çizgi (`water-glow`).
  - Otomatik geçiş: cihazda güneşin batış saati hesaplanır (konum + tarih; ağ gerekmez).
    Batıştan 30 dk sonra Gece, doğuştan 30 dk sonra seçili gündüz teması.
- **Kış:** ✅ D129
  - ✅ Parklar karla kaplı (açık gri-mavi).
  - ✅ İsteğe bağlı kar yağışı (D139): haritanın üstünde, dokunuşları geçiren, hareket azaltma
    açıksa kapanan hafif bir Flutter katmanı; varsayılan kapalı, saniyede 24 kare.
  - ✅ "Mevsimsel tema" açıksa kış aylarında gündüz Kış: Aralık–Şubat, güney yarıkürede
    Haziran–Ağustos. Otomatik geceyle birlikte: kış gecesi Gece.
- **Retro atlas:** ✅ D129 (yazı tipi ve doku hariç)
  - Serif yazı tipi: OpenFreeMap'in glyph sunucusunda "Noto Serif" yok (14 Aralık'ta
    denendi, 404); şimdilik Noto Sans.
  - ✅ Yollar kahverengi kenarlı.
  - Zeminde çok hafif kâğıt dokusu: MapLibre `background-pattern` ile küçük bir sprite.
    *Henüz yok* (sprite gerekir).
- **Neon:** ✅ D129
  - ✅ Ana yollara `line-blur` ile parıltı: geniş bulanık katman, üstünde ince parlak dolgu.
  - ✅ Avatar halkaları da neon (D138): arkadaşlar camgöbeği, ben vurgu rengim.
- **Yüksek kontrast:** ✅ D113
  - Yol kenarları siyah ve kalın.
  - Etiket haleleri kalın.
  - 3B binalar kapalı (karmaşayı azaltır).
  - Erişilebilirlik ayarı "kontrastı artır" açıksa önerilir.

**Seçici arayüzü** (Ayarlar → Görünüm → Harita):
- Yatay kaydırılan kartlar. Her kartta temanın **gerçek önizlemesi** (aynı semtin küçük harita
  görüntüsü) ve adı.
- Önizlemeler derleme zamanında üretilir:
  1. `dart run tool/export_map_styles.dart`: her tema için stil JSON'u.
  2. `node tool/render_thumbnails.mjs`: maplibre-gl-js + Playwright (başsız tarayıcı) ile Kadıköy
     merkezli 320×200 PNG. Sonuç `assets/map_themes/<id>.png`.
  Uygulamadaki kartlar bunun yerine paletten çizilen küçük bir widget (D87). Aynı iki adım
  geliştirici aracı olarak var: `tool/map_preview/` (D93, README §7); yeni tema denerken
  gerçek karolar üzerinde PNG verir.
- Seçince harita arkada canlı değişir; alt pencere yarı saydam olduğu için kullanıcı hemen görür.
- "Otomatik gece teması" anahtarı ve "Mevsimsel tema" anahtarı.

**Testler:**
- Her temanın stil JSON'u geçerli ve bütün katmanları içeriyor (birim testi).
- **Kontrast testi:** Dart'ta WCAG formülü; etiket/zemin ≥ 4,5, iğne ≥ 3 (çerçeveyle).
- Ayarlar ekranının "golden" görüntü testleri (açık/koyu).
- CI: tema değiştirip iğne piksel kontrolü (§4.2).

### 4.6 Avatarlar ve iğneler: P2
- **Avatar çerçeveleri:** halka rengi + isteğe bağlı küçük rozet: 🔋 düşük pil, 🚗 araçta,
  🎧 meşgul, 👻 hayalet (yalnız kendime).
  - ✅ Durum rozeti (D53, 🎧 dahil), araçtaki arkadaşa 🚗 ve hayalet modda kendi avatarıma 👻
    (D101). 🔋 düşük pil rozeti ✅ (D116): pil paylaşımı isteğe bağlı, varsayılan kapalı.
- ✅ **Hareket animasyonu** (D107): konum güncellenince avatar eski yerden yenisine 600 ms'de
  kayar. ✅ Hareket ediyorsa altında hafif "nabız" dalgası (D132): yalnız konum
  güncellenince, 1,2 sn'de genişleyip söner (sürekli animasyon yok, harita boşta kare çizmez).
- ✅ **Kümeleme** (D123): çok yakın arkadaşlar üst üste binince tek avatarda "+2"; dokununca
  kamera ayıracak kadar yaklaşır, aynı yerdeyseler "Burada 3 arkadaş" listesi açılır.
- **Renk körlüğü:** iğne türleri yalnız renkle değil şekille de ayrılır (buluşma: damla;
  ev/iş: kare; ben: ok).
  - ✅ Yerler kare (D125): arama sonuçları ve seçilen yer koyu mor çerçeveli lavanta kare,
    içinde kategori simgesi (☕ 🍔 🌳…); buluşma pembe damla 📍 olarak kaldı. Önceden ikisi
    aynı iğneydi. Ev/iş haritada gösterilmiyor (D111, yalnız telefonda); "ben" vurgu
    renkli halkayla ayrılıyor.
  - ✅ "Ben: ok" (D126): hareket ederken kendi konumumda gidilen yöne bakan vurgu renkli ok.
- ✅ **Durum yazısı** (D96): avatar dokununca açılan kartta "1,2 km kuzeydoğuda · 🚶 yürüyor"
  (ya da "🚗 araçta"), altında "3 dk önce güncellendi". Hareket yalnız konum 2 dakikadan
  tazeyse yazılır.

### 4.7 Hareket ve etkileşim: P2 · M ✅ (D128)
- Sevimli, "zıplayan" bir his:
  - ✅ Alt pencereler yay (spring) eğrisiyle açılır (D128): 420 ms, hedefi ~%3 geçip oturur.
  - ✅ Avatarlar dokununca hafif zıplar (D128): 450 ms'de ~%14 büyüyüp hafifçe çöker.
  - ✅ Ağır işlem bitince küçük bir konfeti (buluşmaya herkes varınca, D112).
- ✅ **Dokunsal geri bildirim** (D90, D100): istek kabul, "Geliyorum", uzun basma (buluşma
  oluştur), navigasyonda varış, yarışta biri varınca.
- **Hareket azaltma:** sistem ayarı açıksa (`MediaQuery.disableAnimations`) animasyonlar kısa ve
  sade. ✅ Avatar kayması ve kamera geçişleri bu ayarda kapalı (D107, D108); alt pencereler
  doğrudan açılıyor, avatar zıplamıyor (D128).

### 4.8 Yazı tipi ve simge: P1/P2 · S
- ✅ Yuvarlak, sıcak bir yazı tipi (D103): **Nunito** (OFL lisansı, uygulamaya gömülü, 5
  kalınlık, ~650 KB). Türkçe karakterler tam. Haritadaki yazılar glyph sunucusundan geldiği için
  haritada Noto Sans kalıyor. Ayarlar'da "Açık kaynak lisansları" sayfası.
- ✅ **Uygulama simgesi** (P1, D74): `scripts/brand/make_icons.py` ile üretiliyor.
  - ✅ Uyarlanabilir simge.
  - ✅ Android 13 "temalı simge" için tek renkli katman.
  - ✅ Demo sürümünde "DEMO" şeridi (yanlış uygulamayı açma karışıklığını önler).
  - ✅ Bildirim simgesi ve Play görselleri (512 simge, 1024×500 tanıtım görseli).
- ✅ **Açılış ekranı** (P1, D74, D77): ortada simge; zemin gündüz krem, telefon gece
  modundaysa koyu (Android 7–12+ ve iOS).

### 4.9 Karşılama (onboarding): ✅ (D85)
3–4 sayfalık kaydırmalı tanıtım:
1. "Arkadaşların haritada": canlı avatar animasyonu.
2. "Kontrol sende": hayalet mod (✅ süreli: 1 saat / 3 saat / sabaha kadar, D134) ve kişi bazında
   gizleme.
3. "Buluş": uzun basıp buluşma noktası.
4. Açık rıza (§3.2) ve izinlere geçiş.

Her sayfa tek cümle, büyük illüstrasyon, alt kısımda ilerleme noktaları.

**Yapıldı (D85):** temiz kurulumda girişten önce bir kez. Çizimler görsel dosyası olmadan
widget olarak çizildi ve hafifçe oynuyor ("hareketi azalt" açıkken duruyor). Her sayfada
"Atla" ve dil anahtarı var. Uçtan uca testler sayfaları geçiyor; release duman testi "Atla"ya
dokunuyor.

### 4.10 Boş ve hata durumları: ✅ (D64) · harita kartı P2
Her boş liste için küçük bir illüstrasyon ve tek bir eylem:
- ✅ "Henüz arkadaşın yok → Arkadaş ekle / Davet bağlantısı paylaş" (§5.2): ana ekranda şerit,
  Arkadaşlar ekranında iki düğme.
- ✅ Çevrimdışı şeridi (5 sn'den uzun kopmalarda).
- Harita yüklenemedi kartı (yeniden dene): ertelendi, stil uygulamanın içinden yükleniyor.
- ✅ Konum izni kapalı şeridi: izin akışı, uygulama ayarları ya da telefonun konum ayarları;
  dönünce paylaşım kendiliğinden başlar.

### 4.11 Gerçeğe yakın bina yükseklikleri: ✅ 1. ve 2. adım (D50, D54) · sonrası P2 · M–L
- ✅ Bilgisi olmayan bina 5 m yerine 12 m (≈ 4 kat); `hide_3d` dış hatları 3B'de çizilmiyor.
- ✅ 5 büyük şehirde bilgisi olmayan binaya uydu verisinden (GHSL / WSF3D, ≈ 90 m hücre) hücre
  ortalaması veriliyor (yol (b), D54).
- Sonraki: bina bina yükseklik (3D-GloBFP, Global Building Atlas) için kendi karolarımız. İki yol:
  - (a) Büyük şehirler için kendi bina karolarımız (PMTiles): Geofabrik Türkiye + GHSL →
    tippecanoe → Firebase Hosting / Cloudflare R2. Haritada ikinci bir kaynak olarak yalnız
    bina katmanı. Bakımı: ayda bir yeniden üretim (CI'da zamanlanmış iş).
  - (b) Uygulama içinde: yürüyüş modunda görünen binaları sorgulayıp şehir başına küçük bir
    GHSL ızgarasıyla (İstanbul ≈ 600 KB) GeoJSON katmanı olarak yeniden çizmek. Sunucu yok,
    ama binalar karoda birleşik geldiği için ayırmak pahalı.
- **OSM'e katkı:** şehir merkezlerindeki yüksek binalara `building:levels` eklemek herkes için
  kalıcı düzeltme (OpenFreeMap haftalık güncelleniyor).

---

## 5. Yeni özellikler (canlı sosyal harita)

Sıra, kullanıcıya değer / iş miktarı oranına göre.

### 5.1 Anlık bildirimler (FCM): P1 · M–L · ☁️ (yerel ara çözüm ✅ D149)
✅ **Ara çözüm (D149):** uygulama arka planda çalışırken (konum paylaşımı) istek, isteğin
kabulü, buluşma daveti, buluşmada varış, birebir mesaj, dürt ve "Geliyorum"/"Ben de" için
yerel bildirim gösteriyor; dokununca ilgili ekran açılıyor; Ayarlar'da "Bildirimler" anahtarı. Uygulama kapalıyken gelmez; aşağıdaki
sunucu yolu onu çözer.

Bildirimler:
- Arkadaşlık isteği geldi / kabul edildi.
- Buluşma daveti.
- "X buluşma noktasına vardı".
- "X seni dürttü" (§5.6).

**Neden sunucu gerekiyor?** Bildirimi bir sunucunun göndermesi gerekir. Gönderme anahtarı asla
uygulamaya konmaz.

| Yol | Plan | Nasıl |
|---|---|---|
| **Cloud Functions** (önerilen) | ☁️ Blaze (ayda 2 milyon çağrı ücretsiz, bütçe uyarısıyla) | Firestore tetikleyicileri: `friendRequests` oluşunca, `meetups.progress.*.arrived` true olunca → FCM |
| Cloudflare Worker | Spark kalır | Uygulama, isteği yazdıktan sonra Worker'ı ID jetonuyla çağırır. Worker jetonu doğrular, Firestore'dan (REST + servis hesabı) gerçekten istek olduğunu kontrol eder, FCM HTTP v1 ile gönderir. Servis hesabı Worker gizli değişkeninde. |

**Uygulama tarafı:**
- `firebase_messaging`.
- Cihaz jetonu `users/{uid}/private/devices/{token}` (yalnız sahibi).
- Bildirim izni akışı zaten var.
- Ayarlarda bildirim türlerine göre aç/kapa.

### 5.2 Davet bağlantısı ve QR kod: ✅ D63
Yapılan: bağlantı + QR gösterme + paylaş/kopyala, `arkada://` şeması, Hosting'de davet sayfası,
kurallar ve testleri. Uygulama içi QR okuyucu yerine telefonun kamerası kullanılıyor (ek izin
yok). Kalan: iOS Universal Links (Apple ekibi gerekiyor).
E-posta/telefon paylaşmadan arkadaş ekleme. Gizlilik için en iyisi.

**Veri ve kurallar:**
- `invites/{rastgele 10 karakter}` = `{ownerUid, ownerName, expiresAt (48 sa), uses}`.
- Kurallar: oluşturma sahibinden; okuma giriş yapmış herkes (`get`); listeleme kapalı.

**Akış:**
- Bağlantı `https://arkada.app/i/AB12CD34EF`. Alan adı yoksa GitHub Pages ya da `arkada://i/...`
  özel şeması.
- Android App Links ve iOS Universal Links ile uygulama açılır. Uygulama yoksa mağaza sayfası.
- Açan kişi bağlantı sahibine otomatik istek gönderir; sahibi tek dokunuşla kabul eder.

**QR:**
- `qr_flutter` ile profil QR'ı, `mobile_scanner` ile okuma.
- Yan yana iki kişi saniyede arkadaş olur.

### 5.3 Engelleme ve şikâyet: ✅ D43
Ayrıntılar §2.4'te (hız sınırı kaldı).

### 5.4 Pil seviyesi: P2 · S ✅ (D116; isteğe bağlı, varsayılan kapalı)
- `battery_plus`. Konum yazımına `battery` (0–100) ve `charging` alanları; kurallarda tür
  denetimi.
- Avatarda %15 altında 🔋 rozeti. Arkadaşa "telefonu ölmek üzere" ipucu.
- Kişi bazında gizlenebilir.

### 5.5 Yerler: Ev, İş, Okul: P2 · M ✅ D111 (yalnız cihazda; geofence ve bildirim hariç)
- Kullanıcı kendi yerlerini işaretler. Yerler yalnız cihazda ya da `users/{uid}/private/places`
  içinde tutulur.
  - ✅ Ayarlar → Yerlerim, "Buradayım" ile; yalnız cihazda (D111). Haritadan seçmek yok.
- Cihaz içi geofence:
  - Android Geofencing API.
  - iOS `CLCircularRegion` (en fazla 20 bölge).
- Giriş/çıkışta arkadaşa "Ayşe eve vardı" bildirimi (§5.1) ya da avatar altında "🏠 evde"
  etiketi. Koordinat paylaşmadan.
  - ✅ Etiket (D111): konum her yüklendiğinde telefonda hesaplanıyor (150 m'de girer, 250 m'de
    çıkar), konum belgesine yalnız `place: home|work|school`. Geofence yok: etiket konum
    yüklemesinin hızında değişiyor. Bildirim §5.1'i bekliyor.
- Gizlilik: yerin kendisi paylaşılmaz, yalnız "evde" durumu.

### 5.6 "Dürt" ve hızlı tepkiler: P2 · S–M ✅ D109 (anlık bildirim hariç)
- Arkadaşın avatarına uzun bas → 👋 ❤️ 😂 🔥 🫶.
  - ✅ Arkadaş kartında beş düğme (D109); 🫶 yerine 🤗 (eski Android'de 🫶 kutu görünüyor).
    Avatara uzun basmak haritada buluşma oluşturuyor; oraya konmadı.
- `pokes/{id}` (TTL 1 gün), bildirim §5.1.
  - ✅ `users/{alıcı}/pokes/{gönderen}`, TTL 1 gün. Bildirim yok (Spark): alıcı uygulamayı
    açınca haritada görür.
- Kurallar: yalnız arkadaşa, dakikada en çok 5 (hız sınırı §2.4).
  - ✅ Yalnız arkadaşa; aynı kişiye en sık 10 sn'de bir (dakikada en çok 6).

### 5.7 Sohbet: P2 · L (buluşma sohbeti ✅ D122, birebir ✅ D130)
- Önce **buluşma sohbeti** (daha basit: katılımcılar belli), sonra birebir.
  - ✅ Buluşma sohbeti (D122): `meetups/{id}/messages/{mid}`; okuma yalnız davetliler, yazma
    yalnız reddetmemiş davetli, kendi adına, buluşma sürerken.
  - ✅ Metin (en çok 500) ve hazır mesajlar: "Yoldayım 🚶", "Biraz gecikeceğim ⏰", "Vardım 📍",
    "Tamam 👍".
  - ✅ Moderasyon: uzun basınca başkasının mesajı şikâyet (metni şikâyete ekleniyor); kendi
    mesajını gönderen, herhangi birini buluşma sahibi siler.
  - ✅ TTL: buluşmayla birlikte, bittikten 1 gün sonra (7 gün yerine; buluşmadan uzun
    yaşamasın).
  - ✅ Konum kartı (D127): "Konumumu gönder" (onaylı; hayalet modda kapalı); gelen kartta
    uzaklık + yön ve "Yol tarifi".
  - ✅ Birebir sohbet (D130): `chats/{a~b}/messages`, yalnız iki arkadaş okur/yazar;
    `users/{uid}/threads` dizini tek dinlemeyle "yeni mesaj" rozeti; TTL 7 gün; arkadaşlık
    bitince kapanıyor. Arkadaş kartında "Mesaj", listede "💬 Yeni mesaj".
  - Kalan: anlık bildirim (Spark'ta Functions yok, §3).

### 5.8 Gruplar / aile çemberleri: P2 · L (yalnız cihazda ✅ D124)
- ✅ Yalnız cihazda sürüm (D124): Ayarlar → Çemberlerim; ad + simge, üyeler, toplu "konumumu
  bu çemberle paylaş" (mevcut kişi bazlı `shareLocation`'ı topluca değiştirir); arkadaş
  listesinde çember çipleri, seçilen çember haritayı da süzer ("👪 Haritada yalnız Aile").
  Sunucuda karşılığı yok, kurallar değişmedi.
- Kalan (paylaşılan çember): herkesin gördüğü ortak çember, üyelik onayı, çember sohbeti.
- "Aile", "Okul", "Takım" gibi çemberler. Konum paylaşımı çember bazında açılıp kapanır.
- Model: `circles/{id}` = `{owner, members[], name}` + üyelik onayı. Paylaşım kuralı mevcut
  `friends.shareLocation` mantığının çember versiyonu.
- Haritada çember filtresi.

### 5.9 Yaklaşık konum paylaşımı: P2 · S ✅ D110
- Kişi bazında "yalnız semt" seçeneği.
- Gönderen cihaz o kişi için konumu ~1 km ızgaraya yuvarlar. Ayrı bir belge gerekir
  (`approxLocations/{uid}`), okuma kuralı da ona göre.
- Avatar haritada yarı saydam ve büyük bir daire olarak görünür.

### 5.10 "Bugün" (cihazda kalan geçmiş): P3 · M ✅ (D115)
- Opt-in. Günün rotası ve uğranan yerler **yalnız cihazda** tutulur, sunucuya gitmez.
  SQLite yerine `shared_preferences`, gün başına bir anahtar (D115).
- 7 gün sonra kendiliğinden silinir. Günün izini görmek, gizlilikten ödün vermeden.

### 5.11 Rehberden arkadaş bulma: P3 · M
- Rehber izni verilirse telefon numaraları cihazda normalleştirilir ve **özetlenir**.
  Her biri için `lookup/p_<özet>` okunur (D37 dizini hazır).
- Numaralar sunucuya gönderilmez; yalnız özetleri sorulur.
- Hız sınırı gerekir: 500 kişilik rehber = 500 okuma. Spark'ta günde birkaç kişi.
  Blaze'de toplu bir Function daha verimli.

### 5.12 Uygulama kapalıyken paylaşım: P1 · M–L
BLOCKERS §4: kullanıcı uygulamayı görev listesinden kaydırınca paylaşım duruyor.
- **Android:**
  - Ön plan servisini uygulama sürecinden bağımsız çalıştırmak (`stopWithTask=false` +
    `START_STICKY`).
  - Ya da her 15 dk'da WorkManager ile "son konumu yükle" (dakikalık hassasiyet yok, ama sıfırdan
    iyi).
  - ✅ Pil iyileştirme muafiyeti rehberi (D131): Ayarlar'da, gerekiyorsa "Pil tasarrufu
    paylaşımı kesebilir"; genel yol + üreticiye özel yol (Xiaomi, Samsung, Huawei, OPPO, vivo),
    "Ayarları aç". İzin doğrudan istenmiyor (Play kısıtı).
- **iOS:** "önemli konum değişikliği" (significant-change) servisi. Uygulama kapalı olsa bile iOS
  uygulamayı ~500 m'de bir uyandırır.

### 5.13 Sesli navigasyon ve daha iyi rota: P2 · M
- ✅ Sesli yönlendirme (D117): ORS talimatlarını telefonun kendi sesiyle okur. `flutter_tts`
  yerine küçük yerel kanal (eklenti iOS'a CocoaPods getirecekti).
- ✅ Dönüş okları, adıma kalan uzaklık, rotadan çıkınca "Rota yeniden hesaplandı" (D119).
  Şerit bilgisi yok (ORS vermiyor).
- ✅ Rota seçenekleri (en çok 3), adımlar listesi, her yere yol tarifi (D52).
- ✅ Toplu taşıma: şimdilik Google Maps'e devrediliyor (D52).
- Uygulama içi toplu taşıma (P3 · L · ☁️): İBB GTFS açık verisi (metro, Marmaray, vapur,
  otobüs) + kendi MOTIS/OpenTripPlanner sunucusu. Transitous bugün İstanbul'da yalnız otobüsü
  biliyor; kapsamı genişlerse sunucusuz kullanılabilir.

### 5.16 Haritada yer arama: ✅ D51, D120, D121
- Photon (OSM, anahtarsız) + ORS yedeği, yakına göre sıralı; yer kartından yol tarifi, buluşma,
  Google Maps.
- ✅ Son aramalar (yalnız cihazda, en çok 6).
- ✅ Kategori kısayolları (☕ kafe, 🍔 yemek, 🧁 tatlı, 🍻 bar, 🌳 park, 🎬 sinema), Photon'un
  kategori filtresiyle; Overpass gerekmedi (D56).
- ✅ "Haritadaki bölgede": harita başka semtteyse arama orada (D56).
- ✅ Açık/kapalı saatleri (D120): OSM `opening_hours`, kart açılınca yalnız o yerin kimliğiyle
  Overpass'tan.
- ✅ Sonuçların hepsi haritada, küçük iğnelerle; iğneden yer kartı (D121).
- Ölçek (P2 · ☁️): Photon adil kullanım sınırına yaklaşınca kendi Photon sunucusu (Türkiye verisi,
  ~2 GB) ya da ücretli bir sağlayıcı.

### 5.17 Durum ("ne yapıyorum"): ✅ D53
- 8 hazır durum + kendi metni, 1/3/8 saat; haritada rozet, kartta ve listede metin.
- ✅ "🙋 Müsaitim" diyen arkadaşa tek dokunuşla "Geliyorum 👋" (D65); sahibi haritadaki durum
  şeridinde görür.
- ✅ Başka durumlara "Ben de ☕" (D118); "🎧 Yalnız kalmak istiyorum"a yanıt yok.
- ✅ Yalnız seçili arkadaşlara durum (D136): durum penceresinde "Kimler görsün"; kişi başına
  ya da tek dokunuşla "yalnız bu çember". Kurallar okumayı ve yanıtları süzüyor.
- Sonra (P2 · S–M): "🙋 Müsaitim" diyen yakındaki arkadaş için ve "Geliyorum" için anlık
  bildirim (FCM, §5.1).

### 5.18 İleri saatli buluşma: ✅ D153
- Buluşma oluştururken "Ne zaman?": şimdi ya da saat seç (bugün geçtiyse yarın). Süre
  başlangıçtan sayılır; listede ve ayrıntıda "Başlangıç: yarın 19:00".
- Kabul edene başlamadan 15 dk önce yerel hatırlatma (uygulama arka planda çalışırken, D149).
- Kurallar: başlangıç gelecekte ve bitişten önce; sonradan değiştirilemez.
- ✅ Paylaş (D156): başlık, başlangıç ve Google Maps bağlantısı.
- Sonra (P3): başlangıç saatini değiştirmek, birkaç gün sonrası için tarih seçmek.

### 5.19 Simge kısayolları: ✅ D152
- Uygulama simgesine uzun basınca hayalet mod, buluşmalar, arkadaşlar.

### 5.20 Yenilikler penceresi: ✅ D155
- Güncellemeden sonra bir kez; Ayarlar → Yenilikler ile yeniden.

### 5.14 Ana ekran widget'ı: P3 · L
- Android `home_widget`: en yakın 3 arkadaş ve mesafeleri.
- iOS WidgetKit: Swift tarafında ayrı kod.

### 5.15 Saat uygulamaları: P3 · XL
Wear OS / Apple Watch: buluşma ETA'sı ve "yanına git" oku.

---

## 6. Erişilebilirlik

| İş | Öncelik | Ayrıntı |
|---|---|---|
| Ekran okuyucu için harita alternatifi | ✅ D58, D92 | Arkadaş listesi yakından uzağa, "Ayşe, 1,2 km kuzeydoğuda, 3 dk önce"; karttan "Yanına git". Ekran okuyucu açıkken haritada en yakın arkadaşı söyleyen ve listeyi açan şerit; buluşmalar listesinde de uzaklık ve yön (D92). |
| Anlamlı etiketler | ✅ D57, D106 | Bütün düğmelerin ekran okuyucu etiketi ve çift dokunma eylemi var; `accessibility_test.dart` her ekranda denetliyor. |
| Yazı büyütme | ✅ D57 | 19 ekran %200 yazıda taşmasız (testli). Harita üstü kontroller en çok 1,3 kat büyüyor. |
| Kontrast | ✅ D57, D113 | Uygulama ekranlarında metin kontrastı WCAG AA (testli, D57). Su etiketi düzeltildi ✅ (§4.5 ¹). Yüksek kontrast harita teması ✅ (§4.5 #4, D113): telefonda "kontrastı artır" açıksa Görünüm'de öneriliyor. |
| Hareket azaltma | ✅ D107, D108 | §4.7. Sistemde "animasyonları kaldır" açıkken avatarlar kaymıyor (D107), kamera ana haritada ve navigasyonda doğrudan yeni yerine geçiyor (D108). |
| Renk körlüğü | ✅ D125 | §4.6: buluşma damla, yer kare + kategori simgesi; arkadaş yuvarlak avatar, ben vurgu halkası. |
| Dokunma hedefleri | ✅ D57 | En az 48×48 dp; harita üstü düğmeler dahil testli. |
| Dil | ✅ | TR/EN; yeni metinler her iki dosyaya. Eksik çeviri kontrolü ✅: `test/core/l10n_test.dart` iki dosyada aynı anahtarları, boş metin olmamasını ve aynı yer tutucuları denetliyor. |

---

## 7. Performans, pil ve boyut

### 7.1 APK boyutu: P1 · S
Demo APK **~90 MB**: dört işlemci mimarisinin kütüphaneleri bir arada.
- Play'e **App Bundle (AAB)** yüklenince her telefon yalnız kendi mimarisini indirir (~25–35 MB).
- ✅ GitHub'daki demo için arm64 APK'sı (D98): **~33 MB**, evrenselin yanında ikinci dosya.
  `--split-per-abi` yerine test edilen APK'dan başka mimariler çıkarılıp aynı anahtarla
  imzalanıyor; sürüm kodu aynı kalıyor, iki dosya birbirinin üstüne kurulabiliyor.
- ✅ `fake_cloud_firestore` ve demo seed üretim derlemesinden çıkarıldı (§12.2, D61).

### 7.2 Harita gömme modu (D36): P1 · S (ölçüm)
- Hybrid Composition, GPU'suz CI emülatöründe yavaş, gerçek telefonda hızlı olmalı. **Ölçmek
  gerek:**
  - Düşük seviye bir Android (ör. 3 GB RAM) üzerinde `flutter run --profile`.
  - Harita açıkken alt pencere aç/kapa sırasında kare süreleri (DevTools).
- Kötüyse: maplibre_gl'in yeni sürümleri izlenir. TextureView donma hatası düzelirse
  `MAP_VIEW=texture`'a dönülebilir.
- ✅ **maplibre_gl 0.28 geçişi (D84):** mantıksal piksel, `androidView` ile Hybrid
  Composition, test sahteleri `MapLibrePlatform`'a taşındı, en düşük iOS 15.5. CI #43'te
  ana, Firebase ve iOS kolları yeşil. API 36 deneme kolunda (D89).
- **Emülatör GPU modu (D82):** Flutter 3.50 ile `swangle` modu emülatörü çökertiyor; iki E2E
  işi de `swiftshader_indirect`'te ve iğnenin ekranda piksel olarak çizildiği (`check_pins`)
  denetlenemiyor. maplibre_gl 0.28 ile de denendi (CI #43): emülatör yine çöktü, deneme kolu
  kaldırıldı. Yeni bir emülatör ya da Flutter sürümünde yeniden denenir.

### 7.3 Pil: P1/P2
Bugünkü politika (D59): hareketsizken 10 dk, hareketliyken ~15 sn, araçta ~10 sn.
"Hareketsiz" yarıçapı GPS doğruluğuna göre 30–100 m.
- ✅ **Arkadaş dinleyicileri** (D59): uygulama 30 sn'den uzun arka plandayken arkadaş konumu,
  durumu, profili, buluşmalar ve dakika sayacı dinlenmiyor. Dönünce anında yeniden başlıyor.
- ✅ **Bina içi GPS sapması** (D59): masada duran telefon artık "yürüyor" sayılmıyor.
- ✅ **Görünmeyen harita** (D60): arka plandayken haritaya yazım yok; navigasyonda gerçek rota
  2 dk'da bir yenileniyor; buluşma ilerlemesi yalnız anlamlı değişince yazılıyor.
- **Uyarlamalı GPS** (P1 · M · 📱): cihaz şu an hep yüksek doğruluk, 5 sn. Hareketsizken
  "dengeli güç" + 30–60 sn aralık.
  - Akışı yeniden kurmak Android 12+'da arka planda yasak (D35).
  - Yerli `FusedLocationProviderClient` ile ön plan servisini durdurmadan istek önceliği
    değiştirilmeli.
  - Gerçek telefonda/emülatörde denenmeli.
- **Hareket tanıma** (P2 · M): Android Activity Recognition / iOS CoreMotion. "Durgun" kesinleşince
  GPS tamamen kapanır, yalnız hareket algılanınca açılır. Pilde en büyük kazanç; Play'de ek izin
  beyanı gerektirir.
- ✅ **Toplu yükleme** (D114): kötü bağlantıda örnekler biriktirilir, yalnız sonuncusu gönderilir
  (zaten son konum modeli; kuyrukta tek yazım kalmalı).
- Pil ölçümü (📱): Android Battery Historian ile 1 saatlik gerçek kullanım; hedef < %4/saat.

### 7.4 Açılış ve akıcılık: P2 · S
- Açılış süresini ölç (`flutter run --trace-startup`). Seed/demo yalnız demo derlemesinde.
- ✅ Profil fotoğrafı bir kez çözülüyor (D137): önceden arayüzdeki avatar her çizimde base64'ü
  yeniden çözüyor, resim önbelleği bulamıyordu. Haritadaki avatar PNG'leri imzayla önbellekte.
  Fotoğraflar küçük (seçilirken en çok 128 px, %70 kalite); ayrı isolate gerekmedi.
- ✅ Harita güncellemeleri topluca yapılıyor: değişiklikler 150 ms bekletilip tek eşitlemede
  birleşiyor, biri sürerken gelenler tek ek turda toplanıyor (D46, `CoalescingRunner`).

---

## 8. Çevrimdışı ve dayanıklılık

| İş | Öncelik | Ayrıntı |
|---|---|---|
| Çevrimdışı şeridi | ✅ D64 | Bağlantı yokken üstte "Çevrimdışı: konumun bağlantı gelince gönderilecek". Firestore bekleyen yazımları zaten kuyrukta tutuyor. |
| Çevrimdışı harita indirme | ✅ D151 | Ayarlar → Çevrimdışı harita: bulunduğun yerin ≈ 20 × 20 km'si (z8–14, ~30 MB) MapLibre çevrimdışı veritabanına; ilerleme, liste, silme. Haritada baktığın bölge de indirilebilir (D152); bölgeler semt adıyla listelenir (D154). Kalan: şehir PMTiles dosyası (BLOCKERS §5). |
| Rota yedeği | ✅ | ORS yoksa düz çizgi (D16). |
| Çevrimdışı yazımlar | ✅ D142 | Sohbet, buluşma, dürt ve durum yanıtı sunucu onayını en çok 4 sn bekler; sonra yazım kuyrukta kalır, arayüz kilitlenmez. Engelleme/şikâyet bilerek onay bekler. Beklenmeyen yazımlar (istek kabul/ret, davete yanıt) reddedilirse kısa bildirim (D143). |
| Hata sınırları | ✅ D95 | Sürümde bir ekran parçası çizilemezse gri kutu yerine "Bu bölüm gösterilemedi" kartı: "Tekrar dene" (aynı parçayı yeniden çizer) ve "Ana ekrana dön"; hata Crashlytics'e (D73). |

---

## 9. Test ve kalite

**Bugün** (15 Aralık 2026, D143):
- 865 Dart birim/ekran testi (gerçek yazı tipiyle ekran görüntüleri dahil), 85 kural testi ve 4
  yönetici betiği testi.
- Android emülatöründe iki modda (demo ve Firebase emülatörü) uçtan uca test, piksel
  kontrollü; API 36'da ayrıca bir koşu.
- İzin akışı testi, release APK duman testi.
- iOS simülatör işi (her push'ta ve elle başlatınca, D83).

| İş | Öncelik | Ayrıntı |
|---|---|---|
| Gerçek cihaz | P1 · M · 🧑 | **Firebase Test Lab**: Spark'ta günde 5 fiziksel + 10 sanal cihaz testi ücretsiz. Haftada bir Samsung + Xiaomi + Pixel üzerinde entegrasyon testi. |
| Firebase modunda hesap silme | ✅ D94 | Uçtan uca testin son bölümü hesabı ayarlardan siliyor (iki modda); Firebase kolunda `check_deleted.mjs` emulator'de Auth kaydının ve bütün verinin gittiğini yönetici yetkisiyle denetliyor. |
| Tema testleri | ✅ D87, D88 | §4.5: her harita temasında etiket kontrastı ≥ 4,5:1 (birim testi), Gece temasında harita denetimlerinin erişilebilirlik denetimi, gerçek yazı tipiyle ekran görüntüleri (`19_gorunum`, `20_harita_gece`); E2E'de gece renkleri piksel analiziyle. Renk denemesi için `tool/map_preview` (D93). |
| Kural kapsamı | ✅ D102 | §2.11: 2.109 kural ifadesinin hepsi iki yönde de denenmiş (D136); eksik kalırsa CI düşer. |
| CI dakika bütçesi | ✅ (D78) | Açık repoda standart Actions dakikaları ücretsiz. Özel repoda ayda 2.000 dakikaydı ve 10 Aralık'ta doldu (D55). Bir tam çalıştırma ~80 dakika; belge değişiklikleri CI'ı tetiklemiyor; iOS işi her push'ta (D83). |
| Sürüm notları | ✅ D99 | Demo sürümünün notlarında önceki yayından bu yana commit başlıkları (en çok 20). İngilizce not Play'e çıkınca mağaza alanı için yazılacak. |
| CI önbellek bütçesi | P2 · S | Depo başına 10 GB. Aşılınca GitHub eskileri siler; 10 Aralık'ta o zamanki önbellekteki imza anahtarı da gitti (D46). Artık önbellekte anahtar yok (D78): kalıcı anahtar gizli değişkenlerde. Gradle anahtarları sabitlendi (≈ 6,5 GB). Kalan risk yalnız derleme süresi: bağımlılık her değiştiğinde yeni 2 × 2,4 GB. İyileştirme: Gradle önbelleğinden `transforms`/`build-cache` klasörlerini çıkarmak. |
| Harita performansı | ✅ D145 (gerçek telefon 🧑) | E2E yeni buluşmada "duruma geldi" ve "haritada" sürelerini ayrı yazar (CI raporunda ⏱️). CI #63: veri 12–350 ms, iğne ilk yoklamada (≤ 2,6 sn) haritada; eski ~15 sn gecikme yok. Gerçek telefonda aynı satıra bakılır; yavaş cihazda 3B binaları kapatmak gerekirse saha testinden sonra. |

---

## 10. Yayın ve operasyon

### 10.1 Ortamlar: P1 · M · 🧑
Üç ayrı Firebase projesi:
- `arkada-dev`: emulator ve deneme.
- `arkada-staging`: kapalı test grubu.
- `arkada-prod`: mağaza.

Flutter "flavor" + her ortam için ayrı `.env` (`--dart-define-from-file=.env.prod`). Paket adı
sonekleri: `.dev`, `.staging`. Test verisi gerçek kullanıcılara karışmaz.

### 10.2 Google Play: P0 · 🧑
1. Play Console hesabı (tek sefer 25 $, kimlik doğrulama birkaç gün).
2. **Play App Signing:** Google asıl imza anahtarını tutar. Geliştirici yalnız "yükleme
   anahtarı" kullanır; o da GitHub Secrets'ta (base64 keystore + şifreler).
3. CI'da `flutter build appbundle` ve `fastlane supply` (ya da `r0adkll/upload-google-play`
   Action'ı) ile **iç test** kanalına otomatik yükleme.
4. Kapalı test: 12 kişi, 14 gün (yeni kişisel hesap şartı, §3.5).
5. Mağaza sayfası:
   - TR/EN açıklama, 4–8 ekran görüntüsü (CI'daki ekran görüntüleri temel alınabilir), tanıtım
     görseli.
   - Gizlilik politikası URL'si, hesap silme URL'si.

### 10.3 App Store: P2 · 🧑
- Apple Developer (yıllık 99 $), sertifika ve profil.
- CI'da macOS işi (açık repoda ücretsiz; özel repoda dakikalar 10 kat sayılır).
- TestFlight.
- İnceleme notunda demo hesabı ve arka plan konum gerekçesi.

### 10.4 Sürümleme: ✅ / P2
- Sürüm kodu CI çalıştırma numarasından (D27). Mağaza için anlamsal sürüm (`1.2.0`) ve değişiklik
  günlüğü (`CHANGELOG.md`).
- **Uzaktan yapılandırma** (Remote Config, ücretsiz): özellik bayrakları. Zorunlu güncelleme
  ekranı Remote Config olmadan, Firestore'daki `config/app.minBuild` ile yapıldı (✅ D69).

### 10.5 Analitik: P2 · S
Gizliliğe saygılı, **opt-in** Firebase Analytics. Konum ya da kişi verisi olmadan yalnız ürün
olayları: kayıt tamamlandı, ilk arkadaş eklendi, buluşma oluşturuldu.

### 10.6 Yedekleme: P2 · ☁️
Blaze'de Firestore zamanlanmış dışa aktarma (Cloud Storage'a, gecelik) ya da PITR (7 gün). Spark'ta
yönetilen yedekleme yok: el ile `gcloud firestore export` (Blaze ister). Kullanıcı sayısı artınca
Blaze'e geçişin sebeplerinden biri.

---

## 11. Arka uç ve ölçekleme (maliyet hesabıyla)

### 11.1 Spark sınırları ne kadar kullanıcı taşır?
Spark günlük sınırları: 50 bin okuma, 20 bin yazma, 20 bin silme, 1 GiB depolama.

**Yazma tahmini (kişi başı/gün):**
- Hareketli 1,5 saat × (3600 / 15 sn) = 360 yazım.
- Hareketsiz 22,5 saat × 12/saat = 270 yazım.
- Buluşma, istek vb. ~20 yazım.
- Toplam **≈ 650 yazım/kişi/gün**.

20 bin / 650 → **≈ 30 aktif kullanıcı**.

**Okuma tahmini:** her konum yazımı, o anda uygulaması **açık** olan her arkadaşa bir okuma
demektir.
- Varsayım: 8 arkadaş, günde toplam 1 saat açık.
- Açıkken arkadaş başına dakikada ~2 güncelleme → 8 × 120 ≈ 1.000 okuma/kişi/gün.
- 50 bin / 1.000 → **≈ 50 kullanıcı**.

**Sonuç:** Spark, **~20–30 kişilik** bir arkadaş grubu için yeterli. Daha fazlası Blaze ister.

### 11.2 Blaze maliyeti (yaklaşık; güncel fiyatlara bak)
Firestore (tek bölge, yaklaşık):
- 100 bin okuma ≈ 0,06 $.
- 100 bin yazma ≈ 0,18 $.
- 100 bin silme ≈ 0,02 $.
- Günlük ücretsiz kota Blaze'de de sürer.

**1.000 aktif kullanıcı:**
- Yazma: 650 bin/gün ≈ 1,1 $/gün.
- Okuma: 1 milyon/gün ≈ 0,6 $/gün.
- Toplam **≈ 50–60 $/ay**.

**10.000 kullanıcı:** ≈ 500 $/ay. Burada mimari değişmeli (§11.3).

### 11.3 Ölçekte mimari evrimi: P2/P3
1. **Konumu Realtime Database'e taşımak** (P2 · L):
   - Sık ve küçük konum güncellemelerinde RTDB işlem başına değil, **veri miktarı** (GB) üzerinden
     ücretlendirir. Konum gibi yüksek frekanslı küçük yazımlarda 10–50 kat ucuz.
   - Kurallar benzer şekilde yazılabilir.
   - Firestore profil, arkadaşlık ve buluşma için kalır.
   - Spark'ta RTDB eşzamanlı bağlantı sınırı 100: Blaze ile birlikte düşünülmeli.
2. **Cloud Functions** (☁️):
   - Bildirimler (§5.1).
   - Hesap silme temizliği (D38'deki tek yönlü arkadaşlık belgesi; şimdilik elle:
     `firebase/scripts/delete-user.mjs`, D76).
   - Davetlilerin arkadaş olması denetimi (D40'ta yapılamayan).
   - Rehber eşleştirme (§5.11), sayaçlar.
3. **Bölge:** kullanıcılar Türkiye'de → `europe-west1` (Belçika) ya da `europe-west3` (Frankfurt)
   gecikme ve GDPR için iyi. Firestore konumu proje oluşturulurken seçilir, **sonradan
   değişmez**.
4. Konum güncellemelerini kendi WebSocket sunucunla dağıtmak (büyük konum paylaşma uygulamalarının yaptığı gibi) ancak
   100 bin+ kullanıcıda anlamlı (XL).

---

## 12. Kod ve mimari bakımı

### 12.1 Bilinen küçük borçlar: P2 · S
- ~~`buildTheme()` sabit renkler kullanıyor → tema belirteçlerine (§4.2)~~ ✅: kalan yedi sabit
  (koyu şemanın ikincil/başarı/hata renkleri, pembe düğme yazısı, açık yüzey) `AppColors`'ta.
- ~~Profil kurulumunda isim sınırı (60) ve buluşma başlığı sınırı (80) arayüzde~~ ✅ D41.
- ~~Kayıtta şifre kuralı 6 → 8~~ ✅ D41.
- ~~`AppUser.initials` emoji/birleşik karakterlerde `characters` paketiyle daha doğru olur~~ ✅ D105
  (Türkçe büyütme de: "ilker" → "İ").

### 12.2 Demo kodunu üretimden ayırma: ✅ D61
- Bugün `DemoWorld`, seed JSON'u ve `fake_cloud_firestore` her derlemede var. Mock modu
  `BACKEND=mock` ile seçiliyor.
- Üretimde ayrı giriş noktası (`lib/main_prod.dart`) ve yalnız Firebase arka ucu kullanılır.
  `fake_cloud_firestore` yalnız demo giriş noktasından içe aktarılır; Dart'ın "tree shaking"i onu
  üretimden atar.
- Yararları: daha küçük APK, daha küçük saldırı yüzeyi, yanlışlıkla mock modda yayın riski yok.

### 12.3 Yapı: P3
- Riverpod düzeni iyi.
- Büyüyünce:
  - Özellik klasörlerinde `data/ domain/ ui/` ayrımı.
  - `freezed` ile değişmez modeller.
  - Daha sıkı lint seti (`very_good_analysis`).

---

## 13. Önerilen sıra (sprintler)

| Sprint | Süre | İçerik | Sonuç |
|---|---|---|---|
| **0** ✅ | 8 Aralık | Güvenlik denetimi, D37–D40 | Veri sızıntısı ve taklit kapandı, hesap silme var |
| **1: Mağaza temeli** | 1–2 hafta | ~~Gizlilik politikası + açık rıza (§3.1–3.2)~~ ✅ · ~~yaş onayı (§3.7)~~ ✅ · App Check (§2.1: kod ✅ D75, konsol 🧑) + API anahtarı kısıtlama (§2.2 🧑) · ~~şifre sıfırlama + politika (§2.3)~~ ✅ · ~~demo kodunu ayırma (§12.2)~~ ✅ · ~~simge + açılış ekranı (§4.8)~~ ✅ · ~~Crashlytics (§2.10)~~ ✅ · AAB + Play iç test (§10.2) | Play'e kapalı teste çıkılabilir |
| **2: Görünüm** | 1–2 hafta | Tema altyapısı (§4.2; uygulama ✅ D77, harita ✅ D87) · ~~koyu mod (§4.3)~~ ✅ · ~~harita temaları 1–3 + otomatik gece (§4.5)~~ ✅ D87 · ~~iğne çerçevesi (kontrast)~~ ✅ D91 · ~~karşılama ekranları (§4.9)~~ ✅ · ~~liste görünümü (§6)~~ ✅ D92 | Kişiselleştirilebilir, erişilebilir arayüz |
| **3: Sosyal** | 2 hafta | ~~Davet bağlantısı + QR (§5.2)~~ ✅ · ~~engelle/şikâyet~~ ✅ + hız sınırı (§2.4) · ORS vekil (§2.5) · ~~TTL (§3.3)~~ ✅ · pil seviyesi (§5.4) | Arkadaş eklemek kolay ve güvenli |
| **4: Canlılık** ☁️ | 2–3 hafta | Blaze + bütçe uyarısı · bildirimler (§5.1) · dürt (§5.6) · yerler (§5.5) · kapalıyken paylaşım (§5.12) | Canlılık: bildirimler ve durumlar |
| **5: Büyüme** | sürekli | Harita temaları 4–10 · vurgu rengi · sohbet · gruplar · çevrimdışı harita · sesli navigasyon · RTDB'ye taşıma (gerekirse) | |

### 13.1 CI arası planı (10–11 Aralık 2026)
Özel repoda aylık Actions dakikası bitti (D55). Bu arada yerelde eksiksiz doğrulanabilen işler
öne alındı: analiz, birim/widget testleri, kural testleri, yerel APK derlemesi. Repo herkese
açılınca (D78) Actions dakikaları ücretsiz; hepsi ilk CI çalıştırmasıyla emülatörde de
denenecek (BLOCKERS §9).

| Sıra | İş | Neden şimdi | Yerelde doğrulama |
|---|---|---|---|
| 0 | ✅ **Pil** (§7.3, D59): arka planda arkadaş dinleyicileri kapalı; bina içi GPS sapması; 10 dk kalp atışı | Konum uygulamalarında en sık şikâyet pil | Tam (uyarlamalı GPS hariç: telefonda) |
| 1 | ✅ **Demo kodunu üretimden ayırma** (§12.2, D61) | Yayın öncesi P1. Yanlışlıkla mock modda yayın riski kalkar, APK küçülür. | Tam |
| 2 | ✅ **Mağaza hazırlığı** (§3.5, §10.2, D62): üretim AAB derlemesi ve sürüm numarası; TR/EN mağaza metinleri; Data safety cevapları; arka planda konum beyanı ve video senaryosu | Play tarafı en uzun süren iş: kapalı test 12 kişi × 14 gün. Data safety artık Photon/ORS/Google Maps aktarımlarını da kapsamalı. | Tam (yükleme hariç) |
| 3 | ✅ **Davet bağlantısı ve QR** (§5.2, D63) | Arkadaş eklemenin en kolay ve en gizli yolu; kapalı testte 12 kişiyi eklemek için de gerekli. | Bağlantı, kurallar, QR gösterme tam; kamerayla tarama telefonda/CI'da. |
| 4 | ✅ **Boş durumlar** (§4.10, D64): "Henüz arkadaşın yok → Davet et", konum izni kapalı şeridi, çevrimdışı şeridi. Karşılama sayfaları (§4.9) E2E'yi değiştirdiği için CI sonrasına kaldı. | Test kullanıcılarının ilk dakikası | Tam |
| 5 | ✅ **"Geliyorum 👋" hızlı yanıtı** (§5.17, D65): 🙋 Müsaitim diyen arkadaşa tek dokunuşla | Durum özelliğinin asıl amacı: buluşmayı başlatmak. Bildirim olmadan da uygulamada görünür. | Tam (kural testleri dahil) |
| 6 | ✅ **Gerçek yazı tipiyle ekran görüntüsü testleri** (D66) | Emülatör yokken görsel kontrol; mağaza ekran görüntüleri için taslak | Tam |
| 7 | ✅ **Yarış modu** (D67), **kullanım koşulları** (D68), **zorunlu güncelleme** (D69), **yatay ekran** (D70), **izleyici uyarıları** (D71), **sunucu saati ve iOS gizlilik bildirimi** (D72) | §15 taraması | Tam (iOS derlemesi CI'da) |
| 8 | ✅ **Crashlytics** (D73), **simge ve açılış ekranı** (D74), **App Check kodu** (D75), **olay müdahale planı** (D76), **koyu tema** (D77) | Mağaza temeli (Sprint 1–2) | Tam (iOS derlemesi CI'da) |
| 9 | ✅ **Açık repo hazırlığı** (D78), **kimliklerden "takip"** (D79), **commit yazarı** (D80) | Ücretsiz CI; paket kimliği Play'den önce son kez değişebilir | Tam |
| 10 | ✅ **Araç ve bağımlılık güncellemesi** (D81): Flutter 3.50.3, Gradle 9.5 / AGP 9.3 / Kotlin 2.4, Firebase paketleri, JDK 25, Node 26, Actions | Açık repo öncesi; eski araçlarla ilk CI boşa gitmesin | Tam (iOS ve E2E CI'da) |
| 11 | ✅ **İlk tam CI çalıştırması, hata düzeltme, yeni APK** (D82): CI #38–#42; Android, Firebase emülatörü ve iOS yeşil; demo 0.1.41 | | |

**Sıradaki (ilk CI çalıştırmasından sonra):**
1. ✅ Uçtan uca testte konum şeridi (D64), "Geliyorum" akışı (D65), yarış modu (D67) ve koyu
   temanın haritayı etkilemediği (D77) (D86). Çevrimdışı ve "arkadaşın yok" şeritleri
   yalnız widget testinde.
2. ✅ Karşılama sayfaları (§4.9, D85); uçtan uca testler de karşılamadan geçiyor.
3. ✅ Harita temaları Pastel / Gece / Kâğıt ve otomatik gece (§4.5, D87); E2E çalışırken
   Gece'ye geçip dönüyor, gece renklerini piksel olarak arıyor.
4. ✅ maplibre_gl 0.28 geçişi (§7.2, D84), CI #43'te doğrulandı. `swangle` yine çöktü,
   kaldırıldı; API 36 deneme kolunda (D89).

**Sonraya kalanlar:**
- Sesli navigasyon (§5.13): telefonda denenmesi gerekiyor.
- App Check (§2.1): kod hazır (D75); Firebase konsolunda kayıt 🧑.

**Paralel yürüyebilecek elle işler (🧑):**
- Play Console hesabı: 25 $, kimlik doğrulaması birkaç gün sürüyor.
- Kapalı test için 12+ kişilik liste (Gmail adresleri); 14 gün kesintisiz kalmaları gerekiyor.
- ✅ Mağazadaki ad **Arkada** (D79), simge hazır (D74).

---

## 14. Elle yapılacaklar

Bunlar kodla yapılamaz; hesap, ödeme ya da yasal onay gerekiyor:

1. **Firebase projesi** (`europe-west` bölgesiyle):
   - README §5 adımları.
   - Kuralları ve indeksleri yüklemek (`npx firebase deploy --only firestore`).
   - TTL politikaları aynı komutla açılır (`npx firebase deploy --only firestore`, §3.3, D44).
   - Şifre politikası, SMS bölge politikası (§2.3).
   - App Check kaydı (kod hazır, D75; README §5 adım 11), API anahtarı kısıtlaması (§2.1–2.2).
2. **Gizlilik politikası metni** için son okuma ve bir avukata gösterme. Taslak hazır
   (`assets/legal/privacy_tr.md`, D42). `.env`'e `PRIVACY_CONTACT` yazılır ve
   `npx firebase deploy --only hosting` ile yayınlanır (README §5).
3. **Google Play Console** hesabı (25 $) ve **12 kişilik test grubu**. Grup şimdiden
   toplanmalı (kapalı test 14 gün sürüyor).
4. (İsteğe bağlı) **Alan adı** (ör. `arkada.app`): davet bağlantıları ve gizlilik sayfası için. Yoksa
   ücretsiz `<proje-id>.web.app` adresi yeter (Firebase Hosting, D42).
5. (İleride) Blaze planı + **bütçe uyarısı**: bildirimler ve büyüme için.
6. (İleride) Apple Developer hesabı (99 $/yıl): iPhone yayını.

## 15. Gözden kaçanlar (11 Aralık taraması)

Plan 11 Aralık'ta genel mobil uygulama riskleri açısından baştan tarandı. Planda olmayan ya da
önceliği düşük kalmış maddeler:

| # | Konu | Neden önemli | Öncelik · Boyut |
|---|---|---|---|
| 1 | ✅ **Kullanım koşulları** (D68; 🧑 avukat okuması kaldı) | Uygulamada kullanıcı içeriği var (durum metni, buluşma başlığı, fotoğraf). Play'in kullanıcı içeriği politikası, yasaklı içeriği tanımlayan koşullar ister. Şu an yalnız gizlilik politikası var. Taslak yazılır, rıza ekranına ve mağaza sayfasına bağlanır; 🧑 avukat okuması. | P0 · S |
| 2 | ✅ **En düşük sürüm / zorunlu güncelleme** (D69) | §10.4'te P2 duruyordu. İlk yayından **önce** gerekli: kurallar değişince eski sürümler sessizce bozulur. Spark'ta basit çözüm: herkesin okuyabildiği `config/app {minBuild}` belgesi, altındaki sürümde "Güncelle" ekranı. | P1 · S |
| 3 | ✅ **Yatay ekran** (D70) | Android ve iOS yatay dönmeye açık ama hiç denenmedi. Araç tutucusunda telefon çoğu zaman yatay. Ekran görüntüsü testine yatay boyut eklenir, taşmalar düzeltilir. | P1 · S |
| 4 | ✅ **Israrlı takip (stalking) güvenliği** (D71) | Konum paylaşan uygulamaların en büyük riski: biri baskıyla ya da gizlice telefona paylaşım açtırır. Öneriler: yeni biri konumunu görmeye başlayınca bildirim, ayda bir "Konumunu şu N kişi görüyor" hatırlatması, hayalet moda tek dokunuş (var). | P1 · S–M |
| 5 | ✅ **iOS gizlilik bildirimi** (`PrivacyInfo.xcprivacy`, D72; derleme CI'da) | App Store 2024'ten beri istiyor (UserDefaults gibi "gerekçe isteyen" API'ler). Eklentilerin kendi dosyası var; uygulamanınki yok. | P1 (iOS yayınından önce) · S |
| 6 | ✅ **Telefon saati** (D72) | Mesafe/ETA'nın `updatedAt`'i telefon saatinden. Saati yanlış telefonun bilgisi "eski" görünebilir ya da 10 dk eşiğini şaşırtır (D67). Varış zamanı zaten sunucu saati; bu da sunucu saatine çevrilir. | P2 · S |
| 7 | **Gerçek telefonda saha testi** 🧑 | Uygulama hiç gerçek bir telefonda arabayla denenmedi. Samsung ve Xiaomi (pil tasarrufu arka planı öldürür), mümkünse iPhone. 30+ dk arka plan, pil ölçümü, 2–3 arkadaşla yarış modu. | P0 · M |
| 8 | **VERBİS** 🧑 | Bireysel geliştirici büyük olasılıkla muaf, ama avukata sorulacaklar listesine eklenmeli. | P2 · S |


### 15.1 Genel mobil kontrol listesiyle karşılaştırma (11 Aralık)

Genel bir "sunucu, arka plan, izleme" kontrol listesi Arkada'nın yapısına göre tarandı. Kendi
sunucumuz yok: "API" Firestore, kimlik Firebase Auth. Yeni madde çıkmadı; açık kalanların hepsi
planda zaten vardı.

| Madde | Arkada'da durum | Yapılacak |
|---|---|---|
| JWT / OAuth | Firebase Auth: 1 saatlik kimlik jetonu (JWT) ve yenileme jetonu; kurallar `request.auth` denetler | — |
| Keychain / Keystore | Şifre yok (D47). Jetonu Firebase SDK'sı tutuyor: iOS'ta Keychain, Android'de uygulamaya özel alan; Android yedekleme kapalı. Cihazdaki tek gerçek sır ORS anahtarı | ORS vekili (§2.5) |
| HTTPS, SSL pinning | Android'de HTTP kapalı, iOS'ta ATS varsayılan. Pinning bilinçli olarak yok: Google sertifikaları sık döner (§2.8) | — |
| Uygulama kimliği | Sahte istemci kuralları geçemez ama kotayı tüketebilir | 🧑 App Check ve API anahtarı kısıtlaması (§2.1–2.2), yayından önce |
| Sayfalama, sıkıştırma, az veri | Firestore gRPC/HTTP2. Veri küçük belgelere bölünmüş (profil, konum, durum). Fotoğraf 128 px (~8 KB). Arka planda dinleyiciler kapalı (D59) | — |
| API sürümleme | Kendi uç noktamız yok. Eski sürümleri durdurma: `config/app.minBuild` (D69). Okuma eksik alana dayanıklı | Uyumsuz kural değişikliğinden önce `minBuild` (README §5 adım 9) |
| Hız sınırı | Asıl sınır Spark kotası: ≈30 aktif kullanıcı (§11.1). Kota dolunca uygulama herkes için durur. İstemcide yükleme en sık 5 sn'de bir (D60, testli) | Açık teste çıkmadan Blaze + bütçe uyarısı; kurallarla hız sınırı App Check'ten sonra (§2.4) |
| Önbellek (Redis) | Sunucu yok. Firestore çevrimdışı önbelleği varsayılan açık; harita karoları MapLibre önbelleğinde | — |
| WorkManager / BGTaskScheduler | Canlı konum için uygun değil (en sık 15 dk'da bir çalışır). Doğru yol ön plan servisi (Android) ve arka plan konum modu (iOS); kullanılan bu (D35) | — |
| Yaşam döngüsü | Arka planda arkadaş dinleyicileri ve harita yazımı durur (D59, D60) | — |
| Uygulama tamamen kapatılınca | Paylaşım duruyor (BLOCKERS §4) | iOS'ta "önemli konum değişikliği" ile yeniden uyanma: P2, saha testinden sonra |
| Çevrimdışı çalışma | Firestore yazım kuyruğu ve çevrimdışı şeridi (D64) | — |
| Anlık bildirim | Yok: göndermek için sunucu gerekiyor | §5.1 (Blaze ya da Cloudflare Worker) |
| Crashlytics | ✅ D73: rızaya bağlı, Ayarlar'dan kapatılır; gizlilik metni, Play notları, iOS bildirimi güncel | 🧑 Konsolda açmak; ilk iç test derlemesinde raporun düştüğünü görmek |
| İzinler, KVKK | İzin, ihtiyaç anında ve açıklamayla isteniyor. Açık rıza (D42), politika, Play beyanları, iOS bildirimi (D72) | 🧑 Avukat okuması (BLOCKERS §7) |
