# Olay müdahale planı

Bir şey ters gittiğinde ne yapılacağını adım adım yazar: gizli bilgi sızması, kötüye kullanım,
hatalı kural, kota saldırısı, bozuk sürüm, kişisel veri ihlali. GELISTIRME_PLANI §2.12,
DECISIONS D76.

> **Hukuki not:** KVKK bölümleri yasa metnine ve Kurul'un yayımlanmış kararına dayanan bir
> **taslaktır**. Gerçek bir ihlalde ve yayından önce bir avukata gösterilmeli
> (BLOCKERS §7).

## 0. Roller

- **Sorumlu:** uygulamanın sahibi (sen). Firebase, Google Cloud, Play Console, App Store
  Connect, GitHub ve OpenRouteService hesaplarına erişen tek kişi.
- **Yedek kişi:** yok. Uzun süre ulaşılamayacaksan güvendiğin birine bu belgeyi ve
  Firebase projesinde "Viewer" rolünü ver. Kapatma ve silme için "Editor" gerekir.
- **İletişim adresi:** gizlilik politikasındaki `PRIVACY_CONTACT`. Şikâyet, KVKK başvurusu
  ve resmî talepler buraya gelir.

## 1. İlk 15 dakika (her olayda)

1. **Olay kaydını aç** (şablon §8): saat, nasıl fark edildi, ilk gözlem. Sonraki her adımı
   saatiyle buraya yaz. KVKK bildirimi ve olay sonrası değerlendirme bu kayda dayanır.
2. **Kişisel veri etkileniyor mu?** Konum, ad, e-posta, telefon, arkadaş listesi başkasının
   eline geçtiyse ya da geçmiş olabilirse **KVKK saati başlar**: öğrendiğin andan itibaren
   72 saat (§6).
3. **Kanıtı koru, sonra müdahale et:**
   - ekran görüntüsü;
   - ilgili belgelerin içeriği;
   - `delete-user.mjs` plan çıktısı (§3.2; `--yes` olmadan hiçbir şeyi değiştirmez).
4. **Hızlı frenlerden** (§2) uygun olanı uygula.
5. Sonra senaryonun adımlarına geç (§3).

**Nereden fark edilir:**
- Crashlytics: hız uyarısı, yeni çökme türü.
- Firebase → Usage: okuma ve yazma sıçraması.
- App Check → APIs: doğrulanmamış istek artışı.
- Uygulamadaki şikâyetler (`reports` koleksiyonu).
- `PRIVACY_CONTACT` e-postası.
- GitHub gizli bilgi taraması (CI, D45).

## 2. Hızlı frenler

| Fren | Nasıl | Etkisi | Geri alma |
|---|---|---|---|
| Bir hesabı kapat | `cd firebase && node scripts/delete-user.mjs --project <id> --email <e-posta> --disable-only --yes` | Yeniden giriş yapamaz, oturumları iptal. Açık oturumun jetonu **en çok 1 saat** daha geçer. | Konsol → Authentication → kullanıcı → Enable |
| Eski ya da bozuk sürümü durdur | Firestore → `config/app` → `minBuild` = düzgün ilk sürüm kodu (D69) | Altındaki sürümler "Güncelleme gerekiyor" der, **konum gönderimi durur**; açık uygulamalara anında ulaşır | `minBuild`'i düşür |
| Play'de yayını durdur | Play Console → Test ve yayınla → Üretim → **Aşamalı yayını durdur** | Yeni indirmeler eski sürüme döner. Kurulu sürüm değişmez. | Yayını sürdür |
| Sahte istemcileri kes | Konsol → App Check → Firestore / Authentication → **Enforce** (D75) | Doğrulanmamış istek reddedilir. Play dışı (sideload) derlemeler de durur. | Unenforce |
| Yol tarifi anahtarını kes | account.heigit.org → anahtarı yenile | Eski anahtar ölür. Uygulama düz çizgi rotaya düşer (çalışmaya devam eder). | Yeni anahtarla derle |
| Herkesi kilitle (son çare) | `firestore.rules`'da en üste `match /{document=**} { allow read, write: if false; }` + deploy | Uygulama kimse için çalışmaz; veri yerinde kalır | Önceki kuralları geri yükle (§3.3) |

## 3. Senaryolar

### 3.1 Gizli bilgi sızdı

Repoya commit edildi, ekran görüntüsünde göründü, sohbete yapıştırıldı, bir bilgisayar
çalındı… **Önce döndür (yenisini üret, eskisini iptal et), sonra temizle.** Git geçmişinden
silmek tek başına yetmez: kopyası başka yerde olabilir.

| Gizli bilgi | Nerede | Döndürme |
|---|---|---|
| ORS anahtarı | `.env`, GitHub Secrets `ORS_API_KEY` | account.heigit.org → API Key → yenile. `.env` ve GitHub gizli değişkenini güncelle. Eski sürümler düz çizgi rotaya düşer. |
| Firebase API anahtarı | `.env` (`FIREBASE_API_KEY`), APK'nın içinde | Tam gizli değildir, APK'dan zaten okunur; asıl koruma kurallar, App Check ve anahtar kısıtlamasıdır (GELISTIRME_PLANI §2.2). Kısıtlanmamışsa hemen kısıtla. Döndürmek için: Google Cloud → APIs & Services → Credentials → aynı kısıtlarla yeni anahtar → `.env` → yeni sürüm → herkes geçince `minBuild` → eski anahtarı sil. |
| Play yükleme anahtarı (`.jks`) | Geliştiricinin bilgisayarı | Play Console → Test ve yayınla → Uygulama bütünlüğü → **Yükleme anahtarını sıfırlama isteği**. Uygulama imzalama anahtarı Google'da durur, etkilenmez. |
| Demo APK imza anahtarı | GitHub Secrets `ARKADA_KEYSTORE_*` (D48) | Yerelde `keytool` ile yeni anahtar üret (README → Kalıcı imza anahtarı), gizli değişkenleri güncelle. Demo kullanıcıları bir kez silip yeniden kurar. |
| Firebase yönetici hesabı JSON'u | Yalnız geliştiricinin bilgisayarı (repoda olamaz: `.gitignore` + tarama) | Google Cloud → IAM → Service accounts → Keys → **anahtarı sil**. Mümkünse JSON yerine `gcloud auth application-default login` kullan. |
| Apple DeviceCheck / APNs `.p8` | Apple Developer, Firebase konsolu | Apple Developer → Keys → **Revoke**. Yenisini üret, App Check'e yükle. |
| App Check debug jetonu | Firebase konsolu | App Check → Apps → ⋮ → Manage debug tokens → sil |
| GitHub erişim jetonu | GitHub | Settings → Developer settings → jetonu iptal et; Security log'a bak |

Sonra:
- `bash scripts/ci/secret_scan.sh --history` ile geçmişte başka bir sızıntı var mı bak.
- Geçmişi yeniden yazmak (`git filter-repo`) ancak döndürmeden sonra anlamlıdır. Özel repoda
  çoğu zaman gerekmez.
- Sızan bilgiyle kişisel veriye erişilmiş olabilir mi? Yönetici hesabı JSON'u sızdıysa
  **evet**: §6'ya geç.

### 3.2 Kötüye kullanım, ısrarlı takip, taciz

Uygulamadaki şikâyetler `reports` koleksiyonunda: `from` (şikâyet eden), `target` (şikâyet
edilen), `reason` (`spam` / `inappropriate` / `harassment` / `other`), `note`, `createdAt`.

1. **Değerlendir:**
   - Konsol → Firestore → `reports` → `target == <uid>`. Aynı kişi hakkında birden çok
     şikâyet var mı?
   - Kişinin profili, durum metni, buluşma başlıkları: kullanım koşullarına aykırı mı (D68)?
2. **Acil risk varsa** (tehdit, şiddet): önce hesabı kapat (`--disable-only`, §2).
   - Şikâyet edene 112'yi aramasını ya da şiddet durumunda KADES uygulamasını kullanmasını
     söyle.
   - Uygulamada şunları hatırlat: hayalet mod, kişiyi arkadaşlıktan çıkarma, engelleme.
3. **Doğrulanırsa** kalıcı kapat ve verisini sil:
   ```bash
   cd firebase
   node scripts/delete-user.mjs --project <id> --uid <uid>                   # önce plan
   node scripts/delete-user.mjs --project <id> --uid <uid> --keep-auth --yes # sonra uygula
   ```
   - **`--keep-auth`:** Auth hesabı kapalı kalır. Firebase'de yasak listesi yok, bu yüzden
     aynı e-posta ya da telefonla yeniden kayıt açılamaz.
   - Başkalarının bu kişi hakkındaki şikâyetleri ve engel kayıtları **saklanır** (kayıt ve
     olası hukuki talepler için).
4. **Şikâyet edene** kısa bir yanıt ver: "İnceledik, gerekeni yaptık." Karşı tarafın
   kişisel bilgisini paylaşma.
5. **Resmî bilgi talebi** (savcılık, mahkeme, kolluk):
   - Yalnız yazılı ve resmî talebe, avukata danışarak yanıt ver.
   - En az veriyi ver; talebi ve verileni kaydet.
   - Elimizdeki veri sınırlı: konum geçmişi tutulmuyor. `locations/{uid}` tek bir belge, her
     güncellemede üzerine yazılır, 7 gün sonra kendiliğinden silinir (D44). Bunlara ek
     olarak profil, arkadaş listesi, durum, buluşmalar ve şikâyetler var.

### 3.3 Hatalı güvenlik kuralı canlıya çıktı

İki durum: veri olması gerekenden **fazla açık** ya da herkes **kilitli**.

1. **Hemen geri al:**
   - **En hızlı yol:** Konsol → Firestore → Rules → sağdaki sürüm geçmişi → son düzgün
     sürüm → yayınla.
   - **Repodan:**
     ```bash
     git log --oneline -- firebase/firestore.rules            # son düzgün commit'i bul
     git checkout <commit> -- firebase/firestore.rules
     cd firebase && npx firebase deploy --only firestore:rules --project <id>
     ```
2. **Düzelt:** hatayı yakalayan bir kural testi ekle (`firebase/test`), `npm run test:rules`
   geçsin, sonra yükle.
3. **Fazla açıksa:** hangi veri, kimlere, ne kadar süre açıktı? Firestore'da veri okuma
   günlüğü yok (Spark'ta denetim günlüğü kapalı). Gerçekten okundu mu bilinemiyorsa
   **okunmuş say** ve §6'yı değerlendir.
4. Kuralları uyumsuz değiştirmeden **önce** `minBuild`'i yükselt (README §5 adım 9).

### 3.4 Kota ya da maliyet saldırısı

Belirti: Spark sınırı doldu (günde 50.000 okuma / 20.000 yazma), uygulama herkes için durdu
ya da Blaze'de fatura uyarısı geldi.

1. Firebase → Usage: hangi işlem, ne zaman başladı?
2. App Check → APIs: istekler doğrulanmamışsa Firestore ve Authentication için **Enforce**.
3. Authentication → Users: kısa sürede açılmış çok sayıda hesap var mı? Varsa toplu
   kapat: `delete-user.mjs --disable-only`, ya da sil.
4. API anahtarı kısıtlı değilse kısıtla (GELISTIRME_PLANI §2.2).
5. Spark kotası Pasifik gece yarısında sıfırlanır: Türkiye saatiyle 11:00 (ABD yaz saatinde
   10:00).
6. Blaze'de bütçe uyarısı harcamayı **durdurmaz**, yalnız haber verir. Gerekirse faturalamayı
   projeden ayır.

### 3.5 Çökme dalgası ya da bozuk sürüm

1. Crashlytics: hangi sürüm, hangi cihaz, ne zamandan beri?
2. Play Console'da aşamalı yayını durdur (§2).
3. Düzeltip yeni sürüm kodu ile yayınla. Play'de geri sürüme dönülemez, ancak ileriye
   gidilir.
4. Bozuk sürüm veri bozuyor ya da konum sızdırıyorsa düzeltilmiş sürüm yayındayken
   `minBuild`'i yükselt (§2).

### 3.6 Dış hizmet kesintisi

| Hizmet | Belirti | Uygulamanın tepkisi | Yapılacak |
|---|---|---|---|
| Firebase | Giriş ya da veri yok | Önbellekteki veri görünür; yazımlar bağlantı gelince gider | Firebase durum sayfasını izle, bekle |
| OpenFreeMap | Harita boş | Arkadaş işaretleri yine görünür | Bekle; uzun sürerse `TILE_SOURCE` ile başka kaynak (README) |
| OpenRouteService | Rota düz çizgi | Düz çizgi rotaya düşer (tasarım gereği) | Bekle |
| Photon | Yer arama boş | ORS anahtarı varsa ORS'ye düşer | Bekle |

### 3.7 Kullanıcı hesabının ele geçirildiğini bildiriyor

1. Hesabı kapat, oturumları iptal et (`--disable-only`).
2. Kişinin e-postası ya da telefonu hâlâ kendisinde mi? Giriş şifresiz (D47): e-posta ya da
   SMS'e erişen hesaba girer. E-postası ele geçirildiyse önce onu kurtarmasını söyle.
3. Kişiyle e-posta ya da telefonu üzerinden doğrulama yaptıktan sonra hesabı aç (konsol →
   Enable). Giriş yapınca arkadaş listesini ve paylaşım ayarlarını gözden geçirsin.
4. Bu sürede kişinin konumu kimlere görünmüş olabilir? Gerekirse §6.

### 3.8 KVKK başvurusu (erişim, düzeltme, silme)

Bu bir olay değil, süreli bir yükümlülük: başvuruya **en geç 30 gün** içinde ücretsiz yanıt
verilir (KVKK md. 13).

1. **Kimliği doğrula:** başvuru, hesabın e-postasından gelmeli ya da telefonuna gönderilen
   bir kodla doğrulanmalı.
2. **Erişim:** `delete-user.mjs --uid <uid>` (plan) hangi verinin olduğunu sayar. İçerik
   konsoldan ya da yönetici SDK'sıyla okunup kişiye verilir.
3. **Silme:** önce uygulamadaki "Hesabımı sil"i öner. Erişemiyorsa:
   `delete-user.mjs --project <id> --email <e-posta> --yes`. Bu, Auth hesabını da siler.
4. Yanıtı ve tarihini olay kaydı gibi sakla.

## 4. Kullanıcılara ulaşmak

- Uygulamada genel bir duyuru kanalı yok. Kullanıcıya şu yollarla ulaşılır:
  - giriş e-postası ya da SMS ile (Auth listesinden);
  - mağaza sayfası "Yenilikler" ile;
  - web sitesi ile.
- **Auth listesini dışa aktarmak:** `cd firebase && npx firebase auth:export kullanicilar.json
  --project <id>`.
  - Bu dosya **kişisel veridir**. Repoya koyma; iş bitince sil.
  - `firebase/kullanicilar*.json` `.gitignore`'da. Başka bir adla kaydedersen tarama onu
    yakalamayabilir, dikkat.
- Zorunlu güncelleme ekranı (`minBuild`) en hızlı "herkese ulaşma" yoludur, ama yalnız eski
  sürümler içindir.

## 5. Olay sonrası (bir hafta içinde)

- **Zaman çizelgesi:** fark edildi → frenlendi → çözüldü → bildirildi.
- **Kök neden:** neden oldu, neden daha önce yakalanmadı?
- **Önlem:** bir test, bir kural, bir CI denetimi ya da bir belge düzeltmesi.
- DECISIONS.md'ye yeni karar; BLOCKERS.md'ye kalan risk.
- Olay kaydını sakla. KVKK ihlal kayıtları Kurul denetiminde istenebilir.

## 6. Kişisel veri ihlali: KVKK bildirimi

**Dayanak:**
- KVKK md. 12/5: veriler kanuna aykırı olarak başkalarınca elde edilirse, veri sorumlusu
  bunu en kısa sürede ilgilisine ve Kurul'a bildirir.
- Kurul'un 24.01.2019 tarihli ve 2019/10 sayılı kararı, "en kısa süre"yi Kurul için
  **ihlalin öğrenilmesinden itibaren en geç 72 saat** olarak yorumlar.
- AB'de kullanıcı varsa GDPR md. 33 de 72 saat der. Yüksek risk varsa md. 34'e göre kişilere
  de gecikmeksizin bildirilir.

**Akış:**

1. **0–24 saat:** ihlali durdur (§2–3), kapsamı çıkar. Etkilenenler kim, hangi veri, ne
   zamandan beri, kime açıldı?
2. **72 saat dolmadan Kurul'a bildir:** KVKK Kurumu'nun sitesindeki **Kişisel Veri İhlal
   Bildirim Formu** ile.
   - Bilgiler eksikse olanla bildir, sonra tamamla.
   - 72 saat aşıldıysa gecikmenin nedenini de yaz.
3. **İlgili kişilere en kısa sürede bildir.** Kişi belliyse doğrudan (e-posta / SMS, §4),
   değilse web sitesinden.
4. **Kaydet:** bildirim yapılmasa bile her ihlal; olgular, etkileri ve alınan önlemlerle
   kayda geçer.

**Formda ve kayıtta istenenler** (önceden topla):
- ihlalin başlangıç ve bitiş zamanı, öğrenilme zamanı;
- nasıl olduğu (siber saldırı, hatalı kural, cihaz kaybı…);
- etkilenen veri kategorileri (konum, kimlik, iletişim…) ve kişi sayısı (yaklaşık);
- olası sonuçlar (ör. ev adresinin ortaya çıkması, ısrarlı takip riski);
- alınan ve alınacak önlemler;
- kişilere bildirim yapıldı mı, nasıl;
- veri sorumlusu ve irtibat kişisi bilgileri (VERBİS kaydı varsa oradaki bilgiler).

**Ne zaman ihlal sayılır? Örnekler:**
- **Evet:**
  - kural hatasıyla konumların arkadaş olmayanlara açılması;
  - yönetici hesabı JSON'unun sızması;
  - Firebase hesabının ele geçirilmesi.
- **Hayır, ama kaydet:**
  - API anahtarının APK'dan okunması (tasarım gereği açık; kurallar veriyi koruyor);
  - kişisel veriye dokunmayan ORS anahtarı sızıntısı.

### Kullanıcı bildirimi şablonu (TR)

> **Konu: Arkada hesabınla ilgili güvenlik bildirimi**
>
> Merhaba,
>
> [TARİH] tarihinde Arkada'da bir güvenlik sorunu yaşandı: [NE OLDU, bir cümle]. Bu sorundan
> hesabının şu bilgileri etkilenmiş olabilir: [VERİ TÜRLERİ, ör. "son paylaşılan konumun ve
> adın"]. Şifre ya da ödeme bilgisi tutmuyoruz.
>
> Sorunu [TARİH SAAT]'te durdurduk ve [ALINAN ÖNLEM] yaptık.
>
> Önerimiz: [ör. "Ayarlar → Konumumu kimler görüyor ekranından konum paylaştığın kişileri gözden
> geçir; gerekirse hayalet modu aç."]
>
> Sorun hakkında Kişisel Verileri Koruma Kurumu'na bildirimde bulunduk. Soruların ve KVKK
> kapsamındaki başvuruların için: [PRIVACY_CONTACT].
>
> Arkada

### User notification template (EN)

> **Subject: Security notice about your Arkada account**
>
> Hi,
>
> On [DATE], Arkada had a security issue: [WHAT HAPPENED, one sentence]. The following
> information in your account may have been affected: [DATA TYPES, e.g. "your last shared
> location and name"]. We don't store passwords or payment details.
>
> We stopped the issue at [DATE TIME] and [ACTION TAKEN].
>
> We suggest: [e.g. "review who can see your location in Settings → Who sees my location, and turn on
> ghost mode if needed."]
>
> We have reported the issue to the Turkish Personal Data Protection Authority. For questions
> or data protection requests: [PRIVACY_CONTACT].
>
> Arkada

## 7. Şimdiden hazırlık (bir kez)

- [ ] `.env`'e `PRIVACY_CONTACT` yazıldı, web sitesinde görünüyor.
- [ ] Bilgisayarda `gcloud auth application-default login` yapıldı. Var olmayan bir kişiyle
  kuru çalıştırma denendi:
  `node scripts/delete-user.mjs --project <id> --uid yok123` ("Auth hesabı: yok", 0 belge).
- [ ] Crashlytics'te hız uyarıları (velocity alerts) açık; e-posta bildirimleri geliyor.
- [ ] Blaze'e geçildiyse bütçe uyarısı tanımlı.
- [ ] `config/app` belgesi ve `minBuild` alanının yeri biliniyor (README §5 adım 9).
- [ ] Bu belgenin bir kopyası repodan bağımsız bir yerde (telefon, not uygulaması).

## 8. Olay kaydı şablonu

```
Olay no / başlık :
Fark edilme      : <tarih saat>, <nasıl>
Etki             : <kimler, ne kadar, hangi veri>
Kişisel veri?    : evet / hayır / bilinmiyor  → evetse 72 saat sınırı: <tarih saat>
Zaman çizelgesi  :
  <saat>  <ne yapıldı, kim>
Kök neden        :
Kurul bildirimi  : <tarih saat / gerekmedi, neden>
Kişilere bildirim: <tarih, yöntem / gerekmedi, neden>
Önlemler         :
Kapanış          : <tarih>
```
