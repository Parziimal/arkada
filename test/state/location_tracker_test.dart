import 'dart:async';

import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/data/models/user_location.dart';
import 'package:arkada/data/repositories/location_repository.dart';
import 'package:arkada/state/settings_controller.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/providers.dart';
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

/// Sunucu onayını elle veren konum deposu: çevrimdışı Firestore gibi, `set`
/// onaylanana kadar tamamlanmaz.
class _SlowRepo extends LocationRepository {
  _SlowRepo() : super(FakeFirebaseFirestore());

  final sent = <UserLocation>[];
  final acks = <Completer<void>>[];
  var clears = 0;

  @override
  Future<void> publish(UserLocation location) {
    sent.add(location);
    final c = Completer<void>();
    acks.add(c);
    return c.future;
  }

  @override
  Future<void> clear(String uid) async => clears++;

  @override
  Future<void> clearApprox(String uid) async {}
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

  testWidgets('çevrimdışı: onay gelmeden yeni yazım yok, arada gelenlerden yalnız '
      'sonuncusu gönderilir; hayalet mod bekleyeni düşürür (D114)', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final repo = _SlowRepo();
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        r.watch(currentUidProvider);
        return const SizedBox();
      }),
      overrides: [locationRepoProvider.overrideWithValue(repo)],
    ));
    await tester.pump();
    final tracker = ref.read(locationTrackerProvider.notifier);
    final t0 = DateTime.now();
    LocationSample at(int i) => LocationSample(
          point: GeoPoint(40.98 + i * 0.001, 29.02), // her biri ~110 m
          time: t0.add(Duration(seconds: 20 * i)),
          speedMps: 1.4,
        );

    unawaited(tracker.injectSample(at(0)));
    await tester.pump();
    expect(repo.sent, hasLength(1));
    // Tünel: dört yeni konum, hiçbiri onaylanmadı.
    for (var i = 1; i <= 4; i++) {
      unawaited(tracker.injectSample(at(i)));
      await tester.pump();
    }
    expect(repo.sent, hasLength(1), reason: 'onaysız yazım varken yenisi kuyruğa girmez');
    expect(tracker.debugPublishPending, isTrue);

    // Bağlantı geldi: yalnız en sonuncusu gider.
    repo.acks[0].complete();
    await tester.pump();
    expect(repo.sent, hasLength(2));
    expect(repo.sent.last.point, at(4).point);
    repo.acks[1].complete();
    await tester.pump();
    expect(repo.sent, hasLength(2));
    expect(tracker.debugPublishPending, isFalse);

    // Yine onaysız bir yazım varken hayalet mod: bekleyen konum gönderilmez.
    unawaited(tracker.injectSample(at(5)));
    await tester.pump();
    unawaited(tracker.injectSample(at(6)));
    await tester.pump();
    expect(repo.sent, hasLength(3));
    ref.read(settingsProvider.notifier).setGhostMode(true);
    await tester.pump();
    expect(repo.clears, 1);
    repo.acks[2].complete();
    await tester.pump();
    expect(repo.sent, hasLength(3), reason: 'hayalet modda bekleyen konum düştü');
  });
}
