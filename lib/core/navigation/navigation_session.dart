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
    this.nextStepM,
    this.alternatives = const [],
    this.routeIndex = 0,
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

  /// [nextStep]'e rota boyunca kalan metre (D119).
  final double? nextStepM;

  /// Rota seçenekleri (Google Maps'teki gibi). İlk hesaplamada ve ulaşım
  /// şekli değişince dolar; yol üstünde yeniden hesaplanınca boşalır.
  final List<RouteResult> alternatives;

  /// [alternatives] içinde seçili rota.
  final int routeIndex;

  bool get approximate => route?.approximate ?? false;
}

/// Uygulama içi navigasyon oturumu (WhatsApp canlı konum gibi).
///
/// - Hedef hareket ettikçe günceller ([updateTarget]).
/// - Rota şu durumlarda yeniden hesaplanır:
///   * ilk konum + hedef geldiğinde,
///   * süre dolduğunda: yaklaşık (düz çizgi) rotada [rerouteInterval]
///     (30 sn; gerçek rota servisi geri geldi mi diye), gerçek rotada
///     [exactRerouteInterval] (2 dk). Gerçek rotada kalan mesafe/süre zaten
///     her konumda telefonda hesaplanıyor; sık yeniden istemek yalnız ağ,
///     pil ve rota servisi kotası harcıyordu (D60).
///   * hedef son rotadan bu yana [targetMoveThresholdM] metreden fazla kaydıysa,
///   * kullanıcı rotadan [offRouteThresholdM] metreden fazla saptıysa.
/// - Kalan mesafe ve süre her konum güncellemesinde rota üzerinden hesaplanır.
class NavigationSession {
  NavigationSession({
    required this.routeService,
    required this.mode,
    this.rerouteInterval = const Duration(seconds: 30),
    this.exactRerouteInterval = const Duration(minutes: 2),
    this.minRerouteGap = const Duration(seconds: 8),
    this.targetMoveThresholdM = 50,
    this.offRouteThresholdM = 60,
    this.arrivalRadiusM = 30,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final RouteService routeService;
  TravelMode mode;
  final Duration rerouteInterval;
  final Duration exactRerouteInterval;
  final Duration minRerouteGap;
  final double targetMoveThresholdM;
  final double offRouteThresholdM;
  final double arrivalRadiusM;
  final DateTime Function() _clock;

  final _controller = StreamController<NavigationSnapshot>.broadcast();
  NavigationSnapshot _state = const NavigationSnapshot();
  GeoPoint? _routedTarget;
  bool _inFlight = false;

  /// Kullanıcı bir alternatif seçtiyse süre dolunca en hızlıya geri dönülmez;
  /// yalnızca rotadan çıkınca ya da hedef taşınınca yeniden hesaplanır.
  bool _pinnedChoice = false;
  Timer? _timer;

  Stream<NavigationSnapshot> get stream => _controller.stream;
  NavigationSnapshot get state => _state;

  /// Rotadan çıkıldığı için yapılan yeniden hesaplamaların sayısı. Ekran
  /// artışı görünce "Rota yeniden hesaplandı" der (D119); süre dolunca ya da
  /// hedef taşınınca yapılan sessiz hesaplamalar sayılmaz.
  int get offRouteReroutes => _offRouteReroutes;
  int _offRouteReroutes = 0;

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
    double? nextStepM,
    List<RouteResult>? alternatives,
    int? routeIndex,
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
        nextStepM: nextStepM ?? _state.nextStepM,
        alternatives: alternatives ?? _state.alternatives,
        routeIndex: routeIndex ?? _state.routeIndex,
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
    _pinnedChoice = false;
    await reroute(withAlternatives: true);
  }

  /// Rota seçeneklerinden birini seçer.
  void selectRoute(int index) {
    final alts = _state.alternatives;
    if (index < 0 || index >= alts.length || index == _state.routeIndex) return;
    _pinnedChoice = true;
    _emit(_recompute(NavigationSnapshot(
      me: _state.me,
      target: _state.target,
      route: alts[index],
      lastRouteAt: _state.lastRouteAt,
      alternatives: alts,
      routeIndex: index,
    )));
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
        alternatives: s.alternatives,
        routeIndex: s.routeIndex,
      );
    }
    final rem = route.remainingFrom(me);
    // Hedef rotanın sonundan uzaklaştıysa o farkı da ekle.
    final tail = haversineMeters(route.points.last, target);
    final speed = route.durationS > 0 && route.distanceM > 0
        ? route.distanceM / route.durationS
        : mode.averageSpeedMps;
    // Sıradaki adım: rota boyunca benden en az 15 m ilerideki ilk adım.
    // Eskiden "en yakın düğüm"e göre bakılıyordu; iki düğüm arasında, geride
    // kalan adım ("Kuzeye ilerleyin") yeniden sıradaki sanılıyordu (D117).
    final myAlong = alongPolylineMeters(me, route.points);
    RouteStep? next;
    double? nextM;
    for (final step in route.steps) {
      final along = alongPolylineMeters(step.location, route.points);
      if (along > myAlong + 15) {
        next = step;
        nextM = along - myAlong;
        break;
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
      nextStepM: nextM,
      alternatives: s.alternatives,
      routeIndex: s.routeIndex,
    );
  }

  /// Gerçek rotadan [offRouteThresholdM] metreden fazla sapıldı mı?
  bool get _offRoute {
    final me = _state.me;
    final route = _state.route;
    return me != null &&
        route != null &&
        !route.approximate &&
        distanceToPolylineMeters(me, route.points) > offRouteThresholdM;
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
    if (last == null) return true;
    final interval = route.approximate ? rerouteInterval : exactRerouteInterval;
    if (!_pinnedChoice && now.difference(last) >= interval) return true;
    if (_routedTarget != null &&
        haversineMeters(_routedTarget!, target) > targetMoveThresholdM) {
      return true;
    }
    return _offRoute;
  }

  Future<void> _maybeReroute() async {
    if (!needsReroute()) return;
    final off = _offRoute;
    await reroute(withAlternatives: _state.route == null, offRoute: off);
  }

  /// Rotayı yeniden hesaplar. [withAlternatives]: seçenekler de istenir (ilk
  /// hesaplama, ulaşım şekli değişimi). Yol üstündeki yeniden hesaplama tek
  /// rota ister ve seçenekleri kaldırır (başlangıç noktası değişti).
  ///
  /// [offRoute]: rotadan çıkıldığı için; başarılı olursa [offRouteReroutes]
  /// artar.
  Future<void> reroute({bool withAlternatives = false, bool offRoute = false}) async {
    final me = _state.me;
    final target = _state.target;
    if (me == null || target == null || _inFlight) return;
    _inFlight = true;
    _emit(_copy(calculating: true));
    try {
      final options = withAlternatives
          ? await routeOptions(routeService, me, target, mode)
          : [await routeService.route(me, target, mode)];
      _routedTarget = target;
      if (!withAlternatives) _pinnedChoice = false;
      if (offRoute) _offRouteReroutes++;
      _emit(_recompute(NavigationSnapshot(
        me: _state.me,
        target: _state.target,
        route: options.first,
        lastRouteAt: _clock(),
        alternatives: options.length > 1 ? options : const [],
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
