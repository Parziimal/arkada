import 'dart:async';

import 'package:arkada_takip/core/geo/geo.dart';
import 'package:arkada_takip/core/location/location_source.dart';
import 'package:arkada_takip/core/location/upload_policy.dart';
import 'package:arkada_takip/state/location_tracker.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widgets/helpers.dart';

/// Kaç kez yeni konum akışı açıldığını sayan sahte konum kaynağı.
class CountingSource implements LocationSource {
  CountingSource(this.first);

  final LocationSample first;
  final opened = <({bool background, int distanceFilterM})>[];
  final streams = <StreamController<LocationSample>>[];

  @override
  Future<LocationAccess> checkAccess() async => LocationAccess.always;

  @override
  Future<LocationAccess> requestAccess({bool background = false}) async =>
      LocationAccess.always;

  @override
  Future<void> openSettings() async {}
  @override
  Future<void> openLocationSettings() async {}

  @override
  Future<LocationSample?> current() async => first;

  @override
  Stream<LocationSample> samples({
    required bool background,
    required int distanceFilterM,
    required String notificationTitle,
    required String notificationText,
  }) {
    opened.add((background: background, distanceFilterM: distanceFilterM));
    final c = StreamController<LocationSample>();
    streams.add(c);
    return c.stream;
  }
}

/// Platformun gönderdiği yaşam döngüsü mesajını taklit eder (ara durumları
/// Flutter kendisi üretir: resumed → inactive → hidden → paused).
Future<void> setLifecycle(AppLifecycleState state) async {
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        'flutter/lifecycle',
        const StringCodec().encodeMessage(state.toString()),
        (_) {},
      );
}

void main() {
  testWidgets(
    'konum akışı uygulama arka plandayken yeniden kurulmaz (Android 12+ ön '
    'plan servisini arka planda başlatmayı reddeder); ön plana dönünce kurulur',
    (tester) async {
      final env = await TestEnv.create();
      const here = GeoPoint(40.9876, 29.0287);
      // Son bilinen konum 3 dk önceki: başlarken "hareketsiz" sayılır.
      final source = CountingSource(LocationSample(
        point: here,
        time: DateTime.now().subtract(const Duration(minutes: 3)),
      ));
      late WidgetRef ref;
      await tester.pumpWidget(env.wrap(
        Consumer(builder: (context, r, _) {
          ref = r;
          return const SizedBox();
        }),
        overrides: [locationSourceProvider.overrideWithValue(source)],
      ));
      await setLifecycle(AppLifecycleState.resumed);

      final tracker = ref.read(locationTrackerProvider.notifier);
      await tracker.start();
      expect(source.opened, hasLength(1));
      expect(source.opened.single.background, isTrue);
      expect(source.opened.single.distanceFilterM, 30); // hareketsiz

      // Kullanıcı telefonu cebine koydu (uygulama arka planda) ve yürümeye
      // başladı: hareketsizlik bitti, normalde mesafe filtresi 10 m olur.
      await setLifecycle(AppLifecycleState.paused);
      await tracker.injectSample(LocationSample(
        point: const GeoPoint(40.9886, 29.0287), // ~110 m kuzey
        time: DateTime.now(),
        speedMps: 1.4,
      ));
      await tester.pump(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));
      expect(
        source.opened,
        hasLength(1),
        reason: 'arka plandayken akış (ve ön plan servisi) olduğu gibi sürmeli',
      );

      // Arka planda akış hata verse bile (ör. servis reddedildi) arka planda
      // yeniden kurulmaya çalışılmaz.
      source.streams.last.addError(Exception('servis reddedildi'));
      await tester.pump(const Duration(minutes: 1));
      expect(source.opened, hasLength(1));

      // Ön plana dönünce ilk kalp atışında yeni filtreyle yeniden kurulur.
      await setLifecycle(AppLifecycleState.resumed);
      await tester.pump(const Duration(minutes: 1));
      expect(source.opened, hasLength(2));
      expect(source.opened.last.distanceFilterM, 10);
      expect(source.opened.last.background, isTrue);

      // Ön plandayken her şey yolundaysa boşuna yeniden kurulmaz.
      await tester.pump(const Duration(minutes: 1));
      expect(source.opened, hasLength(2));

      // Ön plandayken akış hata verirse bir sonraki kalp atışında kurulur.
      source.streams.last.addError(Exception('geçici hata'));
      await tester.pump(const Duration(minutes: 1));
      expect(source.opened, hasLength(3));
    },
  );
}
