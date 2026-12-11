import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// D73: Crashlytics hiçbir derlemede kendiliğinden göndermez; uygulama rıza
/// ve Ayarlar'a göre açar. Demo, emulator ve E2E çalıştırmaları bu yüzden
/// hiç rapor göndermez.
void main() {
  test('Android: toplama varsayılan kapalı', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(
      manifest,
      matches(RegExp(
        r'android:name="firebase_crashlytics_collection_enabled"\s*android:value="false"',
      )),
    );
  });

  test('iOS: toplama varsayılan kapalı', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist, matches(RegExp(r'<key>FirebaseCrashlyticsCollectionEnabled</key>\s*<false/>')));
  });

  test('Crashlytics yalnız tek dosyada; kimlik, özel anahtar, günlük satırı yazılmaz', () {
    final users = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => f.readAsStringSync().contains('package:firebase_crashlytics/'))
        .map((f) => f.path.replaceAll(r'\\', '/'))
        .toList();
    expect(users, ['lib/core/monitoring/firebase_crash_reporter.dart']);
    final reporter = File(users.single).readAsStringSync();
    for (final call in ['setUserIdentifier', 'setCustomKey', '.log(']) {
      expect(reporter, isNot(contains(call)), reason: call);
    }
  });
}
