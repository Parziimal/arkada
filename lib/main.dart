import 'package:flutter_riverpod/misc.dart' show Override;

import 'bootstrap.dart';
import 'core/backend/backend.dart';
import 'core/config/app_config.dart';
import 'demo/demo_backend.dart';

/// Geliştirme ve demo giriş noktası: arka uç `BACKEND` ile seçilir (varsayılan
/// mock: uygulama içi sahte Firebase ve hareket eden demo arkadaşlar). CI'ın
/// indirilebilir demo APK'sı ve uçtan uca testler bunu kullanır.
///
/// Mağaza derlemesi için `main_prod.dart` (D61).
Future<void> main() => runArkada();

/// Uygulamayı başlatır. Entegrasyon testleri [overrides] ile örn. sahte konum
/// kaynağı verebilir; normal açılışta boştur.
Future<void> runArkada({List<Override> overrides = const []}) {
  final config = AppConfig.fromEnvironment();
  return bootstrap(
    () => Backend.init(config, demo: initDemoBackend),
    overrides: overrides,
  );
}
