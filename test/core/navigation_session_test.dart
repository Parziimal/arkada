import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/navigation/navigation_session.dart';
import 'package:arkada/core/routing/route_service.dart';
import 'package:arkada/core/routing/straight_line_route_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Üç seçenek öneren sahte servis (ilk en kısa).
class OptionsRouteService implements AlternativesRouteService {
  int routeCalls = 0;
  int optionCalls = 0;
  @override
  String get name => 'options';
  @override
  Future<RouteResult> route(GeoPoint from, GeoPoint to, TravelMode mode) {
    routeCalls++;
    return const StraightLineRouteService().route(from, to, mode);
  }

  @override
  Future<List<RouteResult>> routes(
    GeoPoint from,
    GeoPoint to,
    TravelMode mode, {
    int count = 3,
  }) async {
    optionCalls++;
    final base = await const StraightLineRouteService().route(from, to, mode);
    return [
      for (var i = 0; i < 3; i++)
        RouteResult(
          points: base.points,
          distanceM: base.distanceM * (1 + i * 0.2),
          durationS: base.durationS * (1 + i * 0.2),
          provider: 'fake$i',
        ),
    ];
  }
}

class CountingRouteService implements RouteService {
  int calls = 0;
  @override
  String get name => 'count';
  @override
  Future<RouteResult> route(GeoPoint from, GeoPoint to, TravelMode mode) {
    calls++;
    return const StraightLineRouteService().route(from, to, mode);
  }
}

void main() {
  const me = GeoPoint(40.9876, 29.0287);
  late DateTime now;
  late CountingRouteService svc;
  late NavigationSession nav;

  setUp(() {
    now = DateTime(2026, 1, 1, 12);
    svc = CountingRouteService();
    nav = NavigationSession(
      routeService: svc,
      mode: TravelMode.walking,
      clock: () => now,
    );
  });

  tearDown(() => nav.dispose());

  test('konum ve hedef gelince rota hesaplanır, kalan mesafe/ETA verilir', () async {
    await nav.updateMe(me);
    expect(svc.calls, 0);
    await nav.updateTarget(offsetPoint(me, 0, 800));
    expect(svc.calls, 1);
    final s = nav.state;
    expect(s.route, isNotNull);
    expect(s.remainingM, greaterThan(800));
    expect(s.remainingS, greaterThan(0));
    expect(s.arrived, isFalse);
  });

  test('hedef 50 m+ kayınca yeniden hesaplanır (canlı konum)', () async {
    await nav.updateMe(me);
    await nav.updateTarget(offsetPoint(me, 0, 800));
    now = now.add(const Duration(seconds: 10));
    await nav.updateTarget(offsetPoint(me, 0, 820)); // 20 m: gerek yok
    expect(svc.calls, 1);
    await nav.updateTarget(offsetPoint(me, 0, 900)); // 100 m
    expect(svc.calls, 2);
  });

  test('periyodik yeniden hesaplama: yaklaşık rotada 30 sn', () async {
    await nav.updateMe(me);
    await nav.updateTarget(offsetPoint(me, 0, 800));
    now = now.add(const Duration(seconds: 20));
    await nav.updateMe(offsetPoint(me, 0, 10));
    expect(svc.calls, 1);
    now = now.add(const Duration(seconds: 15));
    await nav.updateMe(offsetPoint(me, 0, 20));
    expect(svc.calls, 2);
  });

  test('hedefe 30 m yaklaşınca varıldı', () async {
    await nav.updateMe(me);
    await nav.updateTarget(offsetPoint(me, 0, 20));
    expect(nav.state.arrived, isTrue);
  });

  test('mod değişince rota yeniden hesaplanır', () async {
    await nav.updateMe(me);
    await nav.updateTarget(offsetPoint(me, 0, 2000));
    final walkEta = nav.state.remainingS!;
    await nav.setMode(TravelMode.driving);
    expect(svc.calls, 2);
    expect(nav.state.remainingS, lessThan(walkEta));
  });

  test('ilk rotada seçenekler gelir; seçilen rota süre dolunca değişmez', () async {
    final opt = OptionsRouteService();
    final n = NavigationSession(
      routeService: opt,
      mode: TravelMode.walking,
      clock: () => now,
    );
    addTearDown(n.dispose);
    await n.updateMe(me);
    await n.updateTarget(offsetPoint(me, 0, 1500));
    expect(opt.optionCalls, 1);
    expect(n.state.alternatives, hasLength(3));
    expect(n.state.route!.provider, 'fake0');
    n.selectRoute(2);
    expect(n.state.routeIndex, 2);
    expect(n.state.route!.provider, 'fake2');
    expect(n.state.route!.durationS, greaterThan(n.state.alternatives[0].durationS));
    // 30 sn sonra: seçim korunur (en hızlıya dönülmez).
    now = now.add(const Duration(seconds: 40));
    await n.updateMe(offsetPoint(me, 0, 5));
    expect(opt.routeCalls, 0);
    expect(n.state.route!.provider, 'fake2');
    // Ulaşım şekli değişince seçenekler yeniden istenir.
    await n.setMode(TravelMode.driving);
    expect(opt.optionCalls, 2);
    expect(n.state.routeIndex, 0);
  });

  test('seçenek yoksa periyodik yeniden hesaplama tek rota ister ve seçenekleri kaldırır', () async {
    final opt = OptionsRouteService();
    final n = NavigationSession(
      routeService: opt,
      mode: TravelMode.walking,
      clock: () => now,
    );
    addTearDown(n.dispose);
    await n.updateMe(me);
    await n.updateTarget(offsetPoint(me, 0, 1500));
    // Gerçek rotada 30 sn'de bir değil, 2 dk'da bir (D60).
    now = now.add(const Duration(seconds: 40));
    await n.updateMe(offsetPoint(me, 0, 5));
    expect(opt.routeCalls, 0);
    expect(n.state.alternatives, hasLength(3));
    now = now.add(const Duration(seconds: 81));
    await n.updateMe(offsetPoint(me, 0, 10));
    expect(opt.routeCalls, 1);
    expect(n.state.alternatives, isEmpty);
  });

  test('gerçek rotada rotadan sapınca 2 dk beklemeden yeniden hesaplanır', () async {
    final opt = OptionsRouteService();
    final n = NavigationSession(
      routeService: opt,
      mode: TravelMode.walking,
      clock: () => now,
    );
    addTearDown(n.dispose);
    await n.updateMe(me);
    await n.updateTarget(offsetPoint(me, 0, 1500));
    now = now.add(const Duration(seconds: 20));
    expect(n.offRouteReroutes, 0);
    await n.updateMe(offsetPoint(me, 90, 120)); // rotanın 120 m yanı
    expect(opt.routeCalls, 1);
    // Ekran "Rota yeniden hesaplandı" desin diye sayılır (D119).
    expect(n.offRouteReroutes, 1);
  });

  test('süre dolunca yapılan sessiz hesaplama "rotadan çıktın" sayılmaz (D119)', () async {
    final opt = OptionsRouteService();
    final n = NavigationSession(
      routeService: opt,
      mode: TravelMode.walking,
      clock: () => now,
    );
    addTearDown(n.dispose);
    await n.updateMe(me);
    await n.updateTarget(offsetPoint(me, 0, 1500));
    now = now.add(const Duration(minutes: 3));
    await n.updateMe(offsetPoint(me, 0, 20)); // rota üstünde
    expect(opt.routeCalls, 1);
    expect(n.offRouteReroutes, 0);
  });

  test('sıradaki adıma rota boyunca kalan metre (D119)', () async {
    final target = offsetPoint(me, 0, 1000);
    final route = RouteResult(
      points: [me, offsetPoint(me, 0, 400), target],
      distanceM: 1000,
      durationS: 700,
      provider: 'fake',
      steps: [
        RouteStep(instruction: 'Kuzeye', distanceM: 400, location: me),
        RouteStep(
          instruction: 'Sağa dön',
          distanceM: 600,
          location: offsetPoint(me, 0, 400),
          maneuver: Maneuver.right,
        ),
      ],
    );
    final n = NavigationSession(
      routeService: _FixedRoute(route),
      mode: TravelMode.walking,
      clock: () => now,
    );
    addTearDown(n.dispose);
    await n.updateMe(me);
    await n.updateTarget(target);
    expect(n.state.nextStep?.instruction, 'Sağa dön');
    expect(n.state.nextStepM, closeTo(400, 2));
    await n.updateMe(offsetPoint(me, 0, 150));
    expect(n.state.nextStepM, closeTo(250, 2));
  });
}

class _FixedRoute implements RouteService {
  _FixedRoute(this.result);

  final RouteResult result;

  @override
  String get name => 'fixed';

  @override
  Future<RouteResult> route(GeoPoint from, GeoPoint to, TravelMode mode) async => result;
}
