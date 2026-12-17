# Gizlilik Politikası ve Aydınlatma Metni

Sürüm 4 · Aralık 2026

Bu metin, Arkada uygulamasının hangi kişisel verileri neden ve nasıl işlediğini 6698 sayılı Kişisel Verilerin Korunması Kanunu (KVKK) ve Avrupa Birliği Genel Veri Koruma Tüzüğü (GDPR) kapsamında açıklar.

## 1. Veri sorumlusu

Arkada'nın geliştiricisi veri sorumlusudur. İletişim için: {{contact}}.

## 2. Hangi verileri işliyoruz?

- **Hesap bilgileri:** e-posta adresin ya da telefon numaran. Yalnızca giriş için Google Firebase Authentication'da tutulur. Şifre yok: girişte telefonuna SMS kodu ya da e-postana tek kullanımlık giriş bağlantısı gönderilir. SMS'i ve e-postayı Google gönderir; bunun için numaran ya da adresin Google'a ve SMS'i ileten operatörlere iletilir.
- **Profil:** görünen adın, isteğe bağlı profil fotoğrafın, emojin ve renk seçimin. Kullanıcı kimliğini bilen kişiler (arkadaşların, sana istek gönderenler, aynı buluşmadakiler) bunları görebilir.
- **Arkadaş bulma kaydı:** doğrulanmış e-postanın ve telefonunun geri çevrilemez özeti (SHA-256). Yalnızca adresini ya da numaranı tam olarak bilen biri seni bulabilir. Kullanıcı listesi kimseye açık değildir.
- **Konum:** paylaşım açıkken **yalnızca son konumun**: enlem, boylam, doğruluk, yön, hız ve zaman. Konum geçmişi sunucuda tutulmaz; her yeni konum bir öncekinin üzerine yazılır. Kaydettiğin yerlerden (ev, iş, okul) birindeysen yalnız hangisi olduğu ("evde" gibi) de eklenir; yerin kendisi eklenmez.
- **Yaklaşık konum:** bir arkadaşın için "Yalnız semt" seçtiysen, konumunun yaklaşık 1 km'lik bir alanın merkezine yuvarlanmış hali ve zamanı. Doğruluk, yön ve hız tutulmaz. Yalnız böyle bir arkadaşın varken yazılır; seçimi kaldırınca silinir.
- **Pil durumu:** Ayarlar'da **Pil durumumu paylaş**'ı açtıysan, konumunla birlikte telefonunun pil seviyesi (%5'e yuvarlanmış) ve şarjda olup olmadığı. Yalnız konumunu tam gören arkadaşların görür; yalnız semt gördüğün arkadaşlara gitmez. Varsayılan kapalı; kapatınca hemen kaldırılır.
- **Sahte konum işareti:** telefonun konumu bir sahte konum uygulamasından alıyorsa (Android "sahte konum", iOS yazılımla taklit) konumunla birlikte bunu gösteren bir işaret. Konumunu tam gören arkadaşların kartında "konum doğrulanamadı" görür. Gerçek konuma dönünce kalkar.
- **Arkadaşlıklar ve istekler:** kiminle arkadaş olduğun, kiminle konum paylaştığın, gönderdiğin ve aldığın istekler (gönderenin ve alanın adıyla).
- **Davet bağlantıların:** oluşturduğun davet bağlantısının kodu, kullanıcı kimliğin ve görünen adın. Bağlantıyı (ya da QR kodunu) alan kişi bunları görür ve sana arkadaşlık isteği gönderebilir; bağlantı kendiliğinden arkadaş yapmaz.
- **Durum:** isteğe bağlı "ne yapıyorum" durumun (ör. "Kitap okuyorum", "Müsaitim, gelin!" ya da kendi yazdığın en çok 80 karakterlik metin), emojisi ve süresi.
- **Durum yanıtları:** bir arkadaşının "Müsaitim" durumuna "Geliyorum 👋" ya da başka bir durumuna "Ben de" dediğinde, kimin hangi duruma hangi yanıtı ne zaman verdiği. Yanıtta metin ya da konum yoktur.
- **Hızlı tepkiler:** bir arkadaşına 👋 ❤️ 😂 🔥 🤗 gönderdiğinde, kime hangi tepkiyi ne zaman gönderdiğin. Kişi başına yalnız son tepki tutulur; metin ya da konum yoktur.
- **Buluşmalar:** başlık, buluşma noktası, bitiş zamanı, davetliler, katılım yanıtları, buluşmaya kalan mesafe ile tahmini varış süresi ve noktaya varış zamanın. Varış zamanı, kabul ettiğin buluşmanın noktasına 75 metre yaklaşınca bir kez kaydedilir ve buluşmadakilere görünür; hayalet moddayken kaydedilmez. **Yarış modundaki** bir buluşmayı kabul ettiysen yoldayken kalan mesafen ve tahmini varış süren, arka planda konum paylaşımın açıksa uygulama arka plandayken de buluşmadakilerle paylaşılır. Konumunun kendisi (koordinat) buluşmada paylaşılmaz.
- **Buluşma sohbeti:** bir buluşmanın sohbetine yazdığın mesajlar (en çok 500 karakter), adın ve gönderme zamanı. "Konumumu gönder"e basıp onaylarsan o anki tam konumun da (konum kartı) mesaj olarak gider. Mesajlar buluşmayla birlikte, bittikten 1 gün sonra kendiliğinden silinir. Bir mesajı şikâyet edersen, şikâyetine o mesajın metni de eklenir.
- **Birebir sohbet:** bir arkadaşına yazdığın mesajlar (en çok 500 karakter; onaylarsan konum kartı dahil), adın, gönderme zamanı ve kime yazdığın. İkinizin ekranında "yeni mesaj" göstermek için kiminle en son ne zaman yazıştığınız da saklanır. Mesajlar 7 gün sonra kendiliğinden silinir.
- **Engellediklerin ve şikâyetler:** engellediğin kişilerin listesi (yalnızca sen görürsün) ve gönderdiğin şikâyetler (kimi, hangi nedenle, isteğe bağlı açıklamanla). Şikâyet ettiğin kişi şikâyetini göremez.
- **Rıza kaydı:** bu metni hangi sürümde, ne zaman ve hangi dilde onayladığın ve en az 13 yaşında olduğunu beyan ettiğin.
- **Çökme raporları:** uygulama çökerse ya da beklenmeyen bir hata olursa hatanın ayrıntısı (kodun neresinde olduğu), cihaz modeli, işletim sistemi ve uygulama sürümü, bellek ve disk durumu gibi tanılama bilgileri ve uygulamanın bu kurulumuna özgü rastgele bir kimlik. Konumun, adın, e-postan, telefonun ve kullanıcı kimliğin rapora eklenmez. Ayarlar → **Çökme raporları** ile kapatabilirsin.
- **Cihazdaki ayarlar:** "Yerlerim" ekranında kaydettiğin ev, iş ve okul konumları, "Çemberlerim" ekranında kurduğun çemberler (adları ve içindeki arkadaşlar; arkadaşların hangi çemberde olduklarını görmez), dil, harita görünümü, arka planda paylaşım tercihi ve konumunu görebildiğini bildiğin arkadaşların listesi (biri yeni eklenince seni uyarmak için) yalnızca telefonunda saklanır. **"Bugün"ü** açtıysan son 7 günün rotası ve durduğun yerler de yalnızca telefonunda tutulur: bize ya da arkadaşlarına gönderilmez, 7 günden eski günler kendiliğinden silinir, kapatınca hepsi silinir. Hayalet modun açık olup olmadığı profilinde de tutulur, böylece arkadaşların seni göremeyeceklerini bilir.

Reklam, analitik ya da izleme aracı kullanmıyoruz; yalnızca çökmeleri bulup düzeltmek için Firebase Crashlytics kullanıyoruz. Verilerini satmıyor ve reklam amacıyla paylaşmıyoruz.

## 3. Amaçlar ve hukuki sebepler

- Hesabını oluşturmak ve seni tanımak: sözleşmenin kurulması ve ifası (KVKK md. 5/2-c, GDPR md. 6/1-b).
- Konumunu yalnızca seçtiğin arkadaşlarınla paylaşmak, buluşma ve yol tarifi sunmak: **açık rızan** (KVKK md. 5/1, GDPR md. 6/1-a).
- Verilerinin yurt dışındaki sunucularda işlenmesi: **açık rızan** (KVKK md. 9).
- Çökmeleri bulup düzeltmek (çökme raporları): **açık rızan** (KVKK md. 5/1 ve md. 9, GDPR md. 6/1-a). Ayarlar'dan istediğin an geri alabilirsin.
- Güvenliği sağlamak, kötüye kullanımı önlemek, engelleme ve şikâyetleri işlemek: meşru menfaat (KVKK md. 5/2-f, GDPR md. 6/1-f).

## 4. Kimler görür?

- **Konumunu:** yalnızca kabul ettiğin ve konum paylaşımını açık bıraktığın arkadaşların. Hayalet mod ve "Konumumu kimler görüyor" ekranıyla istediğin an kapatabilirsin. Aynı ekranda "Yalnız semt" seçtiğin arkadaşın tam konumunu göremez, yalnız yaklaşık 1 km'lik alanı görür.
- **Durumunu:** konumunu görebilen arkadaşların (konumla aynı kural; tek kişiye kapattığında o kişi durumunu da göremez). Durum penceresindeki **Kimler görsün** ile durumunu bazı arkadaşlarından ya da bir çember dışındakilerden gizleyebilirsin; konumlarını görmeye devam ederler.
- **"Geliyorum" ve "Ben de" yanıtını:** yalnız yanıtladığın arkadaşın. Durumunu görmeyen biri yanıt veremez.
- **Hızlı tepkini:** yalnız gönderdiğin arkadaşın. Arkadaşın olmayan biri sana tepki gönderemez.
- **Buluşma sohbetindeki mesajlarını** (gönderdiğin konum kartı dahil): yalnız o buluşmaya davet edilenler; arkadaşın olmasalar da. Mesajını istediğin an silebilirsin; buluşmanın sahibi de silebilir.
- **Birebir sohbetteki mesajlarını:** yalnız yazdığın arkadaşın. Arkadaşlığınız biterse ikiniz de o sohbeti artık okuyamazsınız; kendi mesajlarını yine de silebilirsin.
- **Profilini:** kullanıcı kimliğini bilen kişiler (arkadaşların, sana istek gönderenler, aynı buluşmadakiler).
- **Hiç kimse** e-posta adresini ya da telefon numaranı uygulamada göremez.

## 5. Hizmet sağlayıcılar ve yurt dışına aktarım

- **Google Firebase** (Google Ireland Ltd. / Google LLC): giriş, veritabanı, çökme raporları (Crashlytics) ve uygulama doğrulaması (App Check). Veriler Google'ın Türkiye dışındaki sunucularında saklanır ve işlenir.
- **OpenFreeMap:** harita görüntüleri. Telefonun harita parçalarını indirirken bu hizmet IP adresini görür. Konumun gönderilmez; yalnızca bakılan harita bölgesi bellidir.
- **OpenRouteService** (HeiGIT gGmbH, Almanya): yol tarifi istediğinde başlangıç ve varış noktası bu hizmete gönderilir. Yer aramasında yedek olarak aranan metin ve yaklaşık bölge de gönderilebilir.
- **Photon** (komoot GmbH, Almanya): haritada yer aradığında aranan metin (ya da seçtiğin tür, ör. kafe) ve aramanın yapılacağı yaklaşık bölge bu hizmete gönderilir. Bölge, konumunun yaklaşık 1 km'ye yuvarlanmış hali ya da haritada başka bir yerde arıyorsan haritanın gösterdiği alandır. Tam konumun ve kimliğin gönderilmez; sonuçlar yakınlığa göre telefonunda sıralanır. Çevrimdışı harita indirirken de bölgeye ad vermek için (ör. "Kadıköy, İstanbul") bölgenin merkezi aynı şekilde yaklaşık 1 km'ye yuvarlanıp gönderilir.
- **Overpass API** (OpenStreetMap verisi, Almanya): arama sonucunda bir kafe, dükkân gibi bir yerin kartını açtığında, açılış saatlerini öğrenmek için yalnızca o yerin OpenStreetMap kimliği bu hizmete gönderilir. Konumun, araman ve kimliğin gönderilmez; hizmet yalnızca IP adresini görür.
- **Google Maps:** yalnızca "Google Maps'te aç" ya da "Toplu taşıma" düğmesine dokunduğunda, seçtiğin yerin ve (toplu taşımada) bulunduğun noktanın koordinatları Google Maps uygulamasına ya da web sitesine aktarılır. Oradan sonrası Google'ın gizlilik politikasına tabidir.

Bu aktarımlar, KVKK md. 9 kapsamında açık rızana dayanır. Rızanı vermezsen uygulamayı kullanamazsın, çünkü konum paylaşımı bu hizmetler olmadan çalışmaz.

## 6. Saklama süreleri

- **Son konum ve yaklaşık konum:** yeni konum geldikçe üzerine yazılır. Hayalet modu açtığında, çıkış yaptığında ve hesabını sildiğinde silinir. 7 gün boyunca güncellenmezse kendiliğinden silinir.
- **Durum:** seçtiğin süre (en çok 24 saat) bitince arkadaşlarına görünmez ve sunucudan kendiliğinden silinir. Kaldırdığında, çıkış yaptığında ve hesabını sildiğinde hemen silinir.
- **Durum yanıtları:** yanıt verilen durum bittikten en geç 1 saat sonra kendiliğinden silinir. Geri aldığında, durum sahibi durumunu kaldırdığında ya da çıkış yaptığında ve hesabını sildiğinde hemen silinir.
- **Hızlı tepkiler:** gönderildikten 1 gün sonra kendiliğinden silinir. Hesabını sildiğinde sana gelenler ve arkadaşlarına gönderdiğin son tepkiler hemen silinir.
- **Profil, arkadaşlıklar, buluşmalar, istekler, engel listesi, gönderdiğin şikâyetler ve rıza kaydı:** hesabın açık olduğu sürece saklanır, hesabını sildiğinde silinir.
- **Senin hakkında yapılan şikâyetler:** kötüye kullanımı incelemek için, inceleme bitene kadar saklanır. Buluşmalar ve sohbetleri bitişlerinden 1 gün sonra, birebir sohbet mesajları 7 gün sonra, yanıtlanmayan arkadaşlık istekleri 30 gün sonra kendiliğinden silinir.
- **Davet bağlantıları:** 48 saat geçerlidir, sonra kendiliğinden silinir. Yeni bağlantı oluşturduğunda ve hesabını sildiğinde hemen silinir.
- **Çökme raporları:** Google'da 90 gün saklanır, sonra silinir. Ayarlar'dan kapattığında telefonunda bekleyen raporlar gönderilmeden silinir.
- **Cihazdaki ayarlar:** uygulamayı silince silinir.
- Uygulama verileri telefonun bulut yedeğine alınmaz.

## 7. Hakların

KVKK md. 11 ve GDPR kapsamında şu haklara sahipsin: verilerinin işlenip işlenmediğini öğrenmek, bilgi istemek, düzeltilmesini ya da silinmesini istemek, aktarıldığı üçüncü kişileri öğrenmek, itiraz etmek, zararın giderilmesini istemek ve rızanı geri almak.

- **Düzeltme:** Ayarlar ekranında adını, fotoğrafını ve emojini değiştirebilirsin.
- **Erişim ve taşınabilirlik:** Ayarlar → **Verilerimi indir** ile sunucudaki bütün verini (profil, arkadaşlar, istekler, buluşmalar, buluşma ve birebir sohbetlere yazdığın mesajlar, son konum ve yaklaşık konum, durum) tek bir dosyada (JSON) alabilirsin. Dosya yalnız telefonunda oluşur; nereye göndereceğini sen seçersin.
- **Silme:** Ayarlar → **Hesabımı sil** ile bütün verilerin ve hesabın kalıcı olarak silinir.
- **Rızayı geri alma:** hayalet modu açarak ya da arkadaş bazında paylaşımı kapatarak konum paylaşımını hemen durdurabilirsin. Çökme raporlarını Ayarlar'dan kapatabilirsin. Rızanı tamamen geri almak için hesabını silebilirsin.
- Diğer talepler için: {{contact}}. Başvurunu en geç 30 gün içinde yanıtlarız. Kişisel Verileri Koruma Kurulu'na şikâyet hakkın saklıdır.

## 8. Güvenlik

- Bütün bağlantılar şifrelidir (HTTPS/TLS).
- Veritabanı erişim kuralları her kaydı yalnızca görmesi gereken kişilere açar ve sunucuda denetlenir.
- Uygulama doğrulaması (Firebase App Check): sunucu, isteğin değiştirilmemiş Arkada uygulamasından geldiğini denetler. Bunun için telefon, Android'de Google Play Integrity'den, iPhone'da Apple DeviceCheck'ten bir doğrulama sonucu alır. Bu sonuç seni tanımlamaz ve yalnızca kötüye kullanımı önlemek için kullanılır.
- E-posta ve telefon profilinde tutulmaz.

## 9. Yaş sınırı

Arkada 13 yaşından küçükler için değildir. 13 yaşından küçük olduğunu öğrendiğimiz hesapları sileriz.

## 10. Değişiklikler

Bu metin esaslı biçimde değişirse uygulama yeni sürümü sana gösterir ve yeniden onayını ister.
