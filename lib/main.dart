import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/backend/backend.dart';
import 'core/config/app_config.dart';
import 'features/map/android_map_view.dart';
import 'state/providers.dart';

Future<void> main() => runArkada();

/// Uygulamayı başlatır. Entegrasyon testleri [overrides] ile örn. sahte konum
/// kaynağı verebilir; normal açılışta boştur.
Future<void> runArkada({List<Override> overrides = const []}) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Android: harita gerçek bir Android görünümü olarak (Hybrid Composition)
  // gömülür. Eski iki modda harita ya uygulama öne her geldiğinde boş
  // kalıyordu (sanal ekran) ya da bir pencere kapanınca görüntüsü donuyordu
  // (TextureView); bkz. DECISIONS D33, D36. İlk harita kurulmadan önce
  // ayarlanmalı.
  configureAndroidMapView();
  final config = AppConfig.fromEnvironment();
  // Ayarlar diskten okunurken arka uç (Firebase) aynı anda başlatılır: açılışta
  // ikisini sırayla beklemek gereksiz (D60).
  final prefsLoading = SharedPreferences.getInstance();
  Backend backend;
  try {
    backend = await Backend.init(config);
  } catch (e) {
    prefsLoading.ignore();
    runApp(StartupErrorApp(error: e.toString()));
    return;
  }
  final prefs = await prefsLoading;
  runApp(
    ProviderScope(
      overrides: [
        backendProvider.overrideWithValue(backend),
        sharedPrefsProvider.overrideWithValue(prefs),
        ...overrides,
      ],
      child: const ArkadaApp(),
    ),
  );
}
