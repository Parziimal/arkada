import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';

import '../core/auth/mock_auth_service.dart';
import '../core/backend/backend.dart';
import '../core/config/app_config.dart';
import 'demo_world.dart';

/// Mock arka uç: uygulama içi sahte Firestore + sahte oturum + hareket eden
/// demo arkadaşlar. Yalnız demo giriş noktası (`main.dart`) bunu içe aktarır;
/// mağaza derlemesi (`main_prod.dart`) bu dosyayı ve sahte Firestore'u hiç
/// içermez (D61).
Future<Backend> initDemoBackend(AppConfig config) async {
  final seed = await Backend.loadSeed();
  final db = FakeFirebaseFirestore();
  final auth = MockAuthService();
  final world = DemoWorld(
    db,
    seed,
    // Uçtan uca testler botların mesaj yanıtını ve geri dürtünü kapatır (D150).
    chatty: const bool.fromEnvironment('DEMO_BOT_CHAT', defaultValue: true),
  );
  world.registerAccounts(auth);
  await world.writeSeed();
  world.start();
  return Backend(config: config, db: db, auth: auth, demoWorld: world, seed: seed);
}
