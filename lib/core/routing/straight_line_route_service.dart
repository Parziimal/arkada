import '../geo/geo.dart';
import 'route_service.dart';

/// Anahtar yoksa / servis erişilemezse: düz çizgi + mesafe + tahmini süre.
class StraightLineRouteService implements RouteService {
  const StraightLineRouteService();

  /// Yol ağı düz çizgiden uzundur; kaba bir düzeltme katsayısı.
  static const double detourFactor = 1.3;

  @override
  String get name => 'straight';

  @override
  Future<RouteResult> route(GeoPoint from, GeoPoint to, TravelMode mode) async {
    final distance = haversineMeters(from, to) * detourFactor;
    return RouteResult(
      points: [from, to],
      distanceM: distance,
      durationS: distance / mode.averageSpeedMps,
      provider: name,
      approximate: true,
    );
  }
}
