// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appTitle => 'Arkada';

  @override
  String get email => 'E-posta';

  @override
  String get smsCode => 'SMS kodu';

  @override
  String get verify => 'Doğrula';

  @override
  String get demoAccounts => 'Demo hesaplar (giriş için dokun)';

  @override
  String get errorInvalidCredentials => 'Demo hesabına girilemedi.';

  @override
  String get errorInvalidCode => 'Kod hatalı.';

  @override
  String get errorInvalidPhone => 'Geçersiz telefon numarası.';

  @override
  String errorUnknown(Object message) {
    return 'Bir şeyler ters gitti: $message';
  }

  @override
  String get profileSetupTitle => 'Profilini oluştur';

  @override
  String get displayName => 'Adın';

  @override
  String get continueBtn => 'Devam';

  @override
  String get choosePhoto => 'Fotoğraf seç';

  @override
  String get mapModeWalking => 'Yürüyüş';

  @override
  String get mapModeDriving => 'Araç';

  @override
  String get ghostMode => 'Hayalet mod';

  @override
  String get ghostModeOn => 'Hayalet mod açık — kimse seni görmüyor';

  @override
  String get ghostOffNow =>
      'Hayalet mod kapandı, arkadaşların seni yeniden görüyor';

  @override
  String get ghostModeDesc =>
      'Açıkken konumun hiç gönderilmez. Arkadaşların hiçbir şey görmez.';

  @override
  String get ghostTimed => 'Süreli hayalet mod';

  @override
  String get ghostTimedDesc =>
      'Bir saatliğine ya da sabaha kadar gizlen; süre dolunca paylaşım kendiliğinden açılır';

  @override
  String ghostUntil(String time) {
    return '$time saatine kadar';
  }

  @override
  String get ghostTimedTitle => 'Ne kadar gizlenmek istersin?';

  @override
  String get ghostFor1h => '1 saat';

  @override
  String get ghostFor3h => '3 saat';

  @override
  String ghostForMorning(String time) {
    return 'Sabaha kadar ($time)';
  }

  @override
  String get ghostForOff => 'Ben kapatana kadar';

  @override
  String get ghostTimedNote =>
      'Süre dolunca paylaşım yeniden açılır: Arkada açıksa hemen, değilse uygulamayı açınca.';

  @override
  String get friends => 'Arkadaşlar';

  @override
  String get meetups => 'Buluşmalar';

  @override
  String get settings => 'Ayarlar';

  @override
  String get goToFriend => 'Yanına git';

  @override
  String updatedAgo(Object time) {
    return '$time güncellendi';
  }

  @override
  String get locationMocked =>
      '⚠️ Konum doğrulanamadı: sahte konum uygulaması açık olabilir';

  @override
  String get justNow => 'az önce';

  @override
  String minutesAgo(Object n) {
    return '$n dk önce';
  }

  @override
  String hoursAgo(Object n) {
    return '$n sa önce';
  }

  @override
  String distanceAway(Object distance) {
    return '$distance uzakta';
  }

  @override
  String get locationHidden => 'Konumunu seninle paylaşmıyor';

  @override
  String get incomingRequests => 'Arkadaşlık istekleri';

  @override
  String get outgoingRequests => 'Gönderilen istekler';

  @override
  String get accept => 'Kabul et';

  @override
  String get decline => 'Reddet';

  @override
  String get cancel => 'İptal';

  @override
  String get addFriend => 'Arkadaş ekle';

  @override
  String get searchHint => 'E-posta veya telefon numarası';

  @override
  String get search => 'Ara';

  @override
  String get sendRequest => 'İstek gönder';

  @override
  String get requestSent =>
      'İstek gönderildi. Karşı taraf kabul etmeden kimse konum göremez.';

  @override
  String get requestAccepted => 'Artık arkadaşsınız!';

  @override
  String get alreadyFriends => 'Zaten arkadaşsınız.';

  @override
  String get cannotAddSelf => 'Kendini ekleyemezsin.';

  @override
  String get noResults => 'Kullanıcı bulunamadı.';

  @override
  String get noFriends =>
      'Henüz arkadaşın yok. E-posta veya telefonla birini ekle.';

  @override
  String get removeFriend => 'Arkadaşlıktan çıkar';

  @override
  String removeFriendConfirm(Object name) {
    return '$name arkadaşlıktan çıkarılsın mı? Artık birbirinizi göremeyeceksiniz.';
  }

  @override
  String get whoSeesMe => 'Konumumu kimler görüyor';

  @override
  String get whoSeesMeDesc =>
      'Konumunu sadece bir kişiden gizlemek için onu kapat.';

  @override
  String get sharingOn => 'Seni görebiliyor';

  @override
  String get sharingOff => 'Ondan gizli';

  @override
  String get sharingApprox => 'Yalnız semtini görüyor';

  @override
  String get approxToggle => 'Yalnız semt (~1 km)';

  @override
  String get approxToggleDesc =>
      'Tam yerin yerine yaklaşık 1 km\'lik bir alan görür.';

  @override
  String get approxShown => '📍 yaklaşık konum, ~1 km';

  @override
  String get whoSeesMeGhost =>
      'Hayalet mod açık: şu anda kimse konumunu görmüyor.';

  @override
  String get language => 'Dil';

  @override
  String get turkish => 'Türkçe';

  @override
  String get english => 'English';

  @override
  String get signOut => 'Çıkış yap';

  @override
  String get profile => 'Profil';

  @override
  String get backgroundSharing => 'Arka planda paylaş';

  @override
  String get backgroundSharingDesc =>
      'Uygulama arka plandayken de paylaşmaya devam et. Paylaşım sırasında bir bildirim görünür (Android).';

  @override
  String get batteryOptTitle => 'Pil tasarrufu paylaşımı kesebilir';

  @override
  String get batteryOptDesc => 'Arkada\'yı pil kısıtlamasından muaf tut';

  @override
  String get batteryOptRestricted =>
      'Telefonun Arkada\'yı arka planda kısıtlıyor: uygulamadan çıkınca paylaşım durur.';

  @override
  String get batteryGuideTitle => 'Arka planda paylaşım kesilmesin';

  @override
  String get batteryGuideIntro =>
      'Bazı telefonlar pil için arka plandaki uygulamaları kapatır. Arkadaşların seni görmeye devam etsin diye:';

  @override
  String get batteryGuideStep =>
      'Uygulama bilgisi → Pil → Kısıtlanmamış (bazı telefonlarda \"Optimize etme\").';

  @override
  String get batteryGuideXiaomi =>
      'Xiaomi, Redmi, POCO: Ayarlar → Uygulamalar → Arkada → Otomatik başlatma\'yı aç; Pil tasarrufu → Kısıtlama yok.';

  @override
  String get batteryGuideSamsung =>
      'Samsung: Ayarlar → Pil → Arka plan kullanım sınırları → Arkada\'yı Uyku modundaki uygulamalardan çıkar ya da Hiç uyumayan uygulamalara ekle.';

  @override
  String get batteryGuideHuawei =>
      'Huawei, Honor: Ayarlar → Pil → Uygulama başlatma → Arkada → Elle yönet, üç seçeneği de aç.';

  @override
  String get batteryGuideOppo =>
      'OPPO, realme, OnePlus: Ayarlar → Pil → Arkada → Arka plan etkinliğine izin ver.';

  @override
  String get batteryGuideVivo =>
      'vivo: Ayarlar → Pil → Arka planda yüksek güç tüketimi → Arkada\'yı aç.';

  @override
  String get batteryGuideSwipe =>
      'Arkada\'yı son uygulamalar listesinden kaydırıp kapatma: yeniden açana kadar paylaşım durur.';

  @override
  String get batteryGuideMore =>
      'Başka telefonlar için adımlar: dontkillmyapp.com';

  @override
  String get batteryGuideOpen => 'Ayarları aç';

  @override
  String permissionStatus(Object status) {
    return 'Konum izni: $status';
  }

  @override
  String get permAlways => 'Her zaman';

  @override
  String get permWhileInUse => 'Uygulama kullanılırken';

  @override
  String get permDenied => 'Reddedildi';

  @override
  String get permServiceOff => 'Konum servisleri kapalı';

  @override
  String get openSettings => 'Ayarları aç';

  @override
  String get permTitle => 'Konumunu arkadaşlarınla paylaş';

  @override
  String get permBody =>
      'Arkada konumunu haritada sadece kabul ettiğin arkadaşlarına gösterir. İstediğin zaman hayalet modla herkesten, ayarlardan da tek bir kişiden gizlenebilirsin.';

  @override
  String get permBackgroundTitle => 'Uygulama kapalıyken de paylaşılsın mı?';

  @override
  String get permBackgroundBody =>
      'Uygulamaya bakmadığın zamanlarda da arkadaşların seni bulabilsin diye konuma \"Her zaman\" izni ver. Pil tasarrufu için hareket etmediğinde güncellemeler seyrekleşir. İstediğin zaman kapatabilirsin. Paylaşım sürerken bildirim çubuğunda küçük bir bildirim görünür; bunun için bildirim izni de istenecek.';

  @override
  String get allow => 'İzin ver';

  @override
  String get notNow => 'Şimdi değil';

  @override
  String get permNeeded => 'Kendini haritada görmek için konum izni gerekiyor.';

  @override
  String get notifTitle => 'Arkada konumunu paylaşıyor';

  @override
  String get notifText =>
      'Sadece onaylı arkadaşların görebilir. Durdurmak için hayalet modu aç.';

  @override
  String navTitle(Object name) {
    return '$name kişisine';
  }

  @override
  String get remaining => 'Kalan';

  @override
  String get eta => 'Tahmini varış';

  @override
  String get arrived => 'Vardın!';

  @override
  String get approximateRoute =>
      'Yaklaşık düz çizgi (gerçek yollar için OpenRouteService anahtarı ekle)';

  @override
  String get recalculating => 'Rota hesaplanıyor…';

  @override
  String get walking => 'Yürüyerek';

  @override
  String get driving => 'Araçla';

  @override
  String get endNavigation => 'Bitir';

  @override
  String get navStart => 'Başlat';

  @override
  String get navRecenter => 'Yeniden ortala';

  @override
  String get navFollowRoute => 'Rotayı izle';

  @override
  String approxSteps(String count) {
    return '≈ $count adım';
  }

  @override
  String navWalkedSteps(String count) {
    return '≈ $count adım yürüdün';
  }

  @override
  String get waitingLocation => 'Konumlar bekleniyor…';

  @override
  String get targetLocationUnknown => 'Şu anda konumu alınamıyor.';

  @override
  String get createMeetup => 'Buluşma noktası oluştur';

  @override
  String get meetupTitle => 'Başlık';

  @override
  String get meetupTitleHint => 'ör. Kahve ☕';

  @override
  String get duration => 'Bitiş süresi';

  @override
  String hoursShort(Object n) {
    return '$n sa';
  }

  @override
  String get inviteFriends => 'Arkadaş davet et';

  @override
  String get create => 'Oluştur';

  @override
  String get meetupCreated => 'Buluşma oluşturuldu, davetler gönderildi.';

  @override
  String invitedBy(Object name) {
    return '$name davet etti';
  }

  @override
  String get endMeetup => 'Buluşmayı bitir';

  @override
  String get endMeetupConfirm =>
      'Buluşma bitirilsin mi? Pin herkesin haritasından kaybolur.';

  @override
  String get participants => 'Katılımcılar';

  @override
  String get statusInvited => 'Davetli';

  @override
  String get statusAccepted => 'Geliyor';

  @override
  String get statusDeclined => 'Gelmiyor';

  @override
  String get getDirections => 'Yol tarifi al';

  @override
  String get noMeetups =>
      'Aktif buluşma yok. Oluşturmak için haritaya uzun bas.';

  @override
  String expiresIn(Object time) {
    return '$time sonra biter';
  }

  @override
  String get arrivedShort => 'Vardı';

  @override
  String get noEta => 'Henüz bilgi yok';

  @override
  String get selectAtLeastOne => 'En az bir arkadaş seç.';

  @override
  String get you => 'Sen';

  @override
  String demoBanner(Object mode) {
    return 'Demo: $mode';
  }

  @override
  String get retry => 'Tekrar dene';

  @override
  String get close => 'Kapat';

  @override
  String get save => 'Kaydet';

  @override
  String get ok => 'Tamam';

  @override
  String meetupPin(Object title) {
    return 'Buluşma: $title';
  }

  @override
  String get details => 'Detaylar';

  @override
  String get myLocation => 'Konumum';

  @override
  String pendingInvites(Object n) {
    return '$n davet';
  }

  @override
  String lastUploaded(Object time) {
    return 'Son paylaşım $time';
  }

  @override
  String get backgroundActive => 'Arka plan paylaşımı aktif';

  @override
  String get about => 'Hakkında';

  @override
  String get mapAttribution =>
      'Harita: OpenFreeMap © OpenMapTiles, veri © OpenStreetMap katkıcıları. Bina yükseklikleri: GHSL © AB/JRC (CC BY 4.0). Yer arama: Photon (komoot)';

  @override
  String get deleteAccount => 'Hesabımı sil';

  @override
  String get deleteAccountDesc =>
      'Profilin, konumun, arkadaşlıkların ve buluşmaların kalıcı olarak silinir.';

  @override
  String get deleteAccountConfirmTitle => 'Hesabın silinsin mi?';

  @override
  String get deleteAccountConfirmBody =>
      'Profilin, son konumun, arkadaşlıkların (iki taraftan da), arkadaşlık isteklerin ve oluşturduğun buluşmalar kalıcı olarak silinir; davet edildiğin buluşmalardan ayrılırsın. Bu işlem geri alınamaz.';

  @override
  String get deleteAccountConfirmBtn => 'Kalıcı olarak sil';

  @override
  String get deletingAccount => 'Hesabın siliniyor…';

  @override
  String get accountDeleted => 'Hesabın silindi.';

  @override
  String get deleteAccountReauthTitle => 'Önce kimliğini doğrula';

  @override
  String get deleteAccountReauthBody =>
      'Güvenliğin için hesabın silinmeden önce bunun sen olduğunu doğrulamamız gerekiyor. Çıkış yapman gerekmez.';

  @override
  String get reauthTitle => 'Kimliğini doğrula';

  @override
  String reauthIntroEmail(String email) {
    return '$email adresine tek kullanımlık bir bağlantı göndereceğiz. Bu telefonda aç: buraya dönersin ve hesabını silmeye devam edebilirsin.';
  }

  @override
  String reauthIntroPhone(String phone) {
    return '$phone numarasına SMS ile tek kullanımlık bir kod göndereceğiz.';
  }

  @override
  String get reauthSendLink => 'Bağlantıyı gönder';

  @override
  String get reauthSendCode => 'Kodu gönder';

  @override
  String get reauthNoTarget =>
      'Bu hesapta doğrulama için e-posta adresi ya da telefon numarası yok. Çıkış yap, tekrar giriş yap ve “Hesabımı sil”e yeniden dokun.';

  @override
  String reauthLinkSent(String email) {
    return '$email adresine bir doğrulama bağlantısı gönderdik.';
  }

  @override
  String get reauthLinkHelp =>
      'E-postayı bu telefonda aç ve bağlantıya dokun. Oturumun açık kalır; sen yeniden onaylamadan hiçbir şey silinmez.';

  @override
  String deleteAccountFailed(Object message) {
    return 'Hesabın silinemedi: $message';
  }

  @override
  String get emailNotVerified =>
      'E-postan doğrulanmadı: arkadaşların seni henüz e-postayla bulamaz.';

  @override
  String get sendVerification => 'Bağlantı gönder';

  @override
  String verificationSent(Object email) {
    return 'Doğrulama e-postası $email adresine gönderildi.';
  }

  @override
  String get iVerified => 'Doğruladım';

  @override
  String get emailVerifiedNow =>
      'E-posta doğrulandı. Arkadaşların artık seni bulabilir.';

  @override
  String get stillNotVerified =>
      'Henüz doğrulanmamış. Önce e-postadaki bağlantıya dokun.';

  @override
  String get searchPrivacyNote =>
      'Seni yalnızca e-postanı ya da telefon numaranı tam olarak bilenler bulabilir.';

  @override
  String get noConnection => 'internet bağlantısı yok';

  @override
  String get consentTitle => 'Başlamadan önce';

  @override
  String get consentIntro =>
      'Arkada konumunu yalnızca seçtiğin arkadaşlarınla paylaşır. Kısaca:';

  @override
  String get consentLocation =>
      'Paylaşım açıkken arkadaşların son konumunu görür. Konum geçmişi tutulmaz.';

  @override
  String get consentWho =>
      'Yalnızca kabul ettiğin arkadaşlar görür. Hayalet modla istediğin an gizlenirsin.';

  @override
  String get consentAbroad =>
      'Verilerin Google Firebase\'in yurt dışındaki sunucularında saklanır. Yol tarifi için başlangıç ve varış noktası OpenRouteService\'e, yer aramasında aranan metin ve yaklaşık bölge Photon\'a (komoot) gönderilir.';

  @override
  String get consentDelete =>
      'Ayarlar → Hesabımı sil ile bütün verilerin silinir.';

  @override
  String get consentAge => '13 yaşında ya da daha büyüğüm.';

  @override
  String get consentAccept =>
      'Konumumun ve profil bilgilerimin yukarıda anlatıldığı gibi işlenmesine ve yurt dışındaki sunuculara aktarılmasına açık rıza veriyorum.';

  @override
  String get consentContinue => 'Kabul ediyorum';

  @override
  String get consentDecline => 'Kabul etmiyorum, çıkış yap';

  @override
  String get privacyPolicy => 'Gizlilik politikası';

  @override
  String get readPrivacyPolicy => 'Gizlilik politikasının tamamını oku';

  @override
  String get privacyContactFallback =>
      'uygulamanın mağaza sayfasındaki geliştirici iletişim adresi';

  @override
  String get block => 'Engelle';

  @override
  String blockConfirmTitle(Object name) {
    return '$name engellensin mi?';
  }

  @override
  String get blockConfirmBody =>
      'Arkadaşlığınız ve aranızdaki istekler silinir. Sana istek gönderemez, konumunu göremez; buluşma davetleri gizlenir. Engeli Ayarlar → Engellenenler\'den kaldırabilirsin.';

  @override
  String blocked(Object name) {
    return '$name engellendi.';
  }

  @override
  String get report => 'Şikâyet et';

  @override
  String reportTitle(Object name) {
    return '$name adlı kişiyi şikâyet et';
  }

  @override
  String get reportReasonSpam => 'Spam ya da sahte hesap';

  @override
  String get reportReasonInappropriate => 'Uygunsuz isim ya da fotoğraf';

  @override
  String get reportReasonHarassment => 'Taciz ya da rahatsız etme';

  @override
  String get reportReasonOther => 'Başka bir şey';

  @override
  String get reportNote => 'Açıklama (isteğe bağlı)';

  @override
  String get reportAlsoBlock => 'Bu kişiyi de engelle';

  @override
  String get reportSend => 'Gönder';

  @override
  String get reportSent => 'Şikâyetin alındı, inceleyeceğiz. Teşekkürler.';

  @override
  String get blockedUsers => 'Engellenenler';

  @override
  String get noBlockedUsers => 'Kimseyi engellemedin.';

  @override
  String get unblock => 'Engeli kaldır';

  @override
  String get blockedLabel => 'Engellendi';

  @override
  String get signInIntro =>
      'Telefon numaranı ya da e-postanı yaz. Şifre yok: telefonuna bir kod, e-postana bir giriş bağlantısı gönderiyoruz.';

  @override
  String get phoneOrEmail => 'Telefon numarası veya e-posta';

  @override
  String get phoneOrEmailHint => '0532 123 45 67 ya da ad@ornek.com';

  @override
  String get continueAction => 'Devam';

  @override
  String get newAccountNote => 'Hesabın yoksa ilk girişte açılır.';

  @override
  String codeSentTo(Object phone) {
    return '$phone numarasına 6 haneli bir kod gönderdik.';
  }

  @override
  String get resendCode => 'Kodu tekrar gönder';

  @override
  String get resendLink => 'Bağlantıyı tekrar gönder';

  @override
  String resendIn(Object seconds) {
    return 'Tekrar gönder ($seconds sn)';
  }

  @override
  String get changeNumber => 'Numarayı değiştir';

  @override
  String get changeEmail => 'E-postayı değiştir';

  @override
  String linkSentTo(Object email) {
    return '$email adresine bir giriş bağlantısı gönderdik.';
  }

  @override
  String get linkInstructions =>
      'E-postayı bu telefonda aç ve bağlantıya dokun: uygulama açılır ve giriş yapılır. Birkaç dakikada gelmezse gereksiz (spam) klasörüne bak.';

  @override
  String get pasteLink => 'Kopyaladığım bağlantıyı kullan';

  @override
  String get pasteLinkHelp =>
      'Bağlantı uygulama yerine tarayıcıda açılırsa bağlantıyı kopyala, sonra bu düğmeye dokun.';

  @override
  String get linkEmailQuestion =>
      'Bu giriş bağlantısı hangi e-posta adresine gönderilmişti?';

  @override
  String get demoFillCode => 'Demo: kodu doldur';

  @override
  String get demoOpenLink => 'Demo: e-postadaki bağlantıyı aç';

  @override
  String get errorInvalidIdentifier =>
      'Geçerli bir telefon numarası (0532 123 45 67) ya da e-posta yaz.';

  @override
  String get errorInvalidEmail => 'E-posta adresi geçersiz.';

  @override
  String get errorCodeExpired => 'Kodun süresi doldu. Yeni kod iste.';

  @override
  String get errorLinkInvalid =>
      'Bu bağlantı geçersiz ya da süresi dolmuş. Yeni bağlantı iste.';

  @override
  String get errorLinkEmailMismatch =>
      'Bu bağlantı başka bir e-posta adresine gönderilmiş.';

  @override
  String get errorPhoneUnavailable =>
      'Telefonla giriş şu an kullanılamıyor. E-postanla dene.';

  @override
  String get errorTooManyRequests =>
      'Çok fazla deneme oldu. Biraz bekleyip tekrar dene.';

  @override
  String get clipboardNoLink =>
      'Panoda giriş bağlantısı yok. Önce e-postadaki bağlantıyı kopyala.';

  @override
  String get searchPlaces => 'Yer ara';

  @override
  String get searchPlacesHint => 'Yer ya da adres ara';

  @override
  String searchFrequentHint(String name) {
    return 'En sık: $name';
  }

  @override
  String get frequentPlace => 'En sık gittiğin';

  @override
  String get searchPlacesIntro =>
      'Yakındaki yerleri bul: yaz ya da yukarıdan bir tür seç. Sonuçlar yakından uzağa sıralanır.';

  @override
  String get noPlacesFound => 'Sonuç bulunamadı. Başka bir kelime dene.';

  @override
  String get placeSearchFailed =>
      'Arama yapılamadı. İnternet bağlantını kontrol et.';

  @override
  String get placeSearchAttribution =>
      'Arama: Photon · © OpenStreetMap katkıcıları';

  @override
  String get directions => 'Yol tarifi';

  @override
  String get setMeetupHere => 'Burada buluşma ayarla';

  @override
  String hoursOpenUntil(String time) {
    return 'Açık · kapanış $time';
  }

  @override
  String hoursClosingSoon(String time) {
    return 'Yakında kapanıyor · $time';
  }

  @override
  String hoursClosedUntil(String time) {
    return 'Kapalı · açılış $time';
  }

  @override
  String get hoursAlwaysOpen => '7/24 açık';

  @override
  String get hoursClosed => 'Kapalı';

  @override
  String showResultsOnMap(int count) {
    return '$count sonucun hepsini haritada göster';
  }

  @override
  String placesOnMapPill(int count) {
    return 'Haritada $count yer · Temizle';
  }

  @override
  String get chat => 'Sohbet';

  @override
  String chatUnread(int count) {
    return 'Sohbet · $count yeni';
  }

  @override
  String chatTitle(String title) {
    return '$title · Sohbet';
  }

  @override
  String get chatEmpty =>
      'Henüz mesaj yok. Yoldaysan ya da gecikeceksen buradan haber ver.';

  @override
  String get chatHint => 'Mesaj yaz';

  @override
  String get chatMessage => 'Mesaj';

  @override
  String get chatMessageNew => 'Mesaj · yeni';

  @override
  String get chatNewMessage => '💬 Yeni mesaj';

  @override
  String get chatQuickWhere => 'Neredesin? 👀';

  @override
  String get chatDirectEmpty =>
      'Henüz mesaj yok. Mesajlar 7 gün sonra silinir.';

  @override
  String get chatDirectNotFriends =>
      'Artık arkadaş değilsiniz; buraya yazılamaz.';

  @override
  String chatLocationConfirmDirect(String name) {
    return 'Tam konumun $name adlı kişiye gönderilsin mi? 7 gün sonra silinir.';
  }

  @override
  String get chatSend => 'Gönder';

  @override
  String get chatClosed => 'Buluşma bitti, sohbete artık yazılamaz.';

  @override
  String get chatDeclined => 'Buluşmayı geri çevirdin, sohbete yazamazsın.';

  @override
  String get chatQuickOnMyWay => 'Yoldayım 🚶';

  @override
  String get chatQuickLate => 'Biraz gecikeceğim ⏰';

  @override
  String get chatQuickHere => 'Vardım 📍';

  @override
  String get chatQuickOk => 'Tamam 👍';

  @override
  String get chatDelete => 'Mesajı sil';

  @override
  String get chatDeleteConfirm => 'Bu mesaj herkesten silinsin mi?';

  @override
  String get chatReport => 'Mesajı şikâyet et';

  @override
  String get chatSendFailed => 'Gönderilemedi. Bağlantını kontrol et.';

  @override
  String get chatYou => 'Sen';

  @override
  String chatMessageLabel(String name, String time, String text) {
    return '$name, $time: $text';
  }

  @override
  String get openInGoogleMaps => 'Google Maps\'te aç';

  @override
  String get transitInGoogleMaps => 'Toplu taşıma';

  @override
  String get transitHelp =>
      'Metro, otobüs ve vapur tarifi Google Maps\'te açılır.';

  @override
  String get routeSteps => 'Adımlar';

  @override
  String get noRouteSteps => 'Bu rota için adım adım tarif yok.';

  @override
  String get couldNotOpenMaps => 'Google Maps açılamadı.';

  @override
  String get fastestRoute => 'En hızlı';

  @override
  String get myStatus => 'Durumun';

  @override
  String get statusQuestion => 'Şu an ne yapıyorsun?';

  @override
  String get statusHint =>
      'Konumunu görebilen arkadaşların haritada simgende ve kartında görür. Süre dolunca kendiliğinden silinir.';

  @override
  String get statusAudience => 'Kimler görsün';

  @override
  String statusAudienceAll(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Konumunu gören $count arkadaşın hepsi',
    );
    return '$_temp0';
  }

  @override
  String statusAudienceSome(int count, int total) {
    return 'Konumunu gören $total arkadaştan $count kişi';
  }

  @override
  String get statusAudienceTitle => 'Durumumu kimler görsün';

  @override
  String get statusAudienceDesc =>
      'Durumunu yalnız konumunu gören arkadaşların görebilir. Buradan bazılarından gizleyebilirsin; konumunu görmeye devam ederler.';

  @override
  String get statusAudienceEveryone => 'Herkes';

  @override
  String get statusAudienceNoLocation =>
      'Konumunu görmüyor, durumunu da göremez';

  @override
  String get statusCustomHint => 'Kendi durumunu yaz…';

  @override
  String get statusFor => 'Ne kadar süre?';

  @override
  String statusHours(int hours) {
    return '$hours saat';
  }

  @override
  String get statusShare => 'Paylaş';

  @override
  String get statusClear => 'Durumu kaldır';

  @override
  String statusUntil(String time) {
    return '$time saatine kadar';
  }

  @override
  String statusSaveFailed(String message) {
    return 'Durum kaydedilemedi: $message';
  }

  @override
  String get statusReading => 'Kitap okuyorum';

  @override
  String get statusStudying => 'Ders çalışıyorum';

  @override
  String get statusEating => 'Yemek yiyorum';

  @override
  String get statusCoffee => 'Kahve içiyorum';

  @override
  String get statusWorking => 'Çalışıyorum';

  @override
  String get statusSport => 'Spor yapıyorum';

  @override
  String get statusAvailable => 'Müsaitim, gelin!';

  @override
  String get statusAlone => 'Biraz yalnız kalmak istiyorum';

  @override
  String get setStatus => 'Durum paylaş';

  @override
  String get recentSearches => 'Son aramalar';

  @override
  String get clearRecent => 'Temizle';

  @override
  String get placeCategoryCafe => 'Kafe';

  @override
  String get placeCategoryFood => 'Yemek';

  @override
  String get placeCategoryDessert => 'Tatlı';

  @override
  String get placeCategoryBar => 'Bar';

  @override
  String get placeCategoryPark => 'Park';

  @override
  String get placeCategoryCinema => 'Sinema';

  @override
  String get searchScopeNearMe => 'Yakınımda';

  @override
  String get searchScopeMapArea => 'Haritadaki bölgede';

  @override
  String get showWholeRoute => 'Tüm rotayı göster';

  @override
  String compassDir(String dir) {
    String _temp0 = intl.Intl.selectLogic(dir, {
      'n': 'kuzeyde',
      'ne': 'kuzeydoğuda',
      'e': 'doğuda',
      'se': 'güneydoğuda',
      's': 'güneyde',
      'sw': 'güneybatıda',
      'w': 'batıda',
      'nw': 'kuzeybatıda',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String distanceDirection(Object distance, Object direction) {
    return '$distance $direction';
  }

  @override
  String get inviteByLink => 'Davet bağlantısı / QR kod';

  @override
  String get inviteTitle => 'Davet bağlantın';

  @override
  String get inviteExplain =>
      'Bağlantıyı gönder ya da QR kodu yanındaki kişinin telefon kamerasına okut. Açan kişi sana arkadaşlık isteği gönderir; sen kabul edince birbirinizi haritada görürsünüz. E-posta ya da telefon numarası paylaşılmaz.';

  @override
  String inviteValidUntil(String time) {
    return '$time saatine kadar geçerli';
  }

  @override
  String get inviteCopy => 'Kopyala';

  @override
  String get inviteCopied => 'Bağlantı kopyalandı';

  @override
  String get inviteShare => 'Paylaş';

  @override
  String inviteShareText(String link) {
    return 'Arkada\'da arkadaş olalım: $link';
  }

  @override
  String get inviteRenew => 'Yeni bağlantı oluştur';

  @override
  String get inviteRenewNote =>
      'Eski bağlantı artık çalışmaz. Bağlantı yanlış birine gittiyse kullan.';

  @override
  String get inviteQrLabel => 'Davet bağlantısının QR kodu';

  @override
  String inviteFromTitle(String name) {
    return '$name seni davet ediyor';
  }

  @override
  String inviteFromBody(String name) {
    return '$name kişisine arkadaşlık isteği gönderilsin mi? O kabul edince birbirinizi haritada görürsünüz.';
  }

  @override
  String get inviteSendRequest => 'İstek gönder';

  @override
  String get inviteInvalid =>
      'Davet bağlantısı geçersiz ya da süresi dolmuş. Arkadaşından yenisini iste.';

  @override
  String get inviteOwn => 'Bu senin davet bağlantın. Arkadaşına gönder.';

  @override
  String get inviteFailed => 'İstek gönderilemedi.';

  @override
  String get noFriendsPill => 'Henüz arkadaşın yok · Davet et';

  @override
  String get motionWalking => '🚶 yürüyor';

  @override
  String get motionDriving => '🚗 araçta';

  @override
  String get raceAllHere => '🎉 Herkes geldi!';

  @override
  String atPlace(String place) {
    String _temp0 = intl.Intl.selectLogic(place, {
      'home': '🏠 evde',
      'work': '💼 işte',
      'school': '🎓 okulda',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String placeName(String place) {
    String _temp0 = intl.Intl.selectLogic(place, {
      'home': 'Ev',
      'work': 'İş',
      'school': 'Okul',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get myPlaces => 'Yerlerim';

  @override
  String get myPlacesDesc =>
      'Ev, iş, okul: arkadaşların \"🏠 evde\" gibi bir etiket görür';

  @override
  String get myPlacesInfo =>
      'Yerlerin yalnız bu telefonda kalır, sunucuya gitmez. Birine 150 m yaklaşınca arkadaşların avatarında 🏠 / 💼 / 🎓 ve kartında \"evde\" gibi bir etiket görür; yerin kendisini göremez. \"Yalnız semt\" gören arkadaşların bu etiketi de görmez.';

  @override
  String get placeNotSet => 'Ayarlanmadı';

  @override
  String get placeSetHere => 'Buradayım';

  @override
  String placeSetHereHint(String place) {
    return '$place olarak şu anki konumunu kaydet';
  }

  @override
  String get placeRemove => 'Kaldır';

  @override
  String placeDistance(String distance) {
    return 'Kayıtlı · $distance uzakta';
  }

  @override
  String get placeYouAreHere => 'Kayıtlı · şu an buradasın';

  @override
  String placeSaved(String place) {
    return '$place kaydedildi';
  }

  @override
  String get placeNeedsLocation =>
      'Konumun henüz bilinmiyor. Konum izni açık mı?';

  @override
  String nearestFriendPill(Object name, Object where) {
    return 'En yakın: $name, $where · Listeyi aç';
  }

  @override
  String get friendsListPill => 'Arkadaş listesi, yakından uzağa · Aç';

  @override
  String get locationOffPill => 'Konum izni kapalı · Aç';

  @override
  String get locationServiceOffPill => 'Telefonun konumu kapalı · Aç';

  @override
  String get offlinePill =>
      'Çevrimdışı · değişiklikler bağlantı gelince gönderilecek';

  @override
  String get noFriendsTitle => 'Henüz arkadaşın yok';

  @override
  String get noFriendsBody =>
      'Davet bağlantını gönder ya da QR kodunu yanındakine okut. Tam e-posta adresini ya da telefon numarasını biliyorsan onunla da arayabilirsin.';

  @override
  String get addByEmailOrPhone => 'E-posta ya da telefonla ara';

  @override
  String get settingsAction => 'Ayarlar';

  @override
  String get replyComing => 'Geliyorum 👋';

  @override
  String replySent(String name) {
    return 'Gönderildi ✓ $name uygulamada görecek.';
  }

  @override
  String get replyUndo => 'Geri al';

  @override
  String get replyFailed =>
      'Gönderilemedi: durum değişmiş ya da bitmiş olabilir.';

  @override
  String comingOne(String name) {
    return '$name geliyor';
  }

  @override
  String comingTwo(String a, String b) {
    return '$a ve $b geliyor';
  }

  @override
  String comingMany(String name, int count) {
    return '$name ve $count kişi daha geliyor';
  }

  @override
  String replyMeToo(String emoji) {
    return 'Ben de $emoji';
  }

  @override
  String meTooOne(String name) {
    return '$name: ben de!';
  }

  @override
  String meTooTwo(String a, String b) {
    return '$a ve $b: ben de!';
  }

  @override
  String meTooMany(String name, int count) {
    return '$name ve $count kişi daha: ben de!';
  }

  @override
  String get inviteLoadFailed =>
      'Davet bağlantısı oluşturulamadı. İnternet bağlantını kontrol edip tekrar dene.';

  @override
  String get raceMode => '🏁 Yarış modu';

  @override
  String get raceModeHint =>
      'Herkesin varış saati ve sırası görünür. Yoldayken mesafen ve tahmini varışın arka planda da paylaşılır.';

  @override
  String get raceSafety => 'Güvenli sür: hız yapma, kurallara uy.';

  @override
  String raceArrivedCount(int arrived, int total) {
    return '$total kişiden $arrived kişi vardı';
  }

  @override
  String raceWinner(String name, String time) {
    return '🥇 İlk $name geldi · $time';
  }

  @override
  String raceWinnerYou(String time) {
    return '🥇 İlk sen geldin · $time';
  }

  @override
  String arrivedAtTime(String time) {
    return 'Varış $time';
  }

  @override
  String placeNth(int place) {
    return '$place.';
  }

  @override
  String raceArrivedSnack(String name, int place) {
    return '🏁 $name vardı — $place.';
  }

  @override
  String raceYouArrivedSnack(int place) {
    return '🏁 Vardın — $place. sıradasın';
  }

  @override
  String get termsOfUse => 'Kullanım koşulları';

  @override
  String get openSourceLicenses => 'Açık kaynak lisansları';

  @override
  String get exportData => 'Verilerimi indir';

  @override
  String get exportDataDesc =>
      'Sunucudaki bütün verin tek bir dosyada (JSON): profil, arkadaşlar, istekler, buluşmalar, son konum ve durum.';

  @override
  String get exportPreparing => 'Verilerin hazırlanıyor…';

  @override
  String get exportFailed =>
      'Veriler alınamadı. İnternet bağlantını kontrol edip tekrar dene.';

  @override
  String get readTerms => 'Kullanım koşullarını oku';

  @override
  String get consentTerms => 'Kullanım koşullarını okudum ve kabul ediyorum.';

  @override
  String get updateRequiredTitle => 'Güncelleme gerekiyor';

  @override
  String get updateRequiredBody =>
      'Arkada\'nın bu sürümü artık desteklenmiyor. Konum paylaşımın, uygulamayı güncelleyene kadar duraklatıldı.';

  @override
  String get updateOpenStore => 'Mağazada güncelle';

  @override
  String viewerNewOne(String name) {
    return '$name artık konumunu görebilir';
  }

  @override
  String viewerNewTwo(String a, String b) {
    return '$a ve $b artık konumunu görebilir';
  }

  @override
  String viewerNewMany(String name, int count) {
    return '$name ve $count kişi daha artık konumunu görebilir';
  }

  @override
  String viewerReminder(int count) {
    return 'Konumunu $count kişi görebiliyor · gözden geçir';
  }

  @override
  String get viewerDismiss => 'Kapat';

  @override
  String viewerAddedOn(String date) {
    return 'eklendi: $date';
  }

  @override
  String get viewerNewBadge => 'Yeni';

  @override
  String whoSeesMeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kişi',
      zero: 'Kimse',
    );
    return '$_temp0';
  }

  @override
  String get consentCrash =>
      'Uygulama çökerse hatayı düzeltebilmemiz için hata ayrıntısı ve cihaz modeli Google Firebase Crashlytics\'e gönderilir. Konumun, adın, e-postan ve telefonun eklenmez. Ayarlar\'dan kapatabilirsin.';

  @override
  String get crashReports => 'Çökme raporları';

  @override
  String get crashReportsDesc =>
      'Uygulama çökerse hata ayrıntısı ve cihaz bilgisi (model, sistem sürümü) Google Firebase Crashlytics\'e gönderilir. Konum, ad, e-posta ve telefon eklenmez.';

  @override
  String get appearance => 'Görünüm';

  @override
  String get themeSystem => 'Sistem';

  @override
  String get themeLight => 'Açık';

  @override
  String get themeDark => 'Koyu';

  @override
  String get appearanceDesc =>
      'Uygulamanın renkleri. Haritanın teması aşağıda ayrı seçilir.';

  @override
  String get accentColor => 'Vurgu rengi';

  @override
  String get accentColorDesc =>
      'Düğmeler, seçimler ve haritada senin avatarının halkası.';

  @override
  String get accentPink => 'Pembe';

  @override
  String get accentLavender => 'Lavanta';

  @override
  String get accentMint => 'Nane';

  @override
  String get accentPeach => 'Şeftali';

  @override
  String get accentSky => 'Gökyüzü';

  @override
  String get accentLemon => 'Limon';

  @override
  String get introSkip => 'Atla';

  @override
  String get introNext => 'İleri';

  @override
  String get introStart => 'Başlayalım';

  @override
  String get intro1Title => 'Arkadaşların haritada';

  @override
  String get intro1Body =>
      'Kabul ettiğin arkadaşlarını canlı haritada, oldukları yerde gör.';

  @override
  String get intro2Title => 'Kontrol sende';

  @override
  String get intro2Body =>
      'Hayalet modla herkesten, Ayarlar\'dan tek bir kişiden gizlen.';

  @override
  String get intro3Title => 'Buluş';

  @override
  String get intro3Body =>
      'Haritaya uzun basıp buluşma noktası seç, arkadaşlarını çağır.';

  @override
  String get intro4Title => 'Hazır mısın?';

  @override
  String get intro4Body =>
      'Önce kısa bir onay, sonra konum izni. Neyi kiminle paylaşacağını hep sen seçersin.';

  @override
  String introPage(int n, int total) {
    return 'Sayfa $n/$total';
  }

  @override
  String get mapTheme => 'Harita teması';

  @override
  String get mapThemePastel => 'Pastel';

  @override
  String get mapThemeNight => 'Gece';

  @override
  String get mapThemePaper => 'Kâğıt';

  @override
  String get mapThemeContrast => 'Yüksek kontrast';

  @override
  String get mapThemeContrastSuggest =>
      'Telefonunda kontrast artırılmış: harita da öyle olsun mu?';

  @override
  String get mapThemeContrastUse => 'Kullan';

  @override
  String get autoNightMap => 'Otomatik gece haritası';

  @override
  String get autoNightMapDesc =>
      'Güneş battıktan yarım saat sonra harita Gece temasına geçer, doğunca geri döner. Saatler konumuna göre telefonda hesaplanır.';

  @override
  String get mapThemeOcean => 'Okyanus';

  @override
  String get mapThemeForest => 'Orman';

  @override
  String get mapThemeSunset => 'Gün batımı';

  @override
  String get mapThemeNeon => 'Neon';

  @override
  String get mapThemeAtlas => 'Retro atlas';

  @override
  String get mapThemeWinter => 'Kış';

  @override
  String get seasonalMap => 'Mevsimsel tema';

  @override
  String get seasonalMapDesc =>
      'Kış aylarında (Aralık–Şubat; güney yarıkürede Haziran–Ağustos) gündüz haritası Kış olur.';

  @override
  String get snowfall => 'Kar yağışı';

  @override
  String get snowfallDesc =>
      'Harita Kış temasındayken üstünde hafif kar. Animasyonlar kapalıysa çizilmez; biraz daha pil harcar.';

  @override
  String get pokeTitle => 'Hızlı tepki';

  @override
  String get pokeWave => 'El salla';

  @override
  String get pokeHeart => 'Kalp';

  @override
  String get pokeLaugh => 'Kahkaha';

  @override
  String get pokeFire => 'Ateş';

  @override
  String get pokeHug => 'Sarıl';

  @override
  String pokeSend(String what) {
    return 'Gönder: $what';
  }

  @override
  String pokeSent(String emoji, String name) {
    return '$emoji gönderildi ✓ $name uygulamada görecek.';
  }

  @override
  String get pokeWait => 'Az önce gönderdin. Birkaç saniye bekle.';

  @override
  String get pokeFailed => 'Gönderilemedi. Bağlantını kontrol et.';

  @override
  String pokeFromOne(String emoji, String name) {
    return '$emoji $name sana tepki gönderdi';
  }

  @override
  String pokeFromMany(String list) {
    return 'Tepkiler: $list';
  }

  @override
  String get historyTitle => 'Bugün';

  @override
  String get historyEntryDesc =>
      'Rotan ve durakların yalnız bu telefonda, 7 gün';

  @override
  String get historyInfo =>
      'Açarsan rotan ve durduğun yerler yalnız bu telefonda tutulur. Sunucuya gönderilmez, arkadaşlarına gösterilmez. 7 günden eski günler kendiliğinden silinir.';

  @override
  String get historyKeep => 'Günün rotasını tut';

  @override
  String get historyKeepDesc => 'Yalnız bu telefonda';

  @override
  String get historyPausedGhost => 'Hayalet mod açıkken kaydedilmez';

  @override
  String get historyToday => 'Bugün';

  @override
  String get historyYesterday => 'Dün';

  @override
  String get historyEmpty =>
      'Bu gün için henüz kayıt yok. Gezdikçe rotan burada görünür.';

  @override
  String historySummary(String distance, int stops) {
    String _temp0 = intl.Intl.pluralLogic(
      stops,
      locale: localeName,
      other: '$stops durak',
      zero: 'durak yok',
    );
    return '$distance · $_temp0';
  }

  @override
  String get historyStop => 'Durak';

  @override
  String historyStopTime(String from, String to, String duration) {
    return '$from–$to · $duration';
  }

  @override
  String historyRouteLabel(String summary) {
    return 'Rota çizimi: $summary';
  }

  @override
  String get historyClear => 'Geçmişi sil';

  @override
  String get historyClearTitle => 'Geçmiş silinsin mi?';

  @override
  String get historyClearBody =>
      'Bu telefonda tutulan bütün rotalar silinir. Geri alınamaz.';

  @override
  String get historyOffTitle => 'Günün rotası kapatılsın mı?';

  @override
  String get historyOffBody =>
      'Kayıt durur ve bu telefonda tutulan rotalar silinir.';

  @override
  String get historyOff => 'Kapat';

  @override
  String get historyDeleted => 'Geçmiş silindi';

  @override
  String batteryLevel(String charging, String level) {
    String _temp0 = intl.Intl.selectLogic(charging, {
      'yes': '⚡ %$level · şarjda',
      'other': '🔋 %$level',
    });
    return '$_temp0';
  }

  @override
  String get shareBattery => 'Pil durumumu paylaş';

  @override
  String get shareBatteryDesc =>
      'Konumunu tam görenler görür, %5\'e yuvarlanır';

  @override
  String voiceInMeters(String meters, String instruction) {
    return '$meters metre sonra, $instruction';
  }

  @override
  String voiceInKm(String km, String instruction) {
    return '$km kilometre sonra, $instruction';
  }

  @override
  String get voiceArrived => 'Vardın.';

  @override
  String get voiceRerouted => 'Rota yeniden hesaplandı.';

  @override
  String get navVoiceOn => 'Sesli yönlendirme: açık';

  @override
  String get navVoiceOff => 'Sesli yönlendirme: kapalı';

  @override
  String clusterTitle(int count) {
    return 'Burada $count arkadaş';
  }

  @override
  String get clusterHint => 'Haritada ayrılamayacak kadar yakınlar.';

  @override
  String get circles => 'Çemberlerim';

  @override
  String get circlesDesc => 'Aile, okul… Haritayı süz, paylaşımı toplu aç/kapa';

  @override
  String get circlesInfo =>
      'Çemberler yalnız bu telefonda. Arkadaşların hangi çemberde olduklarını görmez. Arkadaş listesinde bir çember seçersen haritada yalnız onlar görünür.';

  @override
  String get circlesEmpty =>
      'Henüz çember yok. Örneğin “Aile” diye bir tane oluştur.';

  @override
  String get circleNew => 'Yeni çember';

  @override
  String get circleName => 'Ad';

  @override
  String get circleNameHint => 'Aile, Okul, Takım…';

  @override
  String get circleIcon => 'Simge';

  @override
  String get circleLimit => 'En çok 10 çember olabilir.';

  @override
  String circleMembers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kişi',
      zero: 'Henüz kimse yok',
    );
    return '$_temp0';
  }

  @override
  String get circleWho => 'Bu çemberde kimler var?';

  @override
  String get circleShare => 'Konumumu bu çemberle paylaş';

  @override
  String circleShareState(int on, int total) {
    return '$total kişiden $on kişi seni görüyor';
  }

  @override
  String get circleShareGhost => 'Hayalet mod açık: şu an kimse seni görmüyor.';

  @override
  String get circleRename => 'Adı düzenle';

  @override
  String get circleDelete => 'Çemberi sil';

  @override
  String circleDeleteConfirm(String name) {
    return '“$name” silinsin mi? Arkadaşların ve paylaşım ayarların olduğu gibi kalır.';
  }

  @override
  String get circleAll => 'Herkes';

  @override
  String get circleEdit => 'Çemberleri düzenle';

  @override
  String circleOnMapPill(String name) {
    return 'Haritada yalnız $name';
  }

  @override
  String get circleNoFriends =>
      'Önce arkadaş ekle; sonra onları çemberlere koyabilirsin.';

  @override
  String get chatSendLocation => 'Konumumu gönder';

  @override
  String get chatLocationConfirm =>
      'Tam konumun bu buluşmadaki herkese gönderilsin mi? Buluşmayla birlikte silinir.';

  @override
  String get chatLocationSend => 'Gönder';

  @override
  String get chatLocationText => '📍 Konumum';

  @override
  String get chatLocationUnknown => 'Konumun henüz bilinmiyor.';

  @override
  String get chatLocationGhost =>
      'Hayalet mod açık: konum göndermek için kapat.';

  @override
  String get actionFailed => 'Yapılamadı. Bağlantını kontrol edip tekrar dene.';

  @override
  String get alertRequestTitle => 'Arkadaşlık isteği';

  @override
  String alertRequestBody(String name) {
    return '$name seni arkadaş olarak eklemek istiyor';
  }

  @override
  String get alertInviteTitle => 'Buluşma daveti';

  @override
  String alertInviteBody(String name, String title) {
    return '$name seni çağırıyor: $title';
  }

  @override
  String get alertMessageBody => 'Sana mesaj yazdı';

  @override
  String alertPokeBody(String emoji) {
    return 'Sana $emoji gönderdi';
  }

  @override
  String get alertComingBody => 'Geliyor 👋';

  @override
  String get alertMeTooBody => 'Durumuna \"Ben de\" dedi';

  @override
  String get settingsEventAlerts => 'Bildirimler';

  @override
  String get settingsEventAlertsSub =>
      'Uygulama arka plandayken istek, davet, mesaj ve dürt';

  @override
  String get offlineMapsTitle => 'Çevrimdışı harita';

  @override
  String get offlineMapsEntryDesc => 'İnternet yokken de harita görünsün';

  @override
  String get offlineMapsIntro =>
      'Bulunduğun bölgenin haritasını telefona indir: internet yokken (metroda, yurt dışında) harita yine görünür. Arkadaşlarının konumu ve yol tarifi için internet gerekir.';

  @override
  String get offlineDownloadHere => 'Bulunduğum bölgeyi indir';

  @override
  String offlineDownloadSize(int mb) {
    return 'Yaklaşık 20 × 20 km · ~$mb MB · Wi-Fi önerilir';
  }

  @override
  String offlineDownloading(int percent) {
    return 'İndiriliyor… %$percent';
  }

  @override
  String get offlineDownloadMap => 'Haritada baktığım bölgeyi indir';

  @override
  String get offlineAreaMapName => 'Haritada seçilen bölge';

  @override
  String get offlineAreaName => 'Konumumun çevresi';

  @override
  String get offlineDone =>
      'Bölge indirildi: burada harita internetsiz de görünür.';

  @override
  String get offlineNone => 'Henüz indirilmiş bölge yok.';

  @override
  String get offlineIncomplete => 'yarım kaldı';

  @override
  String get offlineDeleteTitle => 'Bölge silinsin mi?';

  @override
  String get offlineDeleteBody =>
      'Bu bölgenin haritası telefondan silinir. İnternet varken harita her zamanki gibi görünür.';

  @override
  String get offlineDelete => 'Sil';

  @override
  String offlineAreaSize(String mb) {
    return '$mb MB';
  }

  @override
  String alertArrivedBody(String title) {
    return 'Buluşma noktasına vardı: $title';
  }

  @override
  String get alertFriendTitle => 'Yeni arkadaş';

  @override
  String alertFriendBody(String name) {
    return '$name isteğini kabul etti';
  }

  @override
  String appVersion(String version) {
    return 'Sürüm $version';
  }

  @override
  String get meetupWhen => 'Ne zaman?';

  @override
  String get meetupWhenNow => 'Şimdi';

  @override
  String get meetupWhenPick => 'Saat seç';

  @override
  String meetupStartsLabel(String when) {
    return 'Başlangıç: $when';
  }

  @override
  String whenToday(String time) {
    return 'bugün $time';
  }

  @override
  String whenTomorrow(String time) {
    return 'yarın $time';
  }

  @override
  String whenOn(String date, String time) {
    return '$date $time';
  }

  @override
  String get meetupDurationFromStart => 'Süre başlangıçtan sayılır.';

  @override
  String alertStartsSoonBody(String time) {
    return 'Başlangıç $time · yola çıkma vakti';
  }

  @override
  String get whatsNewTitle => 'Yenilikler';

  @override
  String get whatsNewOk => 'Harika';

  @override
  String get whatsNewEntry => 'Yenilikler';

  @override
  String get whatsNewEntryDesc => 'Son sürümlerde neler geldi';

  @override
  String get whatsNewScheduledTitle => 'İleri saatli buluşma';

  @override
  String get whatsNewScheduledBody =>
      'Buluşmayı akşam 19:00 için kur; başlamadan 15 dk önce hatırlatılırsın.';

  @override
  String get whatsNewShortcutsTitle => 'Simge kısayolları';

  @override
  String get whatsNewShortcutsBody =>
      'Arkada simgesine uzun bas: hayalet mod, buluşmalar, arkadaşlar.';

  @override
  String get whatsNewOfflineTitle => 'Çevrimdışı harita';

  @override
  String get whatsNewOfflineBody =>
      'Bulunduğun ya da gideceğin bölgeyi indir; internet yokken de harita görünür.';

  @override
  String get whatsNewAlertsTitle => 'Bildirimler';

  @override
  String get whatsNewAlertsBody =>
      'Uygulama arka plandayken istek, davet, mesaj ve dürt telefona düşer.';

  @override
  String get whatsNewNavTitle => 'Canlı yol tarifi';

  @override
  String get whatsNewNavBody =>
      'Başlat\'a bas: kamera seni izler, dönüşleri sesli söyler.';

  @override
  String get meetupShare => 'Paylaş';

  @override
  String meetupShareText(String title) {
    return 'Buluşalım: $title';
  }
}
