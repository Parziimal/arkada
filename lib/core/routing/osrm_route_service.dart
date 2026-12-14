import 'dart:convert';

import 'package:http/http.dart' as http;

import '../geo/geo.dart';
import 'route_service.dart';

/// Kendi OSRM sunucun için (https://project-osrm.org). Aynı arayüz;
/// `.env` içinde ROUTING_PROVIDER=osrm ve OSRM_BASE_URL ile etkinleşir.
///
/// Not: OSRM'nin genel demo sunucusu üretim kullanımı için değildir.
class OsrmRouteService implements RouteService {
  OsrmRouteService({required this.baseUrl, http.Client? client})
      : _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;

  @override
  String get name => 'osrm';

  static String profileFor(TravelMode mode) => switch (mode) {
        TravelMode.walking => 'foot',
        TravelMode.driving => 'driving',
      };

  @override
  Future<RouteResult> route(GeoPoint from, GeoPoint to, TravelMode mode) async {
    final base = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final uri = Uri.parse(
      '$base/route/v1/${profileFor(mode)}/'
      '${from.lng},${from.lat};${to.lng},${to.lat}'
      '?overview=full&geometries=geojson&steps=true',
    );
    final http.Response res;
    try {
      res = await _client.get(uri).timeout(const Duration(seconds: 12));
    } catch (e) {
      throw RouteException('OSRM isteği başarısız: $e');
    }
    if (res.statusCode != 200) {
      throw RouteException('OSRM HTTP ${res.statusCode}');
    }
    return parse(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
  }

  static RouteResult parse(Map<String, dynamic> json) {
    if (json['code'] != 'Ok') {
      throw RouteException('OSRM: ${json['code']}');
    }
    final routes = json['routes'] as List<dynamic>;
    if (routes.isEmpty) throw RouteException('OSRM: rota yok');
    final r = routes.first as Map<String, dynamic>;
    final coords = (r['geometry']['coordinates'] as List<dynamic>)
        .map((c) => GeoPoint(
              (c[1] as num).toDouble(),
              (c[0] as num).toDouble(),
            ))
        .toList();
    final steps = <RouteStep>[];
    for (final leg in (r['legs'] as List<dynamic>? ?? const [])) {
      for (final s in ((leg as Map<String, dynamic>)['steps'] as List<dynamic>? ??
          const [])) {
        final step = s as Map<String, dynamic>;
        final man = step['maneuver'] as Map<String, dynamic>? ?? const {};
        final loc = man['location'] as List<dynamic>?;
        steps.add(RouteStep(
          instruction: [man['type'], man['modifier'], step['name']]
              .whereType<String>()
              .where((e) => e.isNotEmpty)
              .join(' '),
          distanceM: (step['distance'] as num?)?.toDouble() ?? 0,
          maneuver: Maneuver.fromOsrm(man['type'], man['modifier']),
          location: loc == null
              ? coords.first
              : GeoPoint(
                  (loc[1] as num).toDouble(),
                  (loc[0] as num).toDouble(),
                ),
        ));
      }
    }
    return RouteResult(
      points: coords,
      distanceM: (r['distance'] as num).toDouble(),
      durationS: (r['duration'] as num).toDouble(),
      provider: 'osrm',
      steps: steps,
    );
  }
}
