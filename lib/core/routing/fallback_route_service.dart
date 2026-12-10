import '../config/app_config.dart';
import '../geo/geo.dart';
import 'ors_route_service.dart';
import 'osrm_route_service.dart';
import 'route_service.dart';
import 'straight_line_route_service.dart';

/// Önce birincil servisi dener; hata olursa düz çizgi fallback'ine düşer.
class FallbackRouteService implements AlternativesRouteService {
  FallbackRouteService(
    this.primary, {
    this.fallback = const StraightLineRouteService(),
  });

  final RouteService primary;
  final RouteService fallback;

  @override
  String get name => '${primary.name}+${fallback.name}';

  @override
  Future<RouteResult> route(GeoPoint from, GeoPoint to, TravelMode mode) async {
    try {
      return await primary.route(from, to, mode);
    } catch (_) {
      return fallback.route(from, to, mode);
    }
  }

  @override
  Future<List<RouteResult>> routes(
    GeoPoint from,
    GeoPoint to,
    TravelMode mode, {
    int count = 3,
  }) async {
    try {
      return await routeOptions(primary, from, to, mode, count: count);
    } catch (_) {
      return [await fallback.route(from, to, mode)];
    }
  }
}

/// Yapılandırmaya göre uygun rota servisini kurar.
RouteService createRouteService(AppConfig config, {String language = 'tr'}) {
  switch (config.routingProvider.toLowerCase()) {
    case 'osrm' when config.osrmBaseUrl.isNotEmpty:
      return FallbackRouteService(OsrmRouteService(baseUrl: config.osrmBaseUrl));
    case 'straight':
      return const StraightLineRouteService();
    default:
      if (config.hasOrsKey) {
        return FallbackRouteService(
          OrsRouteService(apiKey: config.orsApiKey, language: language),
        );
      }
      return const StraightLineRouteService();
  }
}
