import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import 'crash_reporter.dart';

/// Firebase Crashlytics (DECISIONS D73). Yalnız gerçek Firebase modunda.
///
/// - Toplama, AndroidManifest (`firebase_crashlytics_collection_enabled`) ve
///   Info.plist (`FirebaseCrashlyticsCollectionEnabled`) ile varsayılan
///   kapalı. Rıza ve Ayarlar'a göre burada açılır; SDK kararı saklar.
/// - Hata ayıklama derlemesi hiç göndermez: geliştirici çökmeleri karışmasın.
/// - Kullanıcı kimliği, özel anahtar ve günlük satırı yazılmaz.
class FirebaseCrashReporter implements CrashReporter {
  FirebaseCrashReporter([FirebaseCrashlytics? crashlytics])
      : _c = crashlytics ?? FirebaseCrashlytics.instance;

  final FirebaseCrashlytics _c;

  static const _timeout = Duration(seconds: 10);

  @override
  Future<void> apply(CrashCollection collection) async {
    try {
      await applyCrashCollection(
        collection,
        allowSending: !kDebugMode,
        setEnabled: _c.setCrashlyticsCollectionEnabled,
        hasUnsent: () => _c.checkForUnsentReports().timeout(_timeout),
        sendUnsent: _c.sendUnsentReports,
        deleteUnsent: _c.deleteUnsentReports,
      );
    } catch (e) {
      // Raporlama ayarı uygulamayı bozmamalı.
      debugPrint('Crashlytics ayarı uygulanamadı: $e');
    }
  }

  @override
  Future<void> recordFatal(Object error, StackTrace stack) =>
      _c.recordError(error, stack, fatal: true, printDetails: false);

  /// Crashlytics'in kendi `recordFlutterError`'ı hatayı bir kez daha konsola
  /// yazıyor; [installCrashHandlers] zaten yazdığı için burada yazılmaz.
  @override
  Future<void> recordFlutterError(FlutterErrorDetails d) => _c.recordError(
        d.exceptionAsString(),
        d.stack,
        reason: d.context?.toStringDeep(minLevel: DiagnosticLevel.info).trim(),
        information: d.informationCollector?.call() ?? const [],
        printDetails: false,
        fatal: true,
      );
}

/// [CrashCollection] kararını Crashlytics çağrılarına çevirir (testte sahte
/// çağrılarla denetlenir).
@visibleForTesting
Future<void> applyCrashCollection(
  CrashCollection collection, {
  required bool allowSending,
  required Future<void> Function(bool enabled) setEnabled,
  required Future<bool> Function() hasUnsent,
  required Future<void> Function() sendUnsent,
  required Future<void> Function() deleteUnsent,
}) async {
  switch (collection) {
    case CrashCollection.undecided:
      return;
    case CrashCollection.on when allowSending:
      // Rızadan önce cihazda biriken raporlar da gider.
      if (await hasUnsent()) await sendUnsent();
      await setEnabled(true);
    case CrashCollection.on || CrashCollection.paused:
      await setEnabled(false);
    case CrashCollection.optedOut:
      await setEnabled(false);
      if (await hasUnsent()) await deleteUnsent();
  }
}
