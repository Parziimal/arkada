import 'bootstrap.dart';
import 'core/backend/backend.dart';
import 'core/config/app_config.dart';

/// Mağaza (Google Play / App Store) giriş noktası: yalnız gerçek Firebase.
///
/// `BACKEND` değeri ne olursa olsun mock ya da emulator seçilemez; demo kodu
/// (sahte Firestore, demo dünyası, demo hesapları) bu derlemeye hiç girmez
/// (D61). Firebase ayarları eksikse uygulama açılış hatası gösterir.
///
///     flutter build appbundle -t lib/main_prod.dart --dart-define-from-file=.env
Future<void> main() {
  final config = AppConfig.fromEnvironment();
  return bootstrap(() => Backend.initFirebase(config));
}
