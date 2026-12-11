import 'dart:io';

import 'package:arkada_takip/core/backend/app_check_setup.dart';
import 'package:arkada_takip/core/config/app_config.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter_test/flutter_test.dart';

/// D75: Firebase App Check: hangi sağlayıcı, ne zaman, nerede.
void main() {
  group('sağlayıcı seçimi', () {
    AppCheckProviderKind choose(String setting, {bool debug = false, bool ios = false}) =>
        chooseAppCheckProvider(setting: setting, debugBuild: debug, ios: ios);

    test('auto: mağaza derlemesinde Android Play Integrity, iOS DeviceCheck', () {
      expect(choose('auto'), AppCheckProviderKind.playIntegrity);
      expect(choose('auto', ios: true), AppCheckProviderKind.deviceCheck);
    });

    test('auto: hata ayıklama derlemesi debug sağlayıcı kullanır (Play\'den gelmez)', () {
      expect(choose('auto', debug: true), AppCheckProviderKind.debug);
      expect(choose('auto', debug: true, ios: true), AppCheckProviderKind.debug);
    });

    test('debug: sürüm derlemesinde de debug sağlayıcı (Play dışı dağıtım için)', () {
      expect(choose('debug'), AppCheckProviderKind.debug);
      expect(choose(' DEBUG ', ios: true), AppCheckProviderKind.debug);
    });

    test('off: hiç başlatılmaz', () {
      expect(choose('off'), AppCheckProviderKind.none);
      expect(choose('OFF', debug: true), AppCheckProviderKind.none);
      expect(choose('none'), AppCheckProviderKind.none);
    });

    test('tanınmayan ya da boş değer auto sayılır (korumasız kalmaz)', () {
      expect(choose(''), AppCheckProviderKind.playIntegrity);
      expect(choose('evet', ios: true), AppCheckProviderKind.deviceCheck);
    });
  });

  group('başlatma', () {
    test('seçilen sağlayıcılar Firebase\'e geçer', () async {
      final calls = <(AndroidAppCheckProvider, AppleAppCheckProvider)>[];
      Future<void> fake({
        required AndroidAppCheckProvider android,
        required AppleAppCheckProvider apple,
      }) async =>
          calls.add((android, apple));

      expect(
        await activateAppCheck(setting: 'auto', ios: false, debugBuild: false, activate: fake),
        AppCheckProviderKind.playIntegrity,
      );
      expect(calls.single.$1, isA<AndroidPlayIntegrityProvider>());
      expect(calls.single.$2, isA<AppleDeviceCheckProvider>());

      calls.clear();
      await activateAppCheck(setting: 'auto', ios: true, debugBuild: true, activate: fake);
      expect(calls.single.$1, isA<AndroidDebugProvider>());
      expect(calls.single.$2, isA<AppleDebugProvider>());
    });

    test('off iken Firebase\'e hiç gidilmez', () async {
      var called = false;
      final kind = await activateAppCheck(
        setting: 'off',
        ios: false,
        debugBuild: false,
        activate: ({required android, required apple}) async => called = true,
      );
      expect(kind, AppCheckProviderKind.none);
      expect(called, isFalse);
    });

    test('başlatma hatası uygulamayı durdurmaz', () async {
      final kind = await activateAppCheck(
        setting: 'auto',
        ios: false,
        debugBuild: false,
        activate: ({required android, required apple}) async =>
            throw Exception('play integrity yok'),
      );
      expect(kind, AppCheckProviderKind.playIntegrity);
    });
  });

  group('yapılandırma', () {
    test('APP_CHECK varsayılanı auto; arka uç değişince korunur', () {
      final config = AppConfig.fromEnvironment();
      expect(config.appCheck, 'auto');
      const custom = AppConfig(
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
        appCheck: 'debug',
      );
      expect(custom.withBackend(BackendMode.firebase).appCheck, 'debug');
    });

    test('yalnız gerçek Firebase\'de, initializeApp\'ten hemen sonra başlatılır', () {
      final src = File('lib/core/backend/backend.dart').readAsStringSync();
      final emulator = _between(src, 'static Future<Backend> _initEmulator', 'static Future<Backend> initFirebase');
      expect(emulator, isNot(contains('activateAppCheck')));
      final firebase = src.substring(src.indexOf('static Future<Backend> initFirebase'));
      final init = firebase.indexOf('Firebase.initializeApp(');
      final check = firebase.indexOf('await activateAppCheck(setting: config.appCheck');
      final ready = firebase.indexOf('return Backend(');
      expect(init, greaterThan(0));
      expect(check, greaterThan(init));
      expect(ready, greaterThan(check), reason: 'Firestore/Auth kullanılmadan önce');
    });

    test('App Check paketi yalnız app_check_setup.dart içinde', () {
      final users = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .where((f) => f.readAsStringSync().contains('package:firebase_app_check/'))
          .map((f) => f.path.replaceAll(r'\', '/'))
          .toList();
      expect(users, ['lib/core/backend/app_check_setup.dart']);
    });
  });
}

String _between(String s, String start, String end) {
  final a = s.indexOf(start);
  final b = s.indexOf(end, a);
  expect(a, greaterThanOrEqualTo(0));
  expect(b, greaterThan(a));
  return s.substring(a, b);
}
