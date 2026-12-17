import 'dart:convert';

import 'package:http/http.dart' as http;

import '../geo/geo.dart';

/// Bir noktanın semt/şehir adı: indirilen çevrimdışı bölgeye "Kadıköy,
/// İstanbul" gibi ad vermek için (D154).
abstract class AreaNamer {
  /// Bulunamazsa ya da ağ yoksa `null`.
  Future<String?> nameOf(GeoPoint p);
}

/// Ad aramayan (testler ve ağsız ortamlar).
class NoAreaNamer implements AreaNamer {
  const NoAreaNamer();
  @override
  Future<String?> nameOf(GeoPoint p) async => null;
}

/// Photon'un ters araması (OpenStreetMap, anahtarsız). Servise giden nokta
/// ~1 km'ye kabalaştırılır (arama ile aynı, D56).
class PhotonAreaNamer implements AreaNamer {
  PhotonAreaNamer({
    http.Client? client,
    this.baseUrl = 'https://photon.komoot.io',
    this.userAgent = 'Arkada/1.0 (Flutter; +https://github.com/Parziimal)',
    this.timeout = const Duration(seconds: 4),
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final String userAgent;
  final Duration timeout;
  final http.Client _client;

  @override
  Future<String?> nameOf(GeoPoint p) async {
    final c = coarsePoint(p);
    final uri = Uri.parse('$baseUrl/reverse')
        .replace(queryParameters: {'lat': '${c.lat}', 'lon': '${c.lng}'});
    try {
      final res = await _client
          .get(uri, headers: {'User-Agent': userAgent, 'Accept': 'application/json'})
          .timeout(timeout);
      if (res.statusCode != 200) return null;
      return parse(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// İlçe ve il: "Kadıköy, İstanbul". Yoksa elde olanlar (testlerde doğrudan).
  static String? parse(Map<String, dynamic> json) {
    final features = json['features'] as List<dynamic>? ?? const [];
    if (features.isEmpty) return null;
    final p = ((features.first as Map<String, dynamic>)['properties'] as Map<String, dynamic>?) ??
        const {};
    final parts = <String>[];
    for (final key in const ['city', 'county', 'district', 'locality', 'state']) {
      final v = p[key];
      if (v is! String || v.trim().isEmpty || parts.contains(v.trim())) continue;
      // Önce yer (ilçe ya da semt), sonra il; en çok iki parça.
      if (key == 'state' || parts.isEmpty) parts.add(v.trim());
      if (parts.length == 2) break;
    }
    if (parts.isEmpty) {
      final country = p['country'];
      return country is String && country.isNotEmpty ? country : null;
    }
    return parts.join(', ');
  }
}
