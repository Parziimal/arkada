import 'package:flutter/foundation.dart';

/// Çökme raporlarıyla ne yapılacağı (DECISIONS D73).
enum CrashCollection {
  /// Karar verilemiyor (oturum ya da rıza yükleniyor): son karar geçerli
  /// kalır (yerel SDK onu saklar).
  undecided,

  /// Rıza yok (oturum kapalı ya da yeni rıza metni onaylanmadı): gönderilmez.
  /// Bu arada olan çökme cihazda bekler; rıza gelince gönderilir.
  paused,

  /// Kişi Ayarlar'dan kapattı: gönderilmez, cihazda bekleyenler silinir.
  optedOut,

  /// Rıza var ve ayar açık: gönderilir (cihazda bekleyenler de).
  on,
}

/// Çökme raporlayıcı. Mock ve emulator modunda, testlerde [NoopCrashReporter];
/// gerçek Firebase'de Crashlytics.
///
/// Kural: rapora konum, ad, e-posta, telefon ya da kullanıcı kimliği
/// eklenmez; özel anahtar, günlük satırı ve kullanıcı kimliği yazılmaz.
abstract interface class CrashReporter {
  Future<void> apply(CrashCollection collection);

  /// Yakalanmamış hata (zaman uyumsuz kod ya da platform).
  Future<void> recordFatal(Object error, StackTrace stack);

  /// Flutter çerçevesinin yakaladığı hata (çizim, düzen, olay işleyici).
  Future<void> recordFlutterError(FlutterErrorDetails details);
}

class NoopCrashReporter implements CrashReporter {
  const NoopCrashReporter();

  @override
  Future<void> apply(CrashCollection collection) async {}

  @override
  Future<void> recordFatal(Object error, StackTrace stack) async {}

  @override
  Future<void> recordFlutterError(FlutterErrorDetails details) async {}
}

/// Yakalanmamış hataları [reporter]'a da gönderir. Önceki davranış korunur:
/// Flutter hatası yine konsola yazılır, platform hatası yine "işlenmedi"
/// sayılır (motor günlüğe yazar). Raporlama hatası uygulamayı etkilemez.
void installCrashHandlers(CrashReporter reporter) {
  final previousFlutter = FlutterError.onError ?? FlutterError.presentError;
  FlutterError.onError = (details) {
    previousFlutter(details);
    reporter.recordFlutterError(details).ignore();
  };
  final dispatcher = PlatformDispatcher.instance;
  final previousPlatform = dispatcher.onError;
  dispatcher.onError = (error, stack) {
    reporter.recordFatal(error, stack).ignore();
    return previousPlatform?.call(error, stack) ?? false;
  };
}
