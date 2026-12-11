import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/backend/backend.dart';
import 'core/config/app_config.dart';
import 'core/monitoring/crash_reporter.dart';
import 'core/monitoring/firebase_crash_reporter.dart';
import 'features/map/android_map_view.dart';
import 'state/crash_reporting.dart';
import 'state/providers.dart';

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
  // Android: harita gerçek bir Android görünümü olarak (Hybrid Composition)
  // gömülür. Eski iki modda harita ya uygulama öne her geldiğinde boş
  // kalıyordu (sanal ekran) ya da bir pencere kapanınca görüntüsü donuyordu
  // (TextureView); bkz. DECISIONS D33, D36. İlk harita kurulmadan önce
  // ayarlanmalı.
  configureAndroidMapView();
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
  // Çökme raporları yalnız gerçek Firebase'de (D73). Gönderilip
  // gönderilmeyeceğine rıza ve Ayarlar karar verir (crashReportingSyncProvider).
  final CrashReporter crashReporter = backend.mode == BackendMode.firebase
      ? FirebaseCrashReporter()
      : const NoopCrashReporter();
  if (crashReporter is! NoopCrashReporter) installCrashHandlers(crashReporter);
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
