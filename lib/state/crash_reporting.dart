import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/monitoring/crash_reporter.dart';
import '../data/repositories/consent_repository.dart';
import 'providers.dart';
import 'settings_controller.dart';

/// Açılışta arka uca göre değiştirilir: gerçek Firebase'de Crashlytics.
final crashReporterProvider = Provider<CrashReporter>((ref) => const NoopCrashReporter());

/// Çökme raporları gönderilsin mi (D73)? Rıza (güncel sürüm) ve Ayarlar'daki
/// seçim belirler. Oturum ya da rıza yüklenirken karar verilmez.
final crashCollectionProvider = Provider<CrashCollection>((ref) {
  final auth = ref.watch(authStateProvider);
  if (auth.isLoading) return CrashCollection.undecided;
  if (auth.value == null) return CrashCollection.paused;
  final consent = ref.watch(consentVersionProvider);
  if (consent.isLoading) return CrashCollection.undecided;
  if ((consent.value ?? 0) < ConsentRepository.currentVersion) return CrashCollection.paused;
  return ref.watch(settingsProvider.select((s) => s.crashReports))
      ? CrashCollection.on
      : CrashCollection.optedOut;
});

/// Kararı raporlayıcıya uygular; yalnız karar değişince. Uygulamanın kökü
/// izler.
final crashReportingSyncProvider = Provider<void>((ref) {
  ref.listen(crashCollectionProvider, (previous, next) {
    if (next == previous || next == CrashCollection.undecided) return;
    ref.read(crashReporterProvider).apply(next);
  }, fireImmediately: true);
});
