# Google Play'e hazırlık

Bu klasör, Play Console'daki formlara yapıştırılacak cevapları tutar. Mağaza metinleri
`fastlane/metadata/android/<dil>/` altında: ileride `fastlane supply` ile otomatik
yüklenebilir. Uzunluk sınırlarını (`test/store/listing_test.dart`) bir test denetler.

Kararlar: DECISIONS D61 (mağaza giriş noktası), D62 (mağaza hazırlığı).

## 1. Sıra (elle yapılacaklar 🧑)

1. 🧑 Play Console hesabı aç (25 $, kimlik doğrulaması birkaç gün).
2. 🧑 Uygulama oluştur: ad **Arkada**, paket `app.arkada` (D79), varsayılan dil Türkçe, uygulama,
   ücretsiz. Paket kimliği ilk yüklemeden sonra değişmez.
3. 🧑 **Yükleme anahtarı** oluştur ve GitHub Secrets'a koy. Google, asıl imza anahtarını kendisi
   tutar (Play App Signing).
   - Yükleme anahtarı, demo APK'nın anahtarıyla aynı olmamalı.
   - Ayrıntılar: README §1 "Kalıcı imza anahtarı" ile aynı adımlar, farklı gizli adlarla.
4. 🧑 Gerçek Firebase projesini kur (README §5) ve `.env`'i doldur.
5. Mağaza derlemesi: `scripts/release/build_store.sh`
   - Yalnız gerçek Firebase'le, demo kodu olmadan (D61) bir AAB üretir.
   - Firebase ayarları ya da yükleme anahtarı eksikse durur. Hata ayıklama anahtarıyla
     imzalanmış bir paket Play'e yüklenemez.
6. 🧑 AAB'yi **Kapalı test** kanalına yükle. Test kullanıcılarının Gmail adreslerini ekle.
   - Yeni kişisel hesaplarda üretime çıkmak için en az **12 kişinin 14 gün kesintisiz** testte
     kalması gerekiyor.
7. 🧑 Aşağıdaki formları doldur (§2–§6).
8. 14 gün sonra üretime başvur.

## 2. Uygulama erişimi (incelemeci nasıl giriş yapar?)

Giriş şifresiz: SMS kodu ya da e-posta bağlantısı. İncelemeci için Firebase'de bir **test
telefon numarası** tanımla: Authentication → Sign-in method → Phone → *Phone numbers for
testing*. Bu numaraya SMS gitmez, kod sabittir, ücret yoktur.

Play Console → App content → App access → "All or some functionality is restricted":

> Sign in with phone number **+90 555 000 0001** and verification code **123456**
> (Firebase test number, no SMS is sent). After sign-in, accept the consent screen. To see
> friends on the map, send a friend request to **+90 555 000 0002** from "Friends → Add";
> a second test account is signed in on our device and accepts it.

(Numaraları ve kodu Firebase'de tanımladığınla değiştir. İkinci hesap için ikinci bir test
numarası tanımla, ya da incelemeye bir arkadaşının hesabıyla eşlik et.)

## 3. Data safety (Veri güvenliği) formu

Gizlilik politikasıyla (`assets/legal/privacy_*.md`) birebir aynı olmalı.

**Genel sorular:**

| Soru | Cevap |
|---|---|
| Uygulama kullanıcı verisi topluyor ya da paylaşıyor mu? | Evet |
| Toplanan bütün veriler aktarımda şifreleniyor mu? | Evet (HTTPS/TLS) |
| Kullanıcılar verilerinin silinmesini isteyebilir mi? | Evet: uygulama içinden (Ayarlar → Hesabımı sil) ve web'den (`https://<proje-id>.web.app/hesap-silme`, D42) |

**Toplanan veri türleri.** Hepsi için:
- Paylaşılıyor mu: **Hayır**.
- İsteğe bağlı mı: tabloda.
- Amaç: **Uygulama işlevselliği** (konumda ayrıca *Hesap yönetimi* değil). Çökme
  raporlarında ayrıca **Analiz** (Play çökme raporlamayı bu başlıkta da sayıyor).
- Reklam ve kişiselleştirme amacı **yok**.

| Kategori → tür | Toplanıyor | İsteğe bağlı | Not |
|---|---|---|---|
| Konum → **Kesin konum** | Evet | Hayır (çekirdek özellik) | Yalnız son konum, geçmiş yok. Arka planda paylaşım isteğe bağlı. Buluşmada koordinat değil, noktaya kalan mesafe/ETA ve varış zamanı (D67); yarış modunda arka planda da. Buluşma sohbetinde kullanıcı "Konumumu gönder"e basıp onaylarsa o anki konum bir mesaj olarak yalnız o buluşmanın davetlilerine gider, buluşmayla silinir (D127); birebir sohbette yalnız o arkadaşa gider, 7 gün sonra silinir (D130). Telefon konumu sahte konum uygulamasından alıyorsa konumla birlikte bir işaret gider (D133). |
| Konum → **Yaklaşık konum** | Evet | Evet | Yer aramasında ~1 km'ye yuvarlanmış bölge (Photon/ORS). Arkadaş için "Yalnız semt" seçilince ~1 km'lik hücre merkezi (D110). |
| Kişisel bilgiler → **Ad** | Evet | Hayır | Görünen ad. |
| Kişisel bilgiler → **E-posta adresi** | Evet | Evet (telefonla da girilebilir) | Giriş için; profilde değil, Firebase Auth'ta. |
| Kişisel bilgiler → **Telefon numarası** | Evet | Evet (e-postayla da girilebilir) | Giriş için. |
| Kişisel bilgiler → **Kullanıcı kimlikleri** | Evet | Hayır | Firebase kullanıcı kimliği. |
| Fotoğraflar ve videolar → **Fotoğraflar** | Evet | Evet | Profil fotoğrafı (küçültülmüş). |
| Uygulama etkinliği → **Uygulama içi diğer kullanıcı içeriği** | Evet | Evet | "Ne yapıyorum" durumu ve ona verilen "Geliyorum" ve "Ben de" yanıtları, buluşma başlıkları, şikâyet açıklaması. |
| Mesajlar → **Uygulama içi diğer mesajlar** | Evet | Evet | Buluşma sohbeti (D122): yalnız o buluşmanın davetlileri görür; buluşmayla birlikte bittikten 1 gün sonra silinir; gönderen ve buluşma sahibi silebilir; şikâyet edilebilir. Birebir sohbet (D130): yalnız iki arkadaş görür, arkadaşlık bitince okunamaz; 7 gün sonra silinir; gönderen silebilir; şikâyet edilebilir. |
| Uygulama bilgileri ve performans → **Kilitlenme günlükleri** | Evet | Evet (Ayarlar → Çökme raporları) | Firebase Crashlytics (D73). Yalnız rızadan sonra. |
| Uygulama bilgileri ve performans → **Tanılama** | Evet | Evet | Crashlytics raporundaki cihaz modeli, sistem sürümü, bellek/disk durumu. Ayrıca Ayarlar → "Pil durumumu paylaş" açıksa pil seviyesi (%5'e yuvarlanmış) ve şarjda mı (D116; Play "pil ömrü"nü bu türde sayıyor). Amaç: uygulama işlevselliği. Varsayılan kapalı. |
| Cihaz veya diğer kimlikler → **Cihaz veya diğer kimlikler** | Evet | Evet | Crashlytics'in kurulum kimliği (uygulama kurulumuna özgü rastgele kimlik). Reklam kimliği değil. |

**"Paylaşma" sayılmayanlar** (Play'in tanımına göre bu yüzden "Paylaşılıyor: Hayır"):
- **Hizmet sağlayıcılara aktarım:** Google Firebase (Crashlytics ve App Check dahil); yol tarifi için OpenRouteService; yer
  araması için Photon; yer kartındaki açılış saatleri için Overpass (yalnız yerin OSM kimliği
  gider, D120). Bunlar veriyi bizim adımıza, istenen işlevi sunmak için işliyor.
- **Kullanıcının başlattığı aktarım:** "Google Maps'te aç" / "Toplu taşıma" düğmesi.
- Arkadaşların konumu görmesi uygulamanın kendisi; Play bunu "paylaşma" saymaz.
  Yine de açıklamada belirtilir.

**Toplanmayanlar:**
- Kişiler/rehber: rehber okunmuyor; arkadaş, tam e-posta/telefonla aranıyor.
- Uygulama etkileşimleri, reklam kimliği.
- 🧑 Formu doldururken Firebase'in "Google Play veri güvenliği" sayfasındaki Crashlytics
  satırıyla karşılaştır (henüz karşılaştırılmadı; yukarıdaki üç satır temkinli, fazladan
  beyan yönünde).
- 🧑 App Check (D75) için de aynı sayfadaki App Check satırına bak. Bizim gördüğümüz:
  App Check'in iOS SDK'ları ayrı bir gizlilik bildirimi getirmiyor. Play Integrity ve
  DeviceCheck sonucu kişiyi tanımlamıyor, yalnız güvenlik ve kötüye kullanımı önleme için.
  Firebase sayfası ek bir tür sayıyorsa (ör. cihaz kimlikleri), amaçlara "Dolandırıcılığı
  önleme, güvenlik ve uygunluk" eklenmeli.
- Finansal bilgiler, sağlık bilgileri, mesajlar, dosyalar, takvim.

## 4. Arka planda konum beyanı

Play Console → App content → **Location permissions**.

**Çekirdek özellik:** "Live location sharing with friends while the app is closed."

**Neden arka planda gerekli (İngilizce, forma):**

> Arkada is a friend-finder: its core feature is showing your live location to friends you
> have accepted, so they can find you and meet up. Friends rely on the location being current
> even when your phone is in your pocket and the app is not open. Background sharing is off
> until you turn it on in a dedicated screen that explains why it is needed. While it is on, a
> persistent notification is shown (foreground service of type "location"). You can stop it at
> any time with Ghost mode, per-friend visibility or by turning background sharing off. Only the
> latest location is stored; there is no location history.

**Video (30 sn) senaryosu:** Telefon ekran kaydıyla, demo değil üretim derlemesiyle çek.
1. (0–5 sn) Uygulamayı aç, haritada arkadaşlar görünüyor.
2. (5–12 sn) Ayarlar → "Arka planda paylaş"a dokun. Açıklama ekranı görünsün: neden gerekli,
   bildirim görüneceği.
3. (12–18 sn) "Devam"a dokun. Android'in "Her zaman izin ver" ekranı görünsün, seç.
4. (18–24 sn) Ana ekrana dön. Bildirim çubuğunda "Arkada konumunu paylaşıyor" bildirimi.
5. (24–30 sn) İkinci telefonda arkadaşın haritası: birinci telefon kapalıyken konum güncelleniyor.
   Sonra birinci telefonda Hayalet mod açılıyor, paylaşım duruyor.

**Ön plan servisi (Android 14, FOREGROUND_SERVICE_LOCATION):** App content → Foreground
service permissions → **Location** → "User-initiated location sharing". Aynı video kullanılabilir.

## 5. Diğer formlar

| Form | Cevap |
|---|---|
| Ads | Uygulama reklam içermiyor. |
| Content rating (IARC) | Kategori: Social / Communication. Kullanıcılar arası etkileşim: **Evet**. Kullanıcı konumu paylaşımı: **Evet**. Şiddet, cinsellik, kumar, uyuşturucu: Hayır. Beklenen sonuç: 12+ / PEGI 12 civarı. |
| Target audience | **13–15, 16–17, 18+**. 13 yaş altı yok, çocuklara yönelik değil. Rıza ekranında 13+ beyanı (D42). |
| News app | Hayır |
| Government app | Hayır |
| Health | Hayır |
| Financial features | Hayır |
| Privacy policy URL | Firebase Hosting'te yayınlanan politika (README §5, D42) |
| Account deletion URL | `https://<proje-id>.web.app/hesap-silme` |
| User-generated content | Var: durum metni, buluşma başlığı. Şikâyet + engelleme (D43). Kullanım koşulları yasak içeriği ve hesap kapatmayı tanımlıyor (D68): uygulamada rıza ekranı ve Ayarlar, web'de `https://<proje-id>.web.app/kosullar` ve `/terms`. |

## 6. Mağaza sayfası

- Metinler: `fastlane/metadata/android/tr-TR` ve `en-US`.
  - `title.txt`: en çok 30 karakter.
  - `short_description.txt`: en çok 80 karakter.
  - `full_description.txt`: en çok 4000 karakter.
- Simge: 512×512 PNG, hazır: `fastlane/metadata/android/<dil>/images/icon.png` (D74).
- Tanıtım görseli: 1024×500, hazır: aynı klasörde `featureGraphic.png` (TR ve EN).
  İkisi de `scripts/brand/make_icons.py` ile üretiliyor.
- Telefon ekran görüntüleri: 4–8 adet, 16:9 ya da 9:16. CI'daki uçtan uca testin
  ekran görüntüleri (Actions → çalıştırma → artifact) temel alınabilir. Demo verisiyle
  çekildikleri için gerçek kişi bilgisi içermezler.
- Kategori: **Sosyal**. Etiketler: arkadaşlar, konum paylaşımı, harita.
- İletişim e-postası: 🧑 (gizlilik politikasındaki `PRIVACY_CONTACT` ile aynı olmalı).

## 7. Her yeni sürümde

- Derleme: `scripts/release/build_store.sh` (sürüm kodu hem pakete hem uygulamaya `APP_BUILD`
  olarak gider).
- Eski sürümlerle uyumsuz bir kural ya da veri değişikliği varsa önce yeni sürümü yayınla, sonra
  Firestore → `config/app.minBuild`'i yeni sürüm koduna yükselt (D69). Eski sürümler
  "Güncelleme gerekiyor" ekranı gösterir ve konum göndermeyi bırakır.
