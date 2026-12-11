import 'package:arkada_takip/core/geo/geo.dart';
import 'package:arkada_takip/core/location/location_source.dart';
import 'package:arkada_takip/core/location/upload_policy.dart';
import 'package:arkada_takip/core/routing/route_service.dart';
import 'package:arkada_takip/data/models/meetup.dart';
import 'package:arkada_takip/data/repositories/meetup_repository.dart';
import 'package:arkada_takip/state/location_tracker.dart';
import 'package:arkada_takip/state/meetup_reporter.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:arkada_takip/state/settings_controller.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widgets/helpers.dart';

class _QuietLocation implements LocationSource {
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
  Future<LocationSample?> current() async => null;
  @override
  Stream<LocationSample> samples({
    required bool background,
    required int distanceFilterM,
    required String notificationTitle,
    required String notificationText,
  }) =>
      const Stream.empty();
}

const _point = GeoPoint(40.9900, 29.0300);

Future<void> _settle(WidgetTester tester, {int rounds = 6}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// D67: varış zamanı bir kez kaydedilir; yarış modunda yoldaki mesafe/ETA
/// arka planda da (ekran açık olmasa da) yayınlanır.
void main() {
  late DateTime now;

  setUp(() {
    now = DateTime.now();
    MeetupReporter.clock = () => now;
    ActiveMeetupNavigation.reset();
  });
  tearDown(() {
    MeetupReporter.clock = DateTime.now;
    ActiveMeetupNavigation.reset();
  });

  Future<({TestEnv env, WidgetRef ref, String id})> start(
    WidgetTester tester, {
    bool race = false,
  }) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final id = await MeetupRepository(env.db).create(
      ownerId: 'u_demo',
      ownerName: 'Demo',
      title: 'Yarış',
      point: _point,
      inviteeUids: ['u_ayse'],
      duration: const Duration(hours: 2),
      race: race,
    );
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        r.watch(meetupReporterProvider);
        return const SizedBox();
      }),
      overrides: [locationSourceProvider.overrideWithValue(_QuietLocation())],
    ));
    await _settle(tester);
    return (env: env, ref: ref, id: id);
  }

  Future<Map<String, dynamic>> doc(TestEnv env, String id) async =>
      (await env.db.doc('meetups/$id').get()).data()!;

  Future<void> at(
    WidgetTester tester,
    WidgetRef ref,
    double metersNorth, {
    double speed = 0,
    double accuracy = 8,
  }) async {
    await ref.read(locationTrackerProvider.notifier).injectSample(LocationSample(
          point: offsetMeters(_point, 0, metersNorth),
          time: now,
          speedMps: speed,
          accuracyM: accuracy,
        ));
    await _settle(tester);
  }

  testWidgets('noktaya yaklaşınca varış bir kez, sunucu saatiyle kaydedilir', (tester) async {
    final (:env, :ref, :id) = await start(tester);
    await at(tester, ref, 500);
    expect(await doc(env, id), containsPair('arrivals', isEmpty));
    // Normal buluşmada ekran kapalıyken mesafe yayınlanmaz (D10).
    expect((await doc(env, id))['progress'], isEmpty);

    // Kötü doğrulukta (baz istasyonu konumu) "vardı" denmez.
    await at(tester, ref, 20, accuracy: 300);
    expect((await doc(env, id))['arrivals'], isEmpty);

    await at(tester, ref, 60);
    final first = (await doc(env, id))['arrivals']['u_demo'] as Timestamp;

    // Yeniden yaklaşınca, ayrılıp gelince üzerine yazılmaz.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await at(tester, ref, 300);
    await at(tester, ref, 5);
    expect((await doc(env, id))['arrivals']['u_demo'], first);
  });

  testWidgets('hayalet modda varış da mesafe de yazılmaz', (tester) async {
    final (:env, :ref, :id) = await start(tester, race: true);
    ref.read(settingsProvider.notifier).setGhostMode(true);
    await at(tester, ref, 2000, speed: 12);
    await at(tester, ref, 10);
    final d = await doc(env, id);
    expect(d['arrivals'], isEmpty);
    expect(d['progress'], isEmpty);
  });

  testWidgets('yarış: yoldayken mesafe/ETA yayınlanır, en sık 15 sn\'de bir; '
      'kırmızı ışıkta ETA yürüyüşe dönmez; vardıktan sonra durur', (tester) async {
    final (:env, :ref, :id) = await start(tester, race: true);
    // Harita "yürüyüş" modunda kalmış ama arabayla gidiyor.
    ref.read(settingsProvider.notifier).setMapMode(MapMode.walking);
    await at(tester, ref, 2000, speed: 12);
    var p = MeetupProgress.fromMap((await doc(env, id))['progress']['u_demo'] as Map<String, dynamic>);
    expect(p.distanceM, closeTo(2000 * roadFactor, 5));
    expect(p.etaS, closeTo(2000 * roadFactor / TravelMode.driving.averageSpeedMps, 2));

    // 5 sn sonra 300 m daha yakın: henüz yazılmaz.
    now = now.add(const Duration(seconds: 5));
    await at(tester, ref, 1700, speed: 12);
    p = MeetupProgress.fromMap((await doc(env, id))['progress']['u_demo'] as Map<String, dynamic>);
    expect(p.distanceM, closeTo(2000 * roadFactor, 5));

    // 15 sn dolunca yazılır; ışıkta durmak (hız 0) arabayla gittiğini unutturmaz.
    now = now.add(const Duration(seconds: 11));
    await at(tester, ref, 1500);
    p = MeetupProgress.fromMap((await doc(env, id))['progress']['u_demo'] as Map<String, dynamic>);
    expect(p.distanceM, closeTo(1500 * roadFactor, 5));
    expect(p.etaS, closeTo(1500 * roadFactor / TravelMode.driving.averageSpeedMps, 2));

    // Vardı: varış yazılır, artık mesafe yayınlanmaz.
    now = now.add(const Duration(seconds: 60));
    await at(tester, ref, 30);
    final d = await doc(env, id);
    expect(d['arrivals'], contains('u_demo'));
    now = now.add(const Duration(seconds: 60));
    await at(tester, ref, 400);
    p = MeetupProgress.fromMap((await doc(env, id))['progress']['u_demo'] as Map<String, dynamic>);
    expect(p.distanceM, closeTo(1500 * roadFactor, 5));
  });

  testWidgets('yarış: yol tarifi ekranı açıkken (rota ETA\'sı) kuş uçuşu tahmin yazılmaz, '
      'varış yine kaydedilir', (tester) async {
    final (:env, :ref, :id) = await start(tester, race: true);
    ActiveMeetupNavigation.enter(id);
    await at(tester, ref, 2000, speed: 12);
    expect((await doc(env, id))['progress'], isEmpty);
    await at(tester, ref, 10);
    expect((await doc(env, id))['arrivals'], contains('u_demo'));

    // Ekran kapanınca yeniden yayınlar (başka bir yarış buluşmasında).
    ActiveMeetupNavigation.leave(id);
    expect(ActiveMeetupNavigation.isOpen(id), isFalse);
  });

  testWidgets('davetli kabul etmeden varış ve mesafe yazmaz', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final id = await MeetupRepository(env.db).create(
      ownerId: 'u_ayse',
      ownerName: 'Ayşe',
      title: 'Yarış',
      point: _point,
      inviteeUids: ['u_demo'],
      duration: const Duration(hours: 2),
      race: true,
    );
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        r.watch(meetupReporterProvider);
        return const SizedBox();
      }),
      overrides: [locationSourceProvider.overrideWithValue(_QuietLocation())],
    ));
    await _settle(tester);
    await at(tester, ref, 10);
    expect((await doc(env, id))['arrivals'], isEmpty);

    // Noktadayken kabul edince hemen "vardı" sayılır.
    await MeetupRepository(env.db).respond(id, 'u_demo', true);
    await _settle(tester);
    expect((await doc(env, id))['arrivals'], contains('u_demo'));
  });
}
