import '../geo/geo.dart';

/// Ulaşım şekli.
enum TravelMode {
  walking,
  driving;

  /// Düz çizgi tahmini için ortalama hız (m/s).
  double get averageSpeedMps => switch (this) {
        TravelMode.walking => 5 / 3.6, // 5 km/s
        TravelMode.driving => 40 / 3.6, // şehir içi ortalama 40 km/s
      };
}

/// Bir manevra/talimat (varsa).
class RouteStep {
  const RouteStep({
    required this.instruction,
    required this.distanceM,
    required this.location,
  });

  final String instruction;
  final double distanceM;
  final GeoPoint location;
}

/// Rota hesaplama sonucu.
class RouteResult {
  const RouteResult({
    required this.points,
    required this.distanceM,
    required this.durationS,
    required this.provider,
    this.steps = const [],
    this.approximate = false,
  });

  /// Rota çizgisi (başlangıçtan hedefe).
  final List<GeoPoint> points;
  final double distanceM;
  final double durationS;

  /// Hangi servis üretti: `ors`, `osrm`, `straight` ...
  final String provider;
  final List<RouteStep> steps;

  /// Gerçek yol ağı yerine düz çizgi tahmini ise true.
  final bool approximate;

  /// Kullanıcı rota üzerinde ilerledikçe kalan mesafe/süreyi kabaca hesaplar.
  ({double distanceM, double durationS}) remainingFrom(GeoPoint current) {
    if (points.length < 2) {
      final d = points.isEmpty ? 0.0 : haversineMeters(current, points.last);
      return (distanceM: d, durationS: distanceM == 0 ? 0 : d / _speed);
    }
    // En yakın düğümü bul, oradan sonrasını topla.
    var bestIdx = 0;
    var bestDist = double.infinity;
    for (var i = 0; i < points.length; i++) {
      final d = haversineMeters(current, points[i]);
      if (d < bestDist) {
        bestDist = d;
        bestIdx = i;
      }
    }
    final rest = polylineLengthMeters(points.sublist(bestIdx)) + bestDist;
    return (distanceM: rest, durationS: rest / _speed);
  }

  double get _speed =>
      durationS <= 0 || distanceM <= 0 ? 1.4 : distanceM / durationS;
}

class RouteException implements Exception {
  RouteException(this.message);
  final String message;
  @override
  String toString() => 'RouteException: $message';
}

/// Rota servisi soyutlaması. OpenRouteService, OSRM veya düz çizgi.
abstract class RouteService {
  String get name;

  Future<RouteResult> route(GeoPoint from, GeoPoint to, TravelMode mode);
}

/// Birden çok rota önerebilen servis (Google Maps'teki gibi seçenekler).
/// İlk eleman önerilen (en hızlı) rotadır; liste hiçbir zaman boş değildir.
abstract class AlternativesRouteService implements RouteService {
  Future<List<RouteResult>> routes(
    GeoPoint from,
    GeoPoint to,
    TravelMode mode, {
    int count = 3,
  });
}

/// Servis alternatif destekliyorsa onları, desteklemiyorsa tek rotayı döner.
Future<List<RouteResult>> routeOptions(
  RouteService service,
  GeoPoint from,
  GeoPoint to,
  TravelMode mode, {
  int count = 3,
}) async {
  if (service is AlternativesRouteService && count > 1) {
    return service.routes(from, to, mode, count: count);
  }
  return [await service.route(from, to, mode)];
}
