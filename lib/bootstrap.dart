import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/backend/backend.dart';
import 'core/config/app_config.dart';
import 'core/monitoring/crash_reporter.dart';
import 'core/monitoring/firebase_crash_reporter.dart';
import 'state/crash_reporting.dart';
import 'state/providers.dart';
import 'theme/font_license.dart';
import 'widgets/friendly_error.dart';
import 'features/settings/whats_new.dart';

/// Uygulamayı verilen arka uçla başlatır. İki giriş noktası bunu kullanır:
/// - `main.dart`: geliştirme ve demo (mock / emulator / firebase),
/// - `main_prod.dart`: mağaza derlemesi, yalnız gerçek Firebase (D61).
///
/// Bu dosya demo koduna (sahte Firestore, demo dünyası) bağımlı olmamalı:
/// üretim derlemesi onu hiç içermesin diye (test/demo/prod_entry_test.dart).
Future<void> bootstrap(
  Future<Backend> Function() createBackend, {
  List<Override> overrides = const [],
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Ayarlar diskten okunurken arka uç (Firebase) aynı anda başlatılır: açılışta
  // ikisini sırayla beklemek gereksiz (D60).
  final prefsLoading = SharedPreferences.getInstance();
  Backend backend;
  try {
    backend = await createBackend();
  } catch (e) {
    prefsLoading.ignore();
    runApp(StartupErrorApp(error: e.toString()));
    return;
  }
  final prefs = await prefsLoading;
  // İlk kurulumda "Yenilikler" gösterilmez (D155).
  markFreshInstallSeen(prefs);
  // Çökme raporları yalnız gerçek Firebase'de (D73). Gönderilip
  // gönderilmeyeceğine rıza ve Ayarlar karar verir (crashReportingSyncProvider).
  final CrashReporter crashReporter = backend.mode == BackendMode.firebase
      ? FirebaseCrashReporter()
      : const NoopCrashReporter();
  if (crashReporter is! NoopCrashReporter) installCrashHandlers(crashReporter);
  // Sürümde gri kutu yerine "Bu bölüm gösterilemedi · Tekrar dene" (D95).
  installFriendlyErrorWidget();
  // Gömülü yazı tipinin lisansı (D103): Ayarlar → Lisanslar'da görünür.
  registerFontLicense();
  runApp(
    ProviderScope(
      overrides: [
        backendProvider.overrideWithValue(backend),
        sharedPrefsProvider.overrideWithValue(prefs),
        crashReporterProvider.overrideWithValue(crashReporter),
        ...overrides,
      ],
      child: const ArkadaApp(),
    ),
  );
}
