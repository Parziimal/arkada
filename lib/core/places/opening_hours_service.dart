import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Yerin OSM `opening_hours` değeri (DECISIONS D120). Photon bu etiketi
/// döndürmüyor; yer kartı açılınca yalnız o yer için ayrıca sorulur.
abstract class OpeningHoursService {
  /// [osmRef]: `N123`, `W456`, `R789` (Photon'un `osm_type` + `osm_id`).
  /// Etiket yoksa ya da sorgu başarısızsa `null`; hata fırlatmaz.
  Future<String?> fetch(String osmRef);
}

/// Overpass API (OSM verisi, anahtarsız). Gönderilen tek şey yerin OSM
/// kimliği: kullanıcının konumu ya da araması gitmez.
class OverpassOpeningHours implements OpeningHoursService {
  OverpassOpeningHours({
    http.Client? client,
    this.baseUrl = 'https://overpass-api.de/api/interpreter',
    this.userAgent = 'Arkada/1.0 (Flutter; +https://github.com/Parziimal)',
    this.timeout = const Duration(seconds: 6),
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final String userAgent;
  final Duration timeout;
  final http.Client _client;

  /// Başarılı yanıtlar (etiketsiz olanlar dahil) uygulama açıkken saklanır;
  /// aynı kart yeniden açılınca sorgu tekrarlanmaz. Hatalar saklanmaz.
  final _cache = <String, String?>{};

  static final _ref = RegExp(r'^([NWR])(\d{1,15})$');

  /// `N123` → `[out:json][timeout:5];node(123);out tags;`
  static String? query(String osmRef) {
    final m = _ref.firstMatch(osmRef);
    if (m == null) return null;
    final kind = switch (m[1]) { 'N' => 'node', 'W' => 'way', _ => 'relation' };
    return '[out:json][timeout:5];$kind(${m[2]});out tags;';
  }

  /// Overpass yanıtından `opening_hours` (yoksa null).
  static String? parse(Map<String, dynamic> json) {
    for (final e in (json['elements'] as List<dynamic>? ?? const [])) {
      final tags = (e as Map<String, dynamic>)['tags'] as Map<String, dynamic>?;
      final hours = (tags?['opening_hours'] as String?)?.trim();
      if (hours != null && hours.isNotEmpty) return hours;
    }
    return null;
  }

  @override
  Future<String?> fetch(String osmRef) async {
    if (_cache.containsKey(osmRef)) return _cache[osmRef];
    final q = query(osmRef);
    if (q == null) return null;
    try {
      final res = await _client
          .get(Uri.parse(baseUrl).replace(queryParameters: {'data': q}),
              headers: {'User-Agent': userAgent, 'Accept': 'application/json'})
          .timeout(timeout);
      if (res.statusCode != 200) return null;
      final hours = parse(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
      if (_cache.length > 100) _cache.remove(_cache.keys.first);
      return _cache[osmRef] = hours;
    } on Object {
      return null;
    }
  }
}

/// Demo modu (sunucusuz): demo yerlerinin hepsi 08:00–23:00 açık.
class DemoOpeningHours implements OpeningHoursService {
  const DemoOpeningHours();

  @override
  Future<String?> fetch(String osmRef) async => 'Mo-Su 08:00-23:00';
}
