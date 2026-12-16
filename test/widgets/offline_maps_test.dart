// D151: Ayarlar → Çevrimdışı harita — bulunduğun bölgeyi indir, listele, sil.
import 'dart:async';

import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/map_style/offline_maps.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/features/settings/offline_maps_screen.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/offline_maps.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

class _FakeOfflineMaps implements OfflineMaps {
  final areas = <OfflineArea>[];
  Completer<void>? gate;
  void Function(double)? progress;
  GeoPoint? lastCenter;
  String? lastStyle;
  bool fail = false;

  @override
  Future<List<OfflineArea>> list() async => List.of(areas);

  @override
  Future<OfflineArea> download({
    required GeoPoint center,
    required double radiusM,
    required String name,
    required String styleJson,
    void Function(double progress)? onProgress,
  }) async {
    lastCenter = center;
    lastStyle = styleJson;
    progress = onProgress;
    gate = Completer<void>();
    await gate!.future;
    if (fail) throw StateError('ağ yok');
    final a = OfflineArea(
      id: areas.length + 1,
      name: name,
      savedAt: DateTime(2026, 12, 16),
      bytes: 24 * 1024 * 1024,
      complete: true,
    );
    areas.add(a);
    return a;
  }

  @override
  Future<void> delete(int id) async => areas.removeWhere((a) => a.id == id);
}

class _Here extends LocationTracker {
  @override
  TrackerState build() => TrackerState(
      me: LocationSample(point: const GeoPoint(41.0082, 28.9784), time: DateTime.now()));
}

void main() {
  test('karo sayısı ve boyut tahmini makul (z8–14, 20 × 20 km)', () {
    const istanbul = GeoPoint(41.0082, 28.9784);
    final tiles = offlineTileCount(istanbul, 10000);
    // z14'te ~ 20 km / 1,85 km ≈ 11–12 karo bir kenarda; alt zoomlar az ekler.
    expect(tiles, inInclusiveRange(150, 260));
    expect(offlineEstimateMb(istanbul, 10000), inInclusiveRange(20, 45));
  });

  testWidgets('bölge indirilir (ilerleme görünür), listede çıkar, onayla silinir', (tester) async {
    final env = await TestEnv.create(locale: 'tr');
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final fake = _FakeOfflineMaps();
    await tester.pumpWidget(env.wrap(
      const OfflineMapsScreen(),
      locale: 'tr',
      overrides: [
        offlineMapsProvider.overrideWithValue(fake),
        locationTrackerProvider.overrideWith(_Here.new),
      ],
    ));
    await tester.pumpAndSettle();
    expect(find.text('Henüz indirilmiş bölge yok.'), findsOneWidget);
    expect(find.textContaining('20 × 20 km'), findsOneWidget);

    await tester.tap(find.byKey(const Key('offline-download')));
    await tester.pump();
    expect(fake.lastCenter, const GeoPoint(41.0082, 28.9784));
    fake.progress!(0.42);
    await tester.pump();
    expect(find.byKey(const Key('offline-progress')), findsOneWidget);
    expect(find.text('İndiriliyor… %42'), findsOneWidget);
    expect(fake.lastStyle, contains('openmaptiles'));

    fake.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('offline-progress')), findsNothing);
    expect(find.byKey(const Key('offline-done')), findsOneWidget);
    expect(find.text('Konumumun çevresi'), findsOneWidget);
    expect(find.textContaining('24 MB'), findsOneWidget);

    await tester.tap(find.byKey(const Key('offline-delete-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('offline-delete-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Henüz indirilmiş bölge yok.'), findsOneWidget);
  });
}
