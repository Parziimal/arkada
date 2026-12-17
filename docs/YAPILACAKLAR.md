# Yayına çıkış için yapılacaklar (adım adım)

Kodun yapabileceği her şey hazır. Bu liste yalnız **hesap sahibinin elle yapacağı** adımları
sırayla toplar: konsollar, mağaza hesapları, gerçek telefon ve hukuk. Her adımın ayrıntısı
bağlantıdaki bölümde.

> **Gizli bilgiler** (API anahtarları, `.p8`, `.jks`, şifreler) yalnız `.env` dosyasında ya da
> GitHub Secrets'ta durur. `.env` repoya girmez (`.gitignore`); sohbete, issue'ya, commit'e
> yazılmaz.

## Zaten tamam ✅

- [x] Repo herkese açık; Actions izinleri, Dependabot, gizli bilgi taraması, dal koruması
  ([BLOCKERS §7](../BLOCKERS.md)).
- [x] Demo APK'nın kalıcı imza anahtarı GitHub Secrets'ta (`ARKADA_KEYSTORE_*`).
- [x] Demo için yol tarifi anahtarı (`ORS_API_KEY`) GitHub Secrets'ta; demo APK gerçek
  yollarla tarif veriyor.

## 0. GitHub sayfası (2 dakika)

0. [ ] Repo ana sayfasında sağdaki **About** yanındaki ⚙️ simgesi:
   - **Description:** `Arkadaşlarını sevimli bir haritada gör: canlı konum, buluşmalar, sohbet, yol tarifi ve hayalet mod. Flutter + MapLibre + Firebase.`
   - **Website:** `https://github.com/Parziimal/arkada/releases/tag/demo`
   - **Topics:** `flutter` `dart` `maplibre` `openstreetmap` `firebase` `location-sharing`
     `social-map` `android` `ios` `privacy` `turkish`
   - **Save changes.**

## A. Gerçek Firebase projesi (yaklaşık 1 saat)

1. [ ] **Projeyi oluştur.** <https://console.firebase.google.com> → proje oluştur, plan
   **Spark (ücretsiz)**, Analytics gerekmez. ([README §5](../README.md#5-gerçek-firebasee-geçiş) adım 1)
2. [ ] **Firestore'u aç:** Create database → production mode → bölge `europe-west` (adım 3).
3. [ ] **Android ve iOS uygulamasını ekle:** paket / bundle id `app.arkada` (adım 5–6).
4. [ ] **`.env` dosyasını doldur:** `cp .env.example .env`, sonra konsoldaki SDK
   değerlerini yaz (adım 7). `BACKEND=firebase`.
5. [ ] **Kuralları, indeksleri ve otomatik silmeyi (TTL) yükle** (adım 4):
   ```bash
   cd firebase && npx firebase login
   npx firebase use --add
   npx firebase deploy --only firestore --config ../firebase.json
   ```
6. [ ] **Giriş yöntemleri** (adım 2, [BLOCKERS §7](../BLOCKERS.md)):
   - Authentication → Sign-in method → **Email/Password** ve içindeki **Email link** açık.
   - Settings → **Password policy:** en az 8 karakter, harf + rakam.
   - Templates → e-posta dili **Türkçe**.
   - Telefonla giriş istersen: **Blaze** plan + **bütçe uyarısı** + **SMS region policy**
     yalnız +90. İstemezsen Spark'ta kal; uygulama e-postaya yönlendirir.
7. [ ] **Gizlilik ve hesap silme sayfaları:** `.env`'e `PRIVACY_CONTACT=senin@adresin` yaz,
   sonra `npx firebase deploy --only hosting --config ../firebase.json`. Adresler
   `https://<proje-id>.web.app/gizlilik` ve `/hesap-silme` (Play bu ikisini ister).
8. [ ] **Firebase API anahtarını kısıtla** ([GELISTIRME_PLANI §2.2](../GELISTIRME_PLANI.md)):
   Google Cloud Console → APIs & Services → Credentials → anahtar →
   Android uygulaması `app.arkada` + SHA-1, iOS bundle id; yalnız Identity Toolkit, Token
   Service, Cloud Firestore, Firebase Installations, App Check.
9. [ ] **Crashlytics:** konsolda Crashlytics → Get started (adım 10).
10. [ ] **App Check'e kaydet ama henüz zorunlu yapma** (adım 11): Android → Play Integrity,
    iOS → DeviceCheck (`.p8`). Zorunlu yapmak (Enforce) adım 21'de.

## B. Google Play (hesap onayı birkaç gün, kapalı test 14 gün)

Ayrıntılar ve form cevapları: [docs/play/README.md](play/README.md).

11. [ ] **Play Console hesabı aç:** 25 $, kimlik doğrulaması.
12. [ ] **Uygulamayı oluştur:** ad **Arkada**, paket `app.arkada`, varsayılan dil Türkçe, ücretsiz.
13. [ ] **Yükleme anahtarı oluştur** (demo anahtarından farklı) ve güvenli yerde sakla
    ([README → Kalıcı imza anahtarı](../README.md#kalıcı-imza-anahtarı) ile aynı adımlar).
14. [ ] **App Links için imza parmak izi:** Play Console → Uygulama bütünlüğü → uygulama
    imzalama anahtarının SHA-256'sı → `.env`'e `ANDROID_CERT_SHA256=...` → hosting'i
    yeniden yükle (README §5 adım 4). E-postadaki giriş bağlantısı ve davetler uygulamayı
    doğrudan açar.
15. [ ] **Mağaza derlemesi:** `scripts/release/build_store.sh` → AAB.
16. [ ] **Formlar:** mağaza metinleri (`fastlane/metadata/android/`), Uygulama erişimi,
    **Veri güvenliği**, **arka planda konum beyanı + kısa video**, içerik derecelendirmesi
    (13+), hedef kitle ([play/README §2–§6](play/README.md)).
17. [ ] **Ekran görüntüleri:** gerçek telefondan 4–8 tane (harita, buluşma, sohbet, gizlilik).
    Aynılarını README'nin başına da ekleyebilirsin.
18. [ ] **Kapalı test:** AAB'yi yükle, en az **12 test kullanıcısı 14 gün** kesintisiz
    kalsın. Sonra üretime başvur.

## C. Gerçek telefonda kontrol (kapalı test sırasında)

19. [ ] **Saha testi:** Samsung ve Xiaomi gibi pil tasarrufu sert telefonlarda arka plan
    paylaşımı, arabada yol tarifi, çevrimdışı mesaj ([BLOCKERS §1](../BLOCKERS.md)).
20. [ ] **Bir kerelik kontroller** ([BLOCKERS §3, §7](../BLOCKERS.md)):
    - Giriş yaptıktan 5 dk sonra Ayarlar → Hesabımı sil → Doğrula → e-posta bağlantısı →
      silme onayı geliyor mu?
    - Crashlytics'e bir test çökmesi düşüyor mu?
    - App Check → APIs'te "doğrulanmış istek" sayısı artıyor mu?
    - Simge, bildirim simgesi ve koyu tema gerçek telefonda nasıl görünüyor?
    - **Bildirimler** (D149): Ayşe'ye mesaj yaz, hemen uygulamadan çık; ~12 sn sonra
      bildirim geliyor mu, dokununca sohbet açılıyor mu? (Demoda arkadaşlar yanıt verir.)
    - **Çevrimdışı harita** (D151): Ayarlar → Çevrimdışı harita → bölgeyi indir, sonra uçak
      modunu aç: harita hâlâ görünüyor mu?
    - **Simge kısayolları** (D152): uygulama simgesine uzun bas → "Hayalet mod": süre
      seçimi açılıyor mu? iPhone'da uygulama tamamen kapalıyken de dene.
    - **İleri saatli buluşma** (D153): 20 dk sonrası için buluşma kur, arkadaşın kabul etsin,
      uygulamadan çık; 15 dk kala hatırlatma geliyor mu?
    - **Canlı yol tarifi** (D147): bir yer seç → Başlat → yürü; kamera yönünü döndürüyor mu,
      bant ve adım sayısı doğru mu?
21. [ ] **1–2 hafta sonra App Check'i zorunlu yap:** doğrulanmış istek oranı yüksekse
    Firestore ve Authentication için **Enforce**.

## D. Hukuk ve hazırlık

22. [ ] **Avukata göster:** gizlilik politikası, açık rıza metni, kullanım koşulları
    (`assets/legal/`), olay müdahalesi belgesinin KVKK bölümü. VERBİS kaydı gerekip
    gerekmediğini sor. İletişim adı ve adresi eklensin.
23. [ ] **Olay müdahalesi hazırlığı** ([docs/OLAY_MUDAHALE.md §7](OLAY_MUDAHALE.md)):
    `gcloud auth application-default login`, `delete-user.mjs` kuru çalıştırması,
    Crashlytics hız uyarıları, belgenin repodan bağımsız bir kopyası.

## E. iPhone (Mac ve Apple hesabı gerekince)

24. [ ] **Apple Developer hesabı** (yıllık 99 $) → Xcode'da kendi Team'in
    ([README §10](../README.md#10-ios)).
25. [ ] **TestFlight** ile iç test; **Associated Domains** ile Universal Links (giriş
    bağlantısı ve davetler uygulamayı doğrudan açsın).
26. [ ] App Store yayınından sonra Firestore `config/app` belgesine `storeUrl` yaz
    (README §5 adım 9).

## F. İleride, isteğe bağlı (Blaze plan)

- [ ] Telefonla SMS girişi (yukarıdaki adım 6).
- [ ] Anlık bildirimler (FCM), yol tarifi için ara sunucu (ORS anahtarı APK'da görünmesin),
  oturum iptali, hız sınırı, kendiliğinden veri temizliği (Cloud Functions).
  Ayrıntılar: [GELISTIRME_PLANI.md](../GELISTIRME_PLANI.md), [BLOCKERS.md](../BLOCKERS.md).
