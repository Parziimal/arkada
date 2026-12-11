import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

/// Firebase App Check (DECISIONS D75, GELISTIRME_PLANI §2.1).
///
/// İsteğin değiştirilmemiş Arkada'dan geldiğini Firebase'e kanıtlar: APK'dan
/// çıkarılan yapılandırmayla yazılmış bir istemci, konsolda zorunlu kılındıktan
/// sonra Firestore'a ve Auth'a erişemez.
///
/// Yalnız gerçek Firebase'de etkinleşir (emulator ve mock modunda hiç
/// çağrılmaz). Kodun bu dosya dışında App Check'e dokunmaması bir testle
/// denetlenir.
enum AppCheckProviderKind {
  /// Etkinleştirilmez (`APP_CHECK=off`).
  none,

  /// Debug sağlayıcı: ilk açılışta günlüğe bir jeton yazar; o jeton konsolda
  /// App Check → Manage debug tokens'a eklenir.
  debug,

  /// Android: Play Integrity. Yalnız Play'den yüklenen uygulamada geçer.
  playIntegrity,

  /// iOS: DeviceCheck. App Attest için Apple hesabında yetki (entitlement)
  /// gerekir; o gelene kadar DeviceCheck (D75).
  deviceCheck,
}

/// `APP_CHECK` ayarına, derleme türüne ve platforma göre sağlayıcı seçer.
AppCheckProviderKind chooseAppCheckProvider({
  required String setting,
  required bool debugBuild,
  required bool ios,
}) {
  switch (setting.trim().toLowerCase()) {
    case 'off' || 'none' || 'false':
      return AppCheckProviderKind.none;
    case 'debug':
      return AppCheckProviderKind.debug;
    default:
      // auto (ve tanınmayan değerler): hata ayıklama derlemesi Play'den
      // gelmediği için platform sağlayıcısı geçemez, debug sağlayıcı kullanır.
      if (debugBuild) return AppCheckProviderKind.debug;
      return ios ? AppCheckProviderKind.deviceCheck : AppCheckProviderKind.playIntegrity;
  }
}

/// App Check'i seçilen sağlayıcıyla başlatır. Firebase.initializeApp'ten
/// hemen sonra, Firestore ve Auth kullanılmadan önce çağrılmalı.
///
/// Başlatma hata verirse uygulama yine açılır: konsolda zorunluluk açık
/// değilse istekler jetonsuz da geçer; açıksa Firestore "izin yok" der, bu da
/// Crashlytics'te değil App Check ölçümlerinde görünür.
Future<AppCheckProviderKind> activateAppCheck({
  required String setting,
  required bool ios,
  bool debugBuild = kDebugMode,
  Future<void> Function({
    required AndroidAppCheckProvider android,
    required AppleAppCheckProvider apple,
  })? activate,
}) async {
  final kind = chooseAppCheckProvider(setting: setting, debugBuild: debugBuild, ios: ios);
  if (kind == AppCheckProviderKind.none) return kind;
  final android = kind == AppCheckProviderKind.debug
      ? const AndroidDebugProvider()
      : const AndroidPlayIntegrityProvider();
  final apple = kind == AppCheckProviderKind.debug
      ? const AppleDebugProvider()
      : const AppleDeviceCheckProvider();
  try {
    await (activate ?? _activateFirebase)(android: android, apple: apple);
  } catch (e) {
    debugPrint('App Check başlatılamadı: $e');
  }
  return kind;
}

Future<void> _activateFirebase({
  required AndroidAppCheckProvider android,
  required AppleAppCheckProvider apple,
}) =>
    FirebaseAppCheck.instance.activate(providerAndroid: android, providerApple: apple);
