/// Uygulama yapılandırması.
///
/// Değerler derleme zamanında `--dart-define-from-file=.env` ile verilir.
/// Hiçbiri zorunlu değildir; boş bırakılırsa güvenli varsayılanlar kullanılır
/// (mock arka uç, düz çizgi rota fallback'i).
library;

enum BackendMode {
  /// Uygulama içi sahte Firebase (fake_cloud_firestore + firebase_auth_mocks).
  mock,

  /// Firebase Emulator Suite (Auth + Firestore).
  emulator,

  /// Gerçek Firebase projesi.
  firebase;

  static BackendMode parse(String raw) => switch (raw.trim().toLowerCase()) {
        'emulator' => BackendMode.emulator,
        'firebase' || 'prod' || 'production' => BackendMode.firebase,
        _ => BackendMode.mock,
      };
}

class AppConfig {
  const AppConfig({
    required this.backend,
    required this.emulatorHost,
    required this.orsApiKey,
    required this.osrmBaseUrl,
    required this.routingProvider,
    required this.tileSource,
    required this.firebaseApiKey,
    required this.firebaseProjectId,
    required this.firebaseMessagingSenderId,
    required this.firebaseAndroidAppId,
    required this.firebaseIosAppId,
    required this.firebaseIosBundleId,
    required this.firebaseAuthDomain,
    this.privacyContact = '',
    this.placeSearch = 'photon',
    this.appCheck = 'auto',
  });

  factory AppConfig.fromEnvironment() => AppConfig(
        backend: BackendMode.parse(
          const String.fromEnvironment('BACKEND', defaultValue: 'mock'),
        ),
        emulatorHost: const String.fromEnvironment('EMULATOR_HOST'),
        orsApiKey: const String.fromEnvironment('ORS_API_KEY'),
        osrmBaseUrl: const String.fromEnvironment('OSRM_BASE_URL'),
        routingProvider: const String.fromEnvironment(
          'ROUTING_PROVIDER',
          defaultValue: 'ors',
        ),
        tileSource: const String.fromEnvironment('TILE_SOURCE'),
        firebaseApiKey: const String.fromEnvironment('FIREBASE_API_KEY'),
        firebaseProjectId: const String.fromEnvironment('FIREBASE_PROJECT_ID'),
        firebaseMessagingSenderId:
            const String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID'),
        firebaseAndroidAppId:
            const String.fromEnvironment('FIREBASE_ANDROID_APP_ID'),
        firebaseIosAppId: const String.fromEnvironment('FIREBASE_IOS_APP_ID'),
        firebaseIosBundleId: const String.fromEnvironment(
          'FIREBASE_IOS_BUNDLE_ID',
          defaultValue: 'com.arkadatakip.app',
        ),
        firebaseAuthDomain: const String.fromEnvironment('FIREBASE_AUTH_DOMAIN'),
        privacyContact: const String.fromEnvironment('PRIVACY_CONTACT'),
        placeSearch: const String.fromEnvironment(
          'PLACE_SEARCH',
          defaultValue: 'photon',
        ),
        appCheck: const String.fromEnvironment(
          'APP_CHECK',
          defaultValue: 'auto',
        ),
      );

  final BackendMode backend;

  /// Emulator modu için ana makine. Boşsa Android'de 10.0.2.2, iOS'ta localhost.
  /// Gerçek telefondan bağlanırken bilgisayarın yerel ağ IP'si (ör. 192.168.1.20).
  final String emulatorHost;

  /// OpenRouteService anahtarı. Boşsa düz çizgi fallback'i kullanılır.
  final String orsApiKey;

  /// Kendi OSRM sunucun (ör. https://osrm.example.com). ROUTING_PROVIDER=osrm ile.
  final String osrmBaseUrl;

  /// `ors` | `osrm` | `straight`
  final String routingProvider;

  /// Boş: OpenFreeMap. `pmtiles://file:///...` veya başka bir TileJSON URL'si.
  final String tileSource;

  final String firebaseApiKey;
  final String firebaseProjectId;
  final String firebaseMessagingSenderId;
  final String firebaseAndroidAppId;
  final String firebaseIosAppId;
  final String firebaseIosBundleId;
  final String firebaseAuthDomain;

  /// Gizlilik politikasındaki iletişim adresi (KVKK başvuruları için), ör. bir
  /// e-posta. Boşsa politika mağaza sayfasındaki geliştirici adresini gösterir.
  final String privacyContact;

  /// Yer arama: `photon` (varsayılan; ORS anahtarı varsa onunla yedekli) |
  /// `ors` | `demo` (çevrimdışı, uçtan uca testler için).
  final String placeSearch;

  /// Firebase App Check (yalnız `BACKEND=firebase`, D75):
  /// `auto` (varsayılan: Android'de Play Integrity, iOS'ta DeviceCheck; hata
  /// ayıklama derlemesinde debug sağlayıcı) | `debug` (her derlemede debug
  /// sağlayıcı: Play'den yüklenmemiş gerçek Firebase derlemesi için) | `off`.
  final String appCheck;

  /// Aynı ayarlar, farklı arka uçla. Mağaza giriş noktası `BACKEND` ne olursa
  /// olsun gerçek Firebase'i zorlar (D61).
  AppConfig withBackend(BackendMode mode) => AppConfig(
        backend: mode,
        emulatorHost: emulatorHost,
        orsApiKey: orsApiKey,
        osrmBaseUrl: osrmBaseUrl,
        routingProvider: routingProvider,
        tileSource: tileSource,
        firebaseApiKey: firebaseApiKey,
        firebaseProjectId: firebaseProjectId,
        firebaseMessagingSenderId: firebaseMessagingSenderId,
        firebaseAndroidAppId: firebaseAndroidAppId,
        firebaseIosAppId: firebaseIosAppId,
        firebaseIosBundleId: firebaseIosBundleId,
        firebaseAuthDomain: firebaseAuthDomain,
        privacyContact: privacyContact,
        placeSearch: placeSearch,
        appCheck: appCheck,
      );

  bool get hasOrsKey => orsApiKey.trim().isNotEmpty;

  bool get isDemoBackend => backend != BackendMode.firebase;
}
