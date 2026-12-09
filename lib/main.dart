import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:maplibre_gl/maplibre_gl.dart' show MapLibreMap;
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/backend/backend.dart';
import 'core/config/app_config.dart';
import 'state/providers.dart';

Future<void> main() => runArkada();

/// Uygulamayı başlatır. Entegrasyon testleri [overrides] ile örn. sahte konum
/// kaynağı verebilir; normal açılışta boştur.
Future<void> runArkada({List<Override> overrides = const []}) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Android: harita TextureView'a çizilir ve Flutter onu doku katmanı olarak
  // birleştirir. Varsayılan SurfaceView modunda Flutter haritayı bir "sanal
  // ekran"da tutar ve uygulama her öne geldiğinde (izin diyaloğundan dönüş
  // dahil) görünümü yeni bir sanal ekrana taşır; MapLibre bu taşımada
  // çizicisini sıfırlayıp yeniden çizim bağlantısını kaybeder ve harita boş
  // kalırdı (bkz. DECISIONS D33). İlk harita kurulmadan önce ayarlanmalı.
  MapLibreMap.useHybridComposition = true;
  final config = AppConfig.fromEnvironment();
  final prefs = await SharedPreferences.getInstance();
  Backend backend;
  try {
    backend = await Backend.init(config);
  } catch (e) {
    runApp(StartupErrorApp(error: e.toString()));
    return;
  }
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
