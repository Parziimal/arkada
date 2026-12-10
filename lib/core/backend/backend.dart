import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../demo/demo_world.dart';
import '../../demo/seed_data.dart';
import '../auth/auth_service.dart';
import '../auth/firebase_auth_service.dart';
import '../auth/mock_auth_service.dart';
import '../config/app_config.dart';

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
  final DemoWorld? demoWorld;

  /// mock ve emulator modunda giriş ekranında demo hesaplarını göstermek için.
  final SeedData? seed;

  BackendMode get mode => config.backend;

  static Future<SeedData> loadSeed() async =>
      SeedData.parse(await rootBundle.loadString('assets/seed/seed_data.json'));

  static Future<Backend> init(AppConfig config) async {
    switch (config.backend) {
      case BackendMode.mock:
        return _initMock(config);
      case BackendMode.emulator:
        return _initEmulator(config);
      case BackendMode.firebase:
        return _initFirebase(config);
    }
  }

  static Future<Backend> _initMock(AppConfig config) async {
    final seed = await loadSeed();
    final db = FakeFirebaseFirestore();
    final auth = MockAuthService();
    final world = DemoWorld(db, seed);
    world.registerAccounts(auth);
    await world.writeSeed();
    world.start();
    return Backend(config: config, db: db, auth: auth, demoWorld: world, seed: seed);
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

  static Future<Backend> _initFirebase(AppConfig config) async {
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
