// D115: "Bugün" — günün rotası ve durakları yalnız telefonda, 7 gün.
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/day_history.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/data/models/my_place.dart';
import 'package:arkada/features/settings/day_history_screen.dart';
import 'package:arkada/state/day_history.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/places.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/state/settings_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/helpers.dart';

const _home = GeoPoint(40.9876, 29.0287);

class _Quiet implements LocationSource {
  @override
  Future<LocationAccess> checkAccess() async => LocationAccess.whileInUse;
  @override
  Future<LocationAccess> requestAccess({bool background = false}) async =>
      LocationAccess.whileInUse;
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

LocationSample _s(GeoPoint p, DateTime t, {double accuracy = 10}) =>
    LocationSample(point: p, time: t, accuracyM: accuracy);

Future<void> _settle(WidgetTester tester, [int rounds = 6]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Bugün saat [h]:[m] (yerel).
DateTime _at(int h, [int m = 0]) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day, h, m);
}

/// Evde 08:00–08:30, 1 km yürüyüş, işte 09:00–12:00 (arada örnek yok:
/// hareketsizken konum akışı susar), sonra 12:05'te yola çıkış.
List<TrackPoint> _day() {
  final work = offsetMeters(_home, 0, 1000);
  return [
    TrackPoint(_at(8), _home),
    TrackPoint(_at(8, 10), offsetMeters(_home, 10, 5)),
    TrackPoint(_at(8, 20), offsetMeters(_home, -8, 12)),
    TrackPoint(_at(8, 30), offsetMeters(_home, 0, 20)),
    for (var i = 1; i <= 24; i++)
      TrackPoint(_at(8, 30).add(Duration(seconds: 60 * i)), offsetMeters(_home, 0, 20 + i * 40.0)),
    TrackPoint(_at(9), work),
    TrackPoint(_at(12), offsetMeters(work, 30, 0)),
    TrackPoint(_at(12, 5), offsetMeters(work, 400, 0)),
  ];
}

void main() {
  group('kayıt kuralları', () {
    final t0 = DateTime(2026, 12, 14, 9);
    final last = TrackPoint(t0, _home);

    test('ilk iyi örnek alınır, kötü doğruluk hiç alınmaz', () {
      expect(DayHistory.shouldRecord(null, _s(_home, t0)), isTrue);
      expect(DayHistory.shouldRecord(null, _s(_home, t0, accuracy: 150)), isFalse);
    });

    test('40 m ve 15 sn; hızlıyken 500 m; kıpırdamadan 10 dk', () {
      bool rec(double north, int secs) =>
          DayHistory.shouldRecord(last, _s(offsetMeters(_home, 0, north), t0.add(Duration(seconds: secs))));
      expect(rec(20, 60), isFalse, reason: 'yerinde oynayan GPS');
      expect(rec(45, 10), isFalse, reason: 'araçta her saniye nokta olmasın');
      expect(rec(45, 15), isTrue);
      expect(rec(600, 5), isTrue, reason: 'hızlıyken köşeler kaybolmasın');
      expect(rec(0, 9 * 60), isFalse);
      expect(rec(0, 10 * 60), isTrue, reason: 'duraktaki süre görünsün');
      expect(rec(100, 0), isFalse);
      expect(rec(100, -30), isFalse, reason: 'geriye giden saat');
    });

    test('metin: gidip gelir, bozuk parça atlanır', () {
      final pts = [
        TrackPoint(DateTime.fromMillisecondsSinceEpoch(1765700000000), const GeoPoint(41.01234, 28.97654)),
        TrackPoint(DateTime.fromMillisecondsSinceEpoch(1765700060000), const GeoPoint(-33.5, 151.25)),
      ];
      expect(DayHistory.decode(DayHistory.encode(pts)), pts);
      expect(DayHistory.decode('1765700000,41.1,29.1;bozuk;1,2;x,1,2;1765700100,91,0;1765700200,41.2,29.2'), [
        TrackPoint(DateTime.fromMillisecondsSinceEpoch(1765700000000), const GeoPoint(41.1, 29.1)),
        TrackPoint(DateTime.fromMillisecondsSinceEpoch(1765700200000), const GeoPoint(41.2, 29.2)),
      ]);
      expect(DayHistory.decode(null), isEmpty);
      expect(DayHistory.decode(''), isEmpty);
    });

    test('7 gün: bugün ve önceki 6 gün kalır', () {
      final now = DateTime(2026, 12, 14, 0, 5);
      expect(DayHistory.dayKey(now), '2026-12-14');
      expect(DayHistory.expired('2026-12-14', now), isFalse);
      expect(DayHistory.expired('2026-12-08', now), isFalse);
      expect(DayHistory.expired('2026-12-07', now), isTrue);
      expect(DayHistory.expired('2025-12-14', now), isTrue);
      expect(DayHistory.expired('bozuk', now), isTrue);
      expect(DayHistory.expired('2027-01-20', now), isTrue, reason: 'ileri alınmış saat');
      // Ay ve yıl geçişi.
      expect(DayHistory.expired('2026-12-31', DateTime(2027, 1, 6)), isFalse);
      expect(DayHistory.expired('2026-12-30', DateTime(2027, 1, 6)), isTrue);
    });

    test('özet: evde ve işte durak, yürünen yol; sıçrama sayılmaz', () {
      final pts = _day();
      final s = DayHistory.summarize(pts, {PlaceKind.home: _home});
      expect(s.stops, hasLength(2));
      expect(s.stops[0].place, PlaceKind.home);
      expect(s.stops[0].start, _at(8));
      expect(s.stops[0].end, _at(8, 31));
      expect(s.stops[1].place, isNull, reason: 'iş kayıtlı değil');
      // Evden çıkış yürüyüşü durağa sayılmaz (08:32'de 100 m uzakta).
      // Yürürken geçilen noktalar durağa sayılmaz: işe 08:54'te varılmış.
      expect(s.stops[1].start, _at(8, 54));
      expect(s.stops[1].end, _at(12));
      expect(haversineMeters(s.stops[1].center, offsetMeters(_home, 0, 1000)), lessThan(15));
      expect(s.distanceM, inInclusiveRange(1300, 1600));

      // Bir dakikada 100 km: GPS hatası ya da uçak, mesafeye eklenmez.
      final jump = [...pts, TrackPoint(_at(12, 6), offsetMeters(_home, 100000, 0))];
      expect(DayHistory.summarize(jump, const {}).distanceM, closeTo(s.distanceM, 1));
      expect(DayHistory.summarize(const [], const {}).stops, isEmpty);
    });
  });

  group('telefonda saklama', () {
    late TestEnv env;
    late WidgetRef ref;

    Future<void> pump(WidgetTester tester, {Widget? child}) async {
      await tester.pumpWidget(env.wrap(
        Consumer(builder: (context, r, _) {
          ref = r;
          r.watch(currentUidProvider);
          r.watch(dayHistoryProvider);
          return child ?? const SizedBox();
        }),
        overrides: [locationSourceProvider.overrideWithValue(_Quiet())],
      ));
      await _settle(tester);
    }

    String todayKey() => DayHistoryNotifier.dayPrefix('u_demo') + DayHistory.dayKey(DateTime.now());

    setUp(() async {
      env = await TestEnv.create();
      await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    });

    testWidgets('varsayılan kapalı: hiçbir şey kaydedilmez', (tester) async {
      await pump(tester);
      final tracker = ref.read(locationTrackerProvider.notifier);
      await tester.runAsync(() => tracker.injectSample(_s(_home, DateTime.now())));
      await _settle(tester);
      expect(ref.read(dayHistoryProvider).days, isEmpty);
      expect(env.prefs.getKeys().where((k) => k.startsWith('history.')), isEmpty);
    });

    testWidgets('açınca yalnız telefona yazılır; dakikada bir, arada biriken '
        'flush ile; hayalet modda durur', (tester) async {
      await pump(tester);
      ref.read(dayHistoryProvider.notifier).setEnabled(true);
      expect(env.prefs.getBool(DayHistoryNotifier.onKey('u_demo')), isTrue);
      final tracker = ref.read(locationTrackerProvider.notifier);
      final t0 = DateTime.now().subtract(const Duration(minutes: 5));
      Future<void> at(GeoPoint p, Duration after) async {
        await tester.runAsync(() => tracker.injectSample(_s(p, t0.add(after))));
        await _settle(tester, 2);
      }

      await at(_home, Duration.zero);
      expect(DayHistory.decode(env.prefs.getString(todayKey())), hasLength(1), reason: 'ilk nokta hemen');

      await at(offsetMeters(_home, 0, 50), const Duration(seconds: 20));
      expect(ref.read(dayHistoryProvider).days.values.single, hasLength(2));
      expect(DayHistory.decode(env.prefs.getString(todayKey())), hasLength(1), reason: 'yazım dakikada bir');
      expect(ref.read(dayHistoryProvider.notifier).debugHasPending, isTrue);

      await at(offsetMeters(_home, 0, 100), const Duration(seconds: 70));
      expect(DayHistory.decode(env.prefs.getString(todayKey())), hasLength(3));

      await at(offsetMeters(_home, 0, 150), const Duration(seconds: 90));
      ref.read(dayHistoryProvider.notifier).flush();
      expect(DayHistory.decode(env.prefs.getString(todayKey())), hasLength(4));

      ref.read(settingsProvider.notifier).setGhostMode(true);
      await _settle(tester, 2);
      await at(offsetMeters(_home, 0, 400), const Duration(minutes: 3));
      ref.read(dayHistoryProvider.notifier).flush();
      expect(DayHistory.decode(env.prefs.getString(todayKey())), hasLength(4), reason: 'hayalet modda kayıt yok');

      // Sunucudaki konum belgesinde geçmiş yok: tek, son konum.
      final loc = await tester.runAsync(() async => (await env.db.doc('locations/u_demo').get()).exists);
      expect(loc, isFalse, reason: 'hayalet mod konumu da sildi');
    });

    testWidgets('açılışta 7 günden eskisi silinir; kapatınca hepsi gider', (tester) async {
      final now = DateTime.now();
      String key(int daysAgo) => DayHistoryNotifier.dayPrefix('u_demo') +
          DayHistory.dayKey(DateTime(now.year, now.month, now.day - daysAgo, 12));
      const one = '1765700000,41.00000,29.00000';
      await env.prefs.setBool(DayHistoryNotifier.onKey('u_demo'), true);
      for (final d in [0, 1, 6, 7, 30]) {
        await env.prefs.setString(key(d), one);
      }
      // Başka hesabın geçmişine dokunulmaz.
      await env.prefs.setString('${DayHistoryNotifier.dayPrefix('u_other')}2000-01-01', one);
      await pump(tester);
      final h = ref.read(dayHistoryProvider);
      expect(h.enabled, isTrue);
      expect(h.days, hasLength(3));
      expect(env.prefs.getString(key(6)), isNotNull);
      expect(env.prefs.getString(key(7)), isNull);
      expect(env.prefs.getString(key(30)), isNull);

      ref.read(dayHistoryProvider.notifier).setEnabled(false);
      expect(env.prefs.getKeys().where((k) => k.startsWith('history.u_demo.')), isEmpty);
      expect(env.prefs.getString('${DayHistoryNotifier.dayPrefix('u_other')}2000-01-01'), one);
    });
  });

  group('ekran', () {
    testWidgets('rota çizimi, özet ve duraklar; dün; sil', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final env = await TestEnv.create();
      await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
      await env.prefs.setBool(DayHistoryNotifier.onKey('u_demo'), true);
      await env.prefs.setString(MyPlaces.keyFor('u_demo'), encodePlaces({PlaceKind.home: _home}));
      final now = DateTime.now();
      final prefix = DayHistoryNotifier.dayPrefix('u_demo');
      await env.prefs.setString(prefix + DayHistory.dayKey(now), DayHistory.encode(_day()));
      final yesterday = DateTime(now.year, now.month, now.day - 1, 18);
      await env.prefs.setString(prefix + DayHistory.dayKey(yesterday), DayHistory.encode([
        TrackPoint(yesterday, _home),
        TrackPoint(yesterday.add(const Duration(minutes: 2)), offsetMeters(_home, 200, 0)),
      ]));
      await tester.pumpWidget(env.wrap(
        const DayHistoryScreen(),
        overrides: [locationSourceProvider.overrideWithValue(_Quiet())],
      ));
      await _settle(tester);

      expect(tester.widget<SwitchListTile>(find.byKey(const Key('history-switch'))).value, isTrue);
      expect(find.byKey(const Key('history-sketch')), findsOneWidget);
      final summary = tester.widget<Text>(find.byKey(const Key('history-summary'))).data!;
      expect(summary, matches(RegExp(r'^1\.[3-6] km · 2 stops$')));
      expect(find.bySemanticsLabel('Route drawing: $summary'), findsOneWidget);
      final home = find.byKey(const Key('history-stop-0'));
      expect(find.descendant(of: home, matching: find.text('Home')), findsOneWidget);
      expect(find.descendant(of: home, matching: find.textContaining('8:00')), findsOneWidget);
      final work = find.byKey(const Key('history-stop-1'));
      expect(find.descendant(of: work, matching: find.text('Stop')), findsOneWidget);
      expect(find.descendant(of: work, matching: find.textContaining('3 h')), findsOneWidget);

      await tester.tap(find.text('Yesterday'));
      await _settle(tester, 2);
      expect(tester.widget<Text>(find.byKey(const Key('history-summary'))).data, '200 m · no stops');

      await tester.tap(find.byKey(const Key('history-clear')));
      await tester.pumpAndSettle();
      expect(find.text('Delete your history?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('history-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('History deleted'), findsOneWidget);
      expect(find.byKey(const Key('history-empty')), findsOneWidget);
      expect(find.text('Yesterday'), findsNothing);
      expect(env.prefs.getKeys().where((k) => k.startsWith(prefix)), isEmpty);
      expect(tester.widget<SwitchListTile>(find.byKey(const Key('history-switch'))).value, isTrue,
          reason: 'silmek kaydı kapatmaz');
    });

    testWidgets('kapatırken onay ister; vazgeçince bir şey değişmez', (tester) async {
      final env = await TestEnv.create(locale: 'tr');
      await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
      await env.prefs.setBool(DayHistoryNotifier.onKey('u_demo'), true);
      final key = DayHistoryNotifier.dayPrefix('u_demo') + DayHistory.dayKey(DateTime.now());
      await env.prefs.setString(key, DayHistory.encode(_day()));
      await tester.pumpWidget(env.wrap(
        const DayHistoryScreen(),
        locale: 'tr',
        overrides: [locationSourceProvider.overrideWithValue(_Quiet())],
      ));
      await _settle(tester);
      expect(find.text('Bugün'), findsWidgets);

      await tester.tap(find.byKey(const Key('history-switch')));
      await tester.pumpAndSettle();
      expect(find.text('Günün rotası kapatılsın mı?'), findsOneWidget);
      await tester.tap(find.text('İptal'));
      await tester.pumpAndSettle();
      expect(env.prefs.getString(key), isNotNull);

      await tester.tap(find.byKey(const Key('history-switch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('history-confirm')));
      await tester.pumpAndSettle();
      expect(env.prefs.getString(key), isNull);
      expect(env.prefs.getBool(DayHistoryNotifier.onKey('u_demo')), isNull);
      expect(tester.widget<SwitchListTile>(find.byKey(const Key('history-switch'))).value, isFalse);
      expect(find.byKey(const Key('history-sketch')), findsNothing);

      // Yeniden açmak onay istemez; boş gün yazısı görünür.
      await tester.tap(find.byKey(const Key('history-switch')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('history-empty')), findsOneWidget);
    });
  });
}
