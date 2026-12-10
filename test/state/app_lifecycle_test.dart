import 'package:arkada_takip/core/geo/geo.dart';
import 'package:arkada_takip/data/models/user_location.dart';
import 'package:arkada_takip/data/repositories/location_repository.dart';
import 'package:arkada_takip/state/app_lifecycle.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widgets/helpers.dart';
import 'location_tracker_test.dart' show setLifecycle;

/// D59: uygulama arka plandayken arkadaşların konum/durum/profil dinleyicileri
/// kapanır (cepteki telefon her 15 sn'de bir ağdan uyanmasın), son bilinen
/// değerler korunur; ön plana dönünce dinleme yeniden başlar.
void main() {
  testWidgets('kısa çıkışlar (30 sn altı) ön planı bozmaz; uzun çıkışta kapanır',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await setLifecycle(AppLifecycleState.resumed);
    final seen = <bool>[];
    container.listen(appForegroundProvider, (_, v) => seen.add(v), fireImmediately: true);
    expect(seen, [true]);

    // Fotoğraf seçip 10 sn'de dönmek: hiçbir şey kapanmaz.
    await setLifecycle(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 10));
    await setLifecycle(AppLifecycleState.resumed);
    await tester.pump(const Duration(minutes: 2));
    expect(seen, [true]);

    // Bildirim perdesi (inactive) görünür sayılır.
    await setLifecycle(AppLifecycleState.inactive);
    await tester.pump(const Duration(minutes: 2));
    expect(seen, [true]);

    // Telefon cebe: 30 sn sonra arka plan; dönünce anında ön plan.
    await setLifecycle(AppLifecycleState.paused);
    await tester.pump(AppForeground.backgroundGrace - const Duration(seconds: 1));
    expect(seen, [true]);
    await tester.pump(const Duration(seconds: 2));
    expect(seen, [true, false]);
    await setLifecycle(AppLifecycleState.resumed);
    expect(seen, [true, false, true]);
  });

  testWidgets(
    'arka planda arkadaş konumu dinlenmez, son konum kaybolmaz; dönünce güncellenir',
    (tester) async {
      final env = await TestEnv.create();
      await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
      final container = ProviderContainer(overrides: [
        backendProvider.overrideWithValue(env.backend),
        sharedPrefsProvider.overrideWithValue(env.prefs),
      ]);
      await setLifecycle(AppLifecycleState.resumed);
      container.listen(friendViewsProvider, (_, _) {});
      container.listen(liveMeetupsProvider, (_, _) {});

      Future<void> settle() async {
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 10));
        }
      }

      GeoPoint? ayse() => container
          .read(friendViewsProvider)
          .where((f) => f.uid == 'u_ayse')
          .firstOrNull
          ?.location
          ?.point;

      await settle();
      expect(ayse(), isNotNull, reason: 'tohum verisinde Ayşe konumunu paylaşıyor');
      final start = ayse()!;
      final names = container.read(friendViewsProvider).map((f) => f.user?.displayName).toList();
      final meetups = container.read(liveMeetupsProvider).length;
      expect(meetups, greaterThan(0));

      final repo = LocationRepository(env.db);
      Future<GeoPoint> move(double east) async {
        final p = offsetMeters(start, east, 0);
        await repo.publish(UserLocation(uid: 'u_ayse', point: p, updatedAt: DateTime.now()));
        await settle();
        return p;
      }

      // Arka plana geçti ama tolerans süresi dolmadı: hâlâ canlı.
      await setLifecycle(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 5));
      final p1 = await move(100);
      expect(ayse(), p1);

      // Tolerans doldu: dinleyiciler kapalı, ekrandaki son değerler duruyor.
      await tester.pump(AppForeground.backgroundGrace);
      await settle();
      expect(container.read(appForegroundProvider), isFalse);
      await move(250);
      expect(ayse(), p1, reason: 'arka planda yeni konum gelmemeli, eskisi silinmemeli');
      expect(
        container.read(friendViewsProvider).map((f) => f.user?.displayName).toList(),
        names,
        reason: 'profiller arka planda kaybolmamalı',
      );
      expect(container.read(liveMeetupsProvider).length, meetups);

      // Ön plana dönünce en güncel konum hemen gelir.
      await setLifecycle(AppLifecycleState.resumed);
      await settle();
      expect(ayse(), offsetMeters(start, 250, 0));
      final p3 = await move(400);
      expect(ayse(), p3, reason: 'dinleme yeniden başlamalı');
      container.dispose(); // dakika sayacının zamanlayıcısı kalmasın
    },
  );
}
