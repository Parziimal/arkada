import 'dart:async';

import '../geo/geo.dart';
import '../routing/route_service.dart';

/// Navigasyonun anlık durumu.
class NavigationSnapshot {
  const NavigationSnapshot({
    this.me,
    this.target,
    this.route,
    this.remainingM,
    this.remainingS,
    this.calculating = false,
    this.arrived = false,
    this.error,
    this.lastRouteAt,
    this.nextStep,
  });

  final GeoPoint? me;
  final GeoPoint? target;
  final RouteResult? route;
  final double? remainingM;
  final double? remainingS;
  final bool calculating;
  final bool arrived;
  final String? error;
  final DateTime? lastRouteAt;
  final RouteStep? nextStep;

  bool get approximate => route?.approximate ?? false;
}

/// Uygulama içi navigasyon oturumu (WhatsApp canlı konum gibi).
///
/// - Hedef hareket ettikçe günceller ([updateTarget]).
/// - Rota şu durumlarda yeniden hesaplanır:
///   * ilk konum + hedef geldiğinde,
///   * [rerouteInterval] dolduğunda (varsayılan 30 sn),
///   * hedef son rotadan bu yana [targetMoveThresholdM] metreden fazla kaydıysa,
///   * kullanıcı rotadan [offRouteThresholdM] metreden fazla saptıysa.
/// - Kalan mesafe ve süre her konum güncellemesinde rota üzerinden hesaplanır.
class NavigationSession {
  NavigationSession({
    required this.routeService,
    required this.mode,
    this.rerouteInterval = const Duration(seconds: 30),
    this.minRerouteGap = const Duration(seconds: 8),
    this.targetMoveThresholdM = 50,
    this.offRouteThresholdM = 60,
    this.arrivalRadiusM = 30,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final RouteService routeService;
  TravelMode mode;
  final Duration rerouteInterval;
  final Duration minRerouteGap;
  final double targetMoveThresholdM;
  final double offRouteThresholdM;
  final double arrivalRadiusM;
  final DateTime Function() _clock;

  final _controller = StreamController<NavigationSnapshot>.broadcast();
  NavigationSnapshot _state = const NavigationSnapshot();
  GeoPoint? _routedTarget;
  bool _inFlight = false;
  Timer? _timer;

  Stream<NavigationSnapshot> get stream => _controller.stream;
  NavigationSnapshot get state => _state;

  void start() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _maybeReroute());
  }

  void _emit(NavigationSnapshot s) {
    _state = s;
    if (!_controller.isClosed) _controller.add(s);
  }

  NavigationSnapshot _copy({
    GeoPoint? me,
    GeoPoint? target,
    RouteResult? route,
    double? remainingM,
    double? remainingS,
    bool? calculating,
    bool? arrived,
    String? error,
    bool clearError = false,
    DateTime? lastRouteAt,
    RouteStep? nextStep,
  }) =>
      NavigationSnapshot(
        me: me ?? _state.me,
        target: target ?? _state.target,
        route: route ?? _state.route,
        remainingM: remainingM ?? _state.remainingM,
        remainingS: remainingS ?? _state.remainingS,
        calculating: calculating ?? _state.calculating,
        arrived: arrived ?? _state.arrived,
        error: clearError ? null : (error ?? _state.error),
        lastRouteAt: lastRouteAt ?? _state.lastRouteAt,
        nextStep: nextStep ?? _state.nextStep,
      );

  Future<void> updateMe(GeoPoint me) async {
    _emit(_recompute(_copy(me: me)));
    await _maybeReroute();
  }

  Future<void> updateTarget(GeoPoint target) async {
    _emit(_recompute(_copy(target: target)));
    await _maybeReroute();
  }

  Future<void> setMode(TravelMode m) async {
    if (m == mode) return;
    mode = m;
    await reroute();
  }

  NavigationSnapshot _recompute(NavigationSnapshot s) {
    final me = s.me;
    final target = s.target;
    if (me == null || target == null) return s;
    final direct = haversineMeters(me, target);
    final arrived = direct <= arrivalRadiusM;
    final route = s.route;
    if (route == null) {
      return NavigationSnapshot(
        me: me,
        target: target,
        calculating: s.calculating,
        arrived: arrived,
        error: s.error,
        remainingM: direct,
        remainingS: direct / mode.averageSpeedMps,
      );
    }
    final rem = route.remainingFrom(me);
    // Hedef rotanın sonundan uzaklaştıysa o farkı da ekle.
    final tail = haversineMeters(route.points.last, target);
    final speed = route.durationS > 0 && route.distanceM > 0
        ? route.distanceM / route.durationS
        : mode.averageSpeedMps;
    RouteStep? next;
    for (final step in route.steps) {
      if (haversineMeters(me, step.location) > 15) {
        // ilk henüz geçilmemiş adım (kabaca): rota üzerinde öndeki adım
        final stepRem = route.remainingFrom(step.location).distanceM;
        if (stepRem < rem.distanceM) {
          next = step;
          break;
        }
      }
    }
    return NavigationSnapshot(
      me: me,
      target: target,
      route: route,
      calculating: s.calculating,
      arrived: arrived,
      error: s.error,
      lastRouteAt: s.lastRouteAt,
      remainingM: arrived ? direct : rem.distanceM + tail,
      remainingS: arrived ? 0 : (rem.distanceM + tail) / speed,
      nextStep: next,
    );
  }

  bool needsReroute() {
    final me = _state.me;
    final target = _state.target;
    if (me == null || target == null || _state.arrived) return false;
    final route = _state.route;
    if (route == null) return true;
    final now = _clock();
    final last = _state.lastRouteAt;
    if (last != null && now.difference(last) < minRerouteGap) return false;
    if (last == null || now.difference(last) >= rerouteInterval) return true;
    if (_routedTarget != null &&
        haversineMeters(_routedTarget!, target) > targetMoveThresholdM) {
      return true;
    }
    if (!route.approximate &&
        distanceToPolylineMeters(me, route.points) > offRouteThresholdM) {
      return true;
    }
    return false;
  }

  Future<void> _maybeReroute() async {
    if (needsReroute()) await reroute();
  }

  Future<void> reroute() async {
    final me = _state.me;
    final target = _state.target;
    if (me == null || target == null || _inFlight) return;
    _inFlight = true;
    _emit(_copy(calculating: true));
    try {
      final r = await routeService.route(me, target, mode);
      _routedTarget = target;
      _emit(_recompute(NavigationSnapshot(
        me: _state.me,
        target: _state.target,
        route: r,
        lastRouteAt: _clock(),
      )));
    } catch (e) {
      _emit(_copy(calculating: false, error: e.toString(), lastRouteAt: _clock()));
    } finally {
      _inFlight = false;
    }
  }

  void dispose() {
    _timer?.cancel();
    _controller.close();
  }
}
