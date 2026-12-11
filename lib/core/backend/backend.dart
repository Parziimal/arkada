import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../demo/seed_data.dart';
import '../auth/auth_service.dart';
import '../auth/firebase_auth_service.dart';
import '../config/app_config.dart';
import '../geo/geo.dart';
import 'app_check_setup.dart';

/// Demo modunda sahte arkadaşları yöneten dünya (`lib/demo/demo_world.dart`).
/// Burada yalnız arayüzü var: üretim derlemesi demo koduna bağımlı olmasın
/// (D61).
abstract interface class DemoSimulation {
  /// Gerçek konum demo merkezinden çok uzaksa sahte arkadaşları yanıma taşır.
  Future<void> recenterIfFar(GeoPoint me);
}

/// Mock arka ucu kuran işlev (`lib/demo/demo_backend.dart`). Yalnız demo giriş
/// noktası verir.
typedef DemoBackendFactory = Future<Backend> Function(AppConfig config);

/// Seçilen arka uca göre hazırlanmış servisler.
class Backend {
  Backend({
    required this.config,
    required this.db,
    required this.auth,
    this.demoWorld,
    this.seed,
  });

  final AppConfig config;
  final FirebaseFirestore db;
  final AuthService auth;

  /// Sadece mock modunda: hareket eden sahte arkadaşlar.
  final DemoSimulation? demoWorld;

  /// mock ve emulator modunda giriş ekranında demo hesaplarını göstermek için.
  final SeedData? seed;

  BackendMode get mode => config.backend;

  static Future<SeedData> loadSeed() async =>
      SeedData.parse(await rootBundle.loadString('assets/seed/seed_data.json'));

  /// Geliştirme/demo giriş noktası için: `BACKEND`'e göre. Mock modu yalnız
  /// [demo] verilirse kurulabilir.
  static Future<Backend> init(AppConfig config, {DemoBackendFactory? demo}) async {
    switch (config.backend) {
      case BackendMode.mock:
        if (demo == null) {
          throw StateError('Bu derlemede demo (mock) arka ucu yok; BACKEND=firebase kullanın.');
        }
        return demo(config);
      case BackendMode.emulator:
        return _initEmulator(config);
      case BackendMode.firebase:
        return initFirebase(config);
    }
  }

  /// Emulator için sahte (demo-) proje ayarları. Gerçek anahtar değildir.
  static FirebaseOptions get _demoOptions {
    final ios = !kIsWeb && Platform.isIOS;
    return FirebaseOptions(
      apiKey: 'demo-api-key',
      appId: ios
          ? '1:000000000000:ios:0000000000000000'
          : '1:000000000000:android:0000000000000000',
      messagingSenderId: '000000000000',
      projectId: 'demo-arkada',
      iosBundleId: ios ? 'com.arkadatakip.app' : null,
    );
  }

  static Future<Backend> _initEmulator(AppConfig config) async {
    await Firebase.initializeApp(options: _demoOptions);
    final host = config.emulatorHost.isNotEmpty
        ? config.emulatorHost
        : (!kIsWeb && Platform.isAndroid ? '10.0.2.2' : 'localhost');
    final db = FirebaseFirestore.instance;
    db.useFirestoreEmulator(host, 8080);
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    return Backend(
      config: config,
      db: db,
      auth: FirebaseAuthService(
        FirebaseAuth.instance,
        isEmulator: true,
        emulatorHost: host,
        projectId: _demoOptions.projectId,
      ),
      seed: await loadSeed(),
    );
  }

  /// Gerçek Firebase. Mağaza giriş noktası (`main_prod.dart`) yalnız bunu
  /// kullanır.
  static Future<Backend> initFirebase(AppConfig config) async {
    config = config.withBackend(BackendMode.firebase);
    if (config.firebaseApiKey.isEmpty || config.firebaseProjectId.isEmpty) {
      throw StateError(
        'BACKEND=firebase ama FIREBASE_API_KEY / FIREBASE_PROJECT_ID boş. '
        'README > "Gerçek Firebase" bölümüne bakın.',
      );
    }
    final isIos = !kIsWeb && Platform.isIOS;
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: config.firebaseApiKey,
        appId: isIos ? config.firebaseIosAppId : config.firebaseAndroidAppId,
        messagingSenderId: config.firebaseMessagingSenderId,
        projectId: config.firebaseProjectId,
        authDomain:
            config.firebaseAuthDomain.isEmpty ? null : config.firebaseAuthDomain,
        storageBucket: '${config.firebaseProjectId}.appspot.com',
        iosBundleId: isIos ? config.firebaseIosBundleId : null,
      ),
    );
    // App Check, Firestore ve Auth ilk isteği atmadan önce (D75).
    await activateAppCheck(setting: config.appCheck, ios: isIos);
    return Backend(
      config: config,
      db: FirebaseFirestore.instance,
      auth: FirebaseAuthService(
        FirebaseAuth.instance,
        projectId: config.firebaseProjectId,
        authDomain: config.firebaseAuthDomain,
        iosBundleId: config.firebaseIosBundleId,
      ),
    );
  }
}
