import 'package:arkada_takip/core/geo/geo.dart';
import 'package:arkada_takip/core/navigation/navigation_session.dart';
import 'package:arkada_takip/core/routing/route_service.dart';
import 'package:arkada_takip/core/routing/straight_line_route_service.dart';
import 'package:flutter_test/flutter_test.dart';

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

  test('periyodik yeniden hesaplama (30 sn)', () async {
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
}
