import 'dart:io';

import 'package:arkada_takip/core/backend/backend.dart';
import 'package:arkada_takip/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// D61: mağaza giriş noktasından (`lib/main_prod.dart`) erişilen kod demo
/// koduna bağımlı olmamalı. Dart derleyicisi erişilemeyen kodu atar; bu test
/// "erişilemez" olduğunu içe aktarma zincirinden denetler.
///
/// Dönen küme: `lib/...` yolları ve `package:x` adları.
Set<String> reachableFrom(String entry) {
  final seen = <String>{};
  final todo = [entry];
  final directive = RegExp(
    r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]([^;]*);''',
    multiLine: true,
  );
  final conditional = RegExp(r'''if\s*\([^)]*\)\s*['"]([^'"]+)['"]''');
  while (todo.isNotEmpty) {
    final file = todo.removeLast();
    if (!seen.add(file)) continue;
    final source = File(file).readAsStringSync();
    for (final m in directive.allMatches(source)) {
      final targets = [m.group(1)!, for (final c in conditional.allMatches(m.group(2)!)) c.group(1)!];
      for (final t in targets) {
        if (t.startsWith('dart:')) continue;
        if (t.startsWith('package:arkada_takip/')) {
          todo.add('lib/${t.substring('package:arkada_takip/'.length)}');
        } else if (t.startsWith('package:')) {
          seen.add(t.substring(0, t.indexOf('/')));
        } else {
          todo.add(File(file).parent.uri.resolve(t).toFilePath());
        }
      }
    }
  }
  return {for (final s in seen) s.startsWith('/') ? s.substring(Directory.current.path.length + 1) : s};
}

void main() {
  const forbidden = {
    'package:fake_cloud_firestore',
    'lib/demo/demo_backend.dart',
    'lib/demo/demo_world.dart',
    'lib/core/auth/mock_auth_service.dart',
  };

  test('mağaza giriş noktası demo kodunu içermez', () {
    final prod = reachableFrom('lib/main_prod.dart');
    expect(prod, contains('lib/app.dart'), reason: 'tarayıcı çalışıyor mu');
    expect(prod, contains('package:cloud_firestore'));
    expect(prod.intersection(forbidden), isEmpty);
  });

  test('demo giriş noktası demo arka ucunu içerir (tarayıcının sağlaması)', () {
    final dev = reachableFrom('lib/main.dart');
    expect(dev, containsAll(forbidden));
  });

  test('mağaza giriş noktası BACKEND ne olursa olsun yalnız Firebase kurar', () {
    final source = File('lib/main_prod.dart').readAsStringSync();
    expect(source, contains('Backend.initFirebase'));
    expect(source, isNot(contains('Backend.init(')));
  });

  const mock = AppConfig(
    backend: BackendMode.mock,
    emulatorHost: '',
    orsApiKey: 'k',
    osrmBaseUrl: '',
    routingProvider: 'ors',
    tileSource: '',
    firebaseApiKey: 'a',
    firebaseProjectId: 'p',
    firebaseMessagingSenderId: 's',
    firebaseAndroidAppId: 'and',
    firebaseIosAppId: 'ios',
    firebaseIosBundleId: 'b',
    firebaseAuthDomain: 'd',
    privacyContact: 'c',
    placeSearch: 'photon',
  );

  test('demo arka ucu verilmeyen derlemede mock modu açılmaz (açılış hatası)', () {
    expect(() => Backend.init(mock), throwsStateError);
  });

  test('withBackend yalnız arka ucu değiştirir', () {
    final prod = mock.withBackend(BackendMode.firebase);
    expect(prod.backend, BackendMode.firebase);
    expect(prod.isDemoBackend, isFalse);
    expect(
      [prod.orsApiKey, prod.firebaseApiKey, prod.firebaseProjectId, prod.firebaseAndroidAppId,
        prod.firebaseIosAppId, prod.firebaseIosBundleId, prod.firebaseAuthDomain,
        prod.firebaseMessagingSenderId, prod.privacyContact, prod.placeSearch, prod.routingProvider],
      ['k', 'a', 'p', 'and', 'ios', 'b', 'd', 's', 'c', 'photon', 'ors'],
    );
  });
}
