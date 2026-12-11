import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// D72: App Store gizlilik bildirimi (`PrivacyInfo.xcprivacy`) uygulamaya
/// paketleniyor mu, Play "Veri güvenliği" beyanıyla aynı türleri söylüyor mu.
/// (iOS derlemesi yalnız CI'da macOS'ta yapılabildiği için burada metinden
/// denetlenir.)
void main() {
  final manifest = File('ios/Runner/PrivacyInfo.xcprivacy').readAsStringSync();
  final project = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();

  test('Runner hedefinin kaynaklarında', () {
    final resources = RegExp(
      r'isa = PBXResourcesBuildPhase;\s*buildActionMask = \d+;\s*files = \(([^)]*)\)',
    ).allMatches(project).map((m) => m.group(1)!).join();
    expect(resources, contains('PrivacyInfo.xcprivacy in Resources'));
    expect(project, contains('path = PrivacyInfo.xcprivacy;'));
  });

  test('izleme yok; UserDefaults gerekçesi CA92.1', () {
    expect(manifest, matches(RegExp(r'<key>NSPrivacyTracking</key>\s*<false/>')));
    expect(manifest, contains('NSPrivacyAccessedAPICategoryUserDefaults'));
    expect(manifest, contains('<string>CA92.1</string>'));
  });

  test('toplanan veri türleri Play beyanıyla aynı; hepsi uygulama işlevi için, izleme yok', () {
    final types = RegExp(r'<string>(NSPrivacyCollectedDataType\w+)</string>')
        .allMatches(manifest)
        .map((m) => m.group(1)!)
        .where((t) => !t.startsWith('NSPrivacyCollectedDataTypePurpose'))
        .toSet();
    expect(types, {
      'NSPrivacyCollectedDataTypePreciseLocation',
      'NSPrivacyCollectedDataTypeCoarseLocation',
      'NSPrivacyCollectedDataTypeName',
      'NSPrivacyCollectedDataTypeEmailAddress',
      'NSPrivacyCollectedDataTypePhoneNumber',
      'NSPrivacyCollectedDataTypeUserID',
      'NSPrivacyCollectedDataTypePhotosorVideos',
      'NSPrivacyCollectedDataTypeOtherUserContent',
      // Çökme raporları (D73), Crashlytics'in kendi bildirimiyle aynı.
      'NSPrivacyCollectedDataTypeCrashData',
      'NSPrivacyCollectedDataTypeOtherDiagnosticData',
    });
    // Çökme verisi kimliğe bağlı değil: kullanıcı kimliği yazılmıyor.
    for (final t in ['CrashData', 'OtherDiagnosticData']) {
      expect(
        manifest,
        matches(RegExp(
          '<string>NSPrivacyCollectedDataType$t</string>\\s*'
          '<key>NSPrivacyCollectedDataTypeLinked</key>\\s*<false/>',
        )),
        reason: t,
      );
    }
    expect(
      RegExp(r'<key>NSPrivacyCollectedDataTypeTracking</key>\s*<true/>').hasMatch(manifest),
      isFalse,
    );
    final purposes = RegExp(r'<string>(NSPrivacyCollectedDataTypePurpose\w+)</string>')
        .allMatches(manifest)
        .map((m) => m.group(1)!)
        .toSet();
    expect(purposes, {'NSPrivacyCollectedDataTypePurposeAppFunctionality'});
  });
}
