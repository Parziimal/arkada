import 'dart:convert';

import 'package:http/http.dart' as http;

import '../geo/geo.dart';
import 'route_service.dart';

/// OpenRouteService (https://openrouteservice.org) — ücretsiz plan, API anahtarı gerekir
/// (account.heigit.org). Eski `api.openrouteservice.org` adresi 2026'da kapatıldı;
/// yeni adres `api.heigit.org/openrouteservice` (DECISIONS D49).
class OrsRouteService implements AlternativesRouteService {
  OrsRouteService({
    required this.apiKey,
    http.Client? client,
    String baseUrl = defaultBaseUrl,
    this.language = 'tr',
  })  : baseUrl = baseUrl.replaceFirst(RegExp(r'/+$'), ''),
        _client = client ?? http.Client();

  static const defaultBaseUrl = 'https://api.heigit.org/openrouteservice';

  final String apiKey;
  final String baseUrl;
  final String language;
  final http.Client _client;

  @override
  String get name => 'ors';

  static String profileFor(TravelMode mode) => switch (mode) {
        TravelMode.walking => 'foot-walking',
        TravelMode.driving => 'driving-car',
      };

  @override
  Future<RouteResult> route(GeoPoint from, GeoPoint to, TravelMode mode) async =>
      parse(await _request(from, to, mode, alternatives: 1));

  /// ORS `alternative_routes`: en fazla [count] rota. ORS alternatifleri uzun
  /// mesafede (≈100 km üstü) vermez; o zaman tek rota istenir.
  @override
  Future<List<RouteResult>> routes(
    GeoPoint from,
    GeoPoint to,
    TravelMode mode, {
    int count = 3,
  }) async {
    if (count > 1 && haversineMeters(from, to) < 90000) {
      try {
        final all = parseAll(await _request(from, to, mode, alternatives: count));
        if (all.isNotEmpty) return all;
      } on RouteException {
        // Alternatif isteği reddedildiyse tek rotaya düş.
      }
    }
    return [await route(from, to, mode)];
  }

  Future<Map<String, dynamic>> _request(
    GeoPoint from,
    GeoPoint to,
    TravelMode mode, {
    required int alternatives,
  }) async {
    final uri = Uri.parse('$baseUrl/v2/directions/${profileFor(mode)}/geojson');
    final http.Response res;
    try {
      res = await _client
          .post(
            uri,
            headers: {
              'Authorization': apiKey,
              'Content-Type': 'application/json',
              'Accept': 'application/geo+json, application/json',
            },
            body: jsonEncode({
              'coordinates': [
                [from.lng, from.lat],
                [to.lng, to.lat],
              ],
              'language': language,
              'instructions': true,
              if (alternatives > 1)
                'alternative_routes': {
                  'target_count': alternatives,
                  'weight_factor': 1.6,
                  'share_factor': 0.6,
                },
            }),
          )
          .timeout(const Duration(seconds: 12));
    } catch (e) {
      throw RouteException('ORS isteği başarısız: $e');
    }
    if (res.statusCode != 200) {
      throw RouteException('ORS HTTP ${res.statusCode}: ${res.body}');
    }
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  /// ORS GeoJSON yanıtındaki ilk rotayı ayrıştırır (testlerde doğrudan kullanılır).
  static RouteResult parse(Map<String, dynamic> json) => parseAll(json).first;

  /// ORS GeoJSON yanıtındaki bütün rotalar (alternatifler dahil), ORS'un
  /// verdiği sırayla (ilki önerilen).
  static List<RouteResult> parseAll(Map<String, dynamic> json) {
    final features = json['features'] as List<dynamic>?;
    if (features == null || features.isEmpty) {
      throw RouteException('ORS: rota bulunamadı');
    }
    return [for (final f in features) _parseFeature(f as Map<String, dynamic>)];
  }

  static RouteResult _parseFeature(Map<String, dynamic> feature) {
    final coords = (feature['geometry']['coordinates'] as List<dynamic>)
        .map((c) => GeoPoint(
              (c[1] as num).toDouble(),
              (c[0] as num).toDouble(),
            ))
        .toList();
    final props = feature['properties'] as Map<String, dynamic>;
    final summary = (props['summary'] as Map<String, dynamic>?) ?? const {};
    final steps = <RouteStep>[];
    for (final seg in (props['segments'] as List<dynamic>? ?? const [])) {
      for (final s in ((seg as Map<String, dynamic>)['steps'] as List<dynamic>? ??
          const [])) {
        final step = s as Map<String, dynamic>;
        final wp = (step['way_points'] as List<dynamic>?)?.cast<num>();
        final idx = wp == null || wp.isEmpty
            ? 0
            : wp.first.toInt().clamp(0, coords.length - 1);
        steps.add(RouteStep(
          instruction: step['instruction'] as String? ?? '',
          distanceM: (step['distance'] as num?)?.toDouble() ?? 0,
          location: coords[idx],
          maneuver: Maneuver.fromOrs(step['type']),
        ));
      }
    }
    return RouteResult(
      points: coords,
      distanceM: (summary['distance'] as num?)?.toDouble() ??
          polylineLengthMeters(coords),
      durationS: (summary['duration'] as num?)?.toDouble() ?? 0,
      provider: 'ors',
      steps: steps,
    );
  }
}
