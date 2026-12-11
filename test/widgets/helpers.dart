import 'dart:async';
import 'dart:io';

import 'package:arkada_takip/app.dart';
import 'package:arkada_takip/core/auth/mock_auth_service.dart';
import 'package:arkada_takip/core/backend/backend.dart';
import 'package:arkada_takip/core/config/app_config.dart';
import 'package:arkada_takip/demo/demo_world.dart';
import 'package:arkada_takip/features/auth/sign_in_flow.dart';
import 'package:arkada_takip/demo/seed_data.dart';
import 'package:arkada_takip/l10n/gen/app_localizations.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';

class TestEnv {
  TestEnv(this.backend, this.prefs, this.auth, this.db);

  final Backend backend;
  final SharedPreferences prefs;
  final MockAuthService auth;
  final FakeFirebaseFirestore db;

  /// Uygulamaya "gelen" bağlantılar (e-postadaki bağlantıya dokunmak gibi).
  final links = FakeLinkSource();

  static Future<TestEnv> create({String locale = 'en'}) async {
    SharedPreferences.setMockInitialValues({'locale': locale});
    final prefs = await SharedPreferences.getInstance();
    final seed = SeedData.parse(File('assets/seed/seed_data.json').readAsStringSync());
    final db = FakeFirebaseFirestore();
    final auth = MockAuthService();
    // Zamanlayıcı başlatılmaz (testlerde bekleyen timer kalmasın).
    final world = DemoWorld(db, seed)..registerAccounts(auth);
    await world.writeSeed();
    const config = AppConfig(
      backend: BackendMode.mock,
      emulatorHost: '',
      orsApiKey: '',
      osrmBaseUrl: '',
      routingProvider: 'ors',
      tileSource: '',
      firebaseApiKey: '',
      firebaseProjectId: '',
      firebaseMessagingSenderId: '',
      firebaseAndroidAppId: '',
      firebaseIosAppId: '',
      firebaseIosBundleId: '',
      firebaseAuthDomain: '',
      // Ağsız, belirlenimci yer araması.
      placeSearch: 'demo',
    );
    final backend = Backend(config: config, db: db, auth: auth, seed: seed);
    return TestEnv(backend, prefs, auth, db);
  }

  Widget wrap(
    Widget child, {
    String locale = 'en',
    List<Override> overrides = const [],
    ThemeData Function(ThemeData)? theme,
  }) =>
      ProviderScope(
        overrides: [
          backendProvider.overrideWithValue(backend),
          sharedPrefsProvider.overrideWithValue(prefs),
          linkSourceProvider.overrideWithValue(links),
          ...overrides,
        ],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            // Telefonda olmayan "DEBUG" şeridi ekran görüntülerine girmesin.
            debugShowCheckedModeBanner: false,
            theme: theme == null ? buildTheme() : theme(buildTheme()),
            locale: Locale(prefs.getString('locale') ?? locale),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: child,
          ),
        ),
      );
}

/// Şifresiz kayıt/giriş (D47): e-posta bağlantısıyla yeni ya da var olan hesap.
Future<void> signInByLink(MockAuthService auth, String email) async {
  await auth.sendSignInLink(email);
  await auth.signInWithLink(email, (await auth.demoInbox(email))!);
}

class FakeLinkSource implements LinkSource {
  FakeLinkSource({this.initialLink});

  Uri? initialLink;
  final _c = StreamController<Uri>.broadcast();

  void open(String link) => _c.add(Uri.parse(link));

  @override
  Future<Uri?> initial() async => initialLink;

  @override
  Stream<Uri> get links => _c.stream;
}
