import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../geo/geo.dart';
import 'place.dart';

/// Yer arama (ör. "mcdonalds" → yakındaki McDonald's'lar). DECISIONS D51.
abstract class PlaceSearchService {
  String get name;

  /// [near] verilirse sonuçlar ona yakın olanlardan başlar (mesafeye göre).
  Future<List<Place>> search(String query, {GeoPoint? near, int limit = 15});

  /// Yazmadan kategoriyle arama, ör. yakındaki bütün kafeler (D56).
  /// [area] verilirse yalnız o bölgede (haritanın gösterdiği yer), yoksa
  /// [near] çevresinde önce ~1,5 km, az sonuç çıkarsa ~5 km aranır.
  /// Sonuçlar [near]'a yakınlığa göre sıralı.
  Future<List<Place>> nearby(
    PlaceCategory category, {
    required GeoPoint near,
    GeoBounds? area,
    int limit = 20,
  });
}

/// Kategori aramasında bakılacak bölgeler, dardan genişe.
List<GeoBounds> nearbyAreas(GeoPoint near, GeoBounds? area) => area != null
    ? [area.clampSize().coarse()]
    : [
        GeoBounds.around(coarsePoint(near), 1500).coarse(),
        GeoBounds.around(coarsePoint(near), 5000).coarse(),
      ];

String _bbox(GeoBounds b) => [b.west, b.south, b.east, b.north].join(',');

class PlaceSearchException implements Exception {
  PlaceSearchException(this.message);
  final String message;
  @override
  String toString() => 'PlaceSearchException: $message';
}

/// Arama metnini karşılaştırma için sadeleştirir: küçük harf, Türkçe
/// karakterler ve kesme işaretleri (McDonald's = mcdonalds = Mc Donalds).
String normalizeSearch(String s) {
  const from = 'çğıöşüâîûÇĞİIÖŞÜ';
  const to = 'cgiosuaiucgiiosu';
  final b = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch.toLowerCase());
  }
  return b.toString().replaceAll(RegExp(r"[\s'’`.\-]"), '');
}

/// Sonuçları yakından uzağa sıralar ve aynı yerin tekrarlarını atar
/// (aynı ad, 40 m'den yakın).
List<Place> sortAndDedupe(List<Place> places, GeoPoint? near, int limit) {
  final out = <Place>[];
  for (final p in places) {
    final n = normalizeSearch(p.name);
    final dup = out.any((o) =>
        normalizeSearch(o.name) == n && haversineMeters(o.point, p.point) < 40);
    if (!dup) out.add(p);
  }
  if (near != null) {
    out.sort((a, b) => haversineMeters(near, a.point)
        .compareTo(haversineMeters(near, b.point)));
  }
  return out.take(limit).toList();
}

/// Photon (komoot, OpenStreetMap verisi). Anahtar gerekmez; adil kullanım.
/// Önce kullanıcının çevresinde (yaklaşık 25-30 km) arar; az sonuç çıkarsa
/// sınırsız ama yakına ağırlık vererek tekrar dener. Servise giden nokta
/// ~1 km'ye kabalaştırılır; asıl sıralama telefonda tam konumla yapılır.
class PhotonPlaceSearch implements PlaceSearchService {
  PhotonPlaceSearch({
    http.Client? client,
    this.baseUrl = 'https://photon.komoot.io',
    this.userAgent = 'Arkada/1.0 (Flutter; +https://github.com/Parziimal)',
    this.timeout = const Duration(seconds: 8),
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final String userAgent;
  final Duration timeout;
  final http.Client _client;

  @override
  String get name => 'photon';

  @override
  Future<List<Place>> search(
    String query, {
    GeoPoint? near,
    int limit = 15,
  }) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    var found = <Place>[];
    if (near != null) {
      found = await _call(q, near: near, limit: limit, bounded: true);
    }
    if (found.length < 3) {
      found = [...found, ...await _call(q, near: near, limit: limit, bounded: false)];
    }
    return sortAndDedupe(found, near, limit);
  }

  @override
  Future<List<Place>> nearby(
    PlaceCategory category, {
    required GeoPoint near,
    GeoBounds? area,
    int limit = 20,
  }) async {
    var found = <Place>[];
    for (final box in nearbyAreas(near, area)) {
      final c = coarsePoint(box.center);
      found = await _get({
        'include': category.osm.map((t) => 'osm.$t').join(','),
        'limit': '${limit * 2}',
        'lat': '${c.lat}',
        'lon': '${c.lng}',
        'bbox': _bbox(box),
      }, requireName: true);
      if (found.length >= 3) break;
    }
    return sortAndDedupe(found, near, limit);
  }

  Future<List<Place>> _call(
    String q, {
    required GeoPoint? near,
    required int limit,
    required bool bounded,
  }) {
    final c = near == null ? null : coarsePoint(near);
    return _get({
      'q': q,
      'limit': '${limit * 2}',
      if (c != null) 'lat': '${c.lat}',
      if (c != null) 'lon': '${c.lng}',
      if (c != null && bounded)
        'bbox': [
          (c.lng - 0.35).toStringAsFixed(2),
          (c.lat - 0.25).toStringAsFixed(2),
          (c.lng + 0.35).toStringAsFixed(2),
          (c.lat + 0.25).toStringAsFixed(2),
        ].join(','),
    });
  }

  Future<List<Place>> _get(
    Map<String, String> params, {
    bool requireName = false,
  }) async {
    final uri = Uri.parse('$baseUrl/api/').replace(queryParameters: params);
    final http.Response res;
    try {
      res = await _client
          .get(uri, headers: {'User-Agent': userAgent, 'Accept': 'application/json'})
          .timeout(timeout);
    } catch (e) {
      throw PlaceSearchException('Photon isteği başarısız: $e');
    }
    if (res.statusCode != 200) {
      throw PlaceSearchException('Photon HTTP ${res.statusCode}');
    }
    return parse(
      jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>,
      requireName: requireName,
    );
  }

  /// Photon GeoJSON yanıtını ayrıştırır (testlerde doğrudan kullanılır).
  /// [requireName]: adsız yerler (yalnız adresi olan) atlanır.
  static List<Place> parse(Map<String, dynamic> json, {bool requireName = false}) {
    final out = <Place>[];
    for (final f in (json['features'] as List<dynamic>? ?? const [])) {
      final m = f as Map<String, dynamic>;
      final c = (m['geometry']?['coordinates'] as List<dynamic>?)?.cast<num>();
      if (c == null || c.length < 2) continue;
      final p = (m['properties'] as Map<String, dynamic>?) ?? const {};
      final street = [p['street'], p['housenumber']]
          .whereType<String>()
          .join(' ')
          .trim();
      final name = (p['name'] as String?)?.trim();
      if (requireName && (name == null || name.isEmpty)) continue;
      final title = (name != null && name.isNotEmpty)
          ? name
          : (street.isNotEmpty ? street : (p['city'] as String?));
      if (title == null || title.isEmpty) continue;
      final parts = <String>[];
      for (final s in [
        if (title != street) street,
        p['district'] ?? p['locality'],
        p['city'],
      ]) {
        if (s is String && s.trim().isNotEmpty && !parts.contains(s.trim()) && s != title) {
          parts.add(s.trim());
        }
      }
      out.add(Place(
        name: title,
        point: GeoPoint(c[1].toDouble(), c[0].toDouble()),
        category: (p['osm_value'] as String?) ?? (p['type'] as String?),
        address: parts.isEmpty ? null : parts.join(', '),
        osmRef: _poiKeys.contains(p['osm_key']) &&
                const {'N', 'W', 'R'}.contains(p['osm_type']) &&
                p['osm_id'] is num
            ? '${p['osm_type']}${(p['osm_id'] as num).toInt()}'
            : null,
      ));
    }
    return out;
  }

  /// Açılış saati olabilecek OSM anahtarları (D120).
  static const _poiKeys = {'amenity', 'shop', 'leisure', 'tourism', 'craft', 'office', 'healthcare'};
}

/// OpenRouteService'in arama servisi (Pelias). ORS anahtarıyla, günde ~1.000
/// arama. Adres 2026'daki taşınmayla değişti; çalışan ilk adres hatırlanır.
class OrsPlaceSearch implements PlaceSearchService {
  OrsPlaceSearch({
    required this.apiKey,
    http.Client? client,
    List<String>? baseUrls,
    this.timeout = const Duration(seconds: 8),
  })  : _client = client ?? http.Client(),
        baseUrls = baseUrls ??
            const [
              'https://api.heigit.org/pelias/v1',
              'https://api.heigit.org/openrouteservice/geocode',
              'https://api.openrouteservice.org/geocode',
            ];

  final String apiKey;
  final List<String> baseUrls;
  final Duration timeout;
  final http.Client _client;
  String? _working;

  @override
  String get name => 'ors';

  @override
  Future<List<Place>> search(
    String query, {
    GeoPoint? near,
    int limit = 15,
  }) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final c = near == null ? null : coarsePoint(near);
    final params = <String, String>{
      'text': q,
      'size': '${limit * 2}',
      if (c != null) 'focus.point.lat': '${c.lat}',
      if (c != null) 'focus.point.lon': '${c.lng}',
    };
    Object? lastError;
    for (final base in [?_working, ...baseUrls.where((b) => b != _working)]) {
      final uri = Uri.parse('$base/search').replace(queryParameters: params);
      try {
        final res = await _client.get(uri, headers: {
          'Authorization': apiKey,
          'Accept': 'application/json',
        }).timeout(timeout);
        if (res.statusCode == 404) {
          lastError = 'HTTP 404 ($base)';
          continue;
        }
        if (res.statusCode != 200) {
          throw PlaceSearchException('ORS arama HTTP ${res.statusCode}');
        }
        _working = base;
        return sortAndDedupe(
          parse(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>),
          near,
          limit,
        );
      } on PlaceSearchException {
        rethrow;
      } catch (e) {
        lastError = e;
      }
    }
    throw PlaceSearchException('ORS arama başarısız: $lastError');
  }

  /// ORS'nin arama servisinde OSM kategori filtresi yok: kategorinin
  /// kelimesiyle arar, bölge verilmişse içindekileri tercih eder.
  @override
  Future<List<Place>> nearby(
    PlaceCategory category, {
    required GeoPoint near,
    GeoBounds? area,
    int limit = 20,
  }) async {
    final r = await search(category.keyword, near: area?.center ?? near, limit: limit);
    final inside = area == null ? r : r.where((p) => area.contains(p.point)).toList();
    return sortAndDedupe(inside.isEmpty ? r : inside, near, limit);
  }

  /// Pelias GeoJSON yanıtını ayrıştırır.
  static List<Place> parse(Map<String, dynamic> json) {
    final out = <Place>[];
    for (final f in (json['features'] as List<dynamic>? ?? const [])) {
      final m = f as Map<String, dynamic>;
      final c = (m['geometry']?['coordinates'] as List<dynamic>?)?.cast<num>();
      if (c == null || c.length < 2) continue;
      final p = (m['properties'] as Map<String, dynamic>?) ?? const {};
      final name = (p['name'] as String?)?.trim();
      if (name == null || name.isEmpty) continue;
      final label = (p['label'] as String?)?.trim();
      var address = label;
      if (address != null && address.startsWith(name)) {
        address = address.substring(name.length).replaceFirst(RegExp(r'^[,\s]+'), '');
      }
      final cats = (p['category'] as List<dynamic>?)?.whereType<String>().toList();
      out.add(Place(
        name: name,
        point: GeoPoint(c[1].toDouble(), c[0].toDouble()),
        category: (cats != null && cats.isNotEmpty) ? cats.first : p['layer'] as String?,
        address: (address == null || address.isEmpty) ? null : address,
      ));
    }
    return out;
  }
}

/// Birincil servis hata verirse ya da hiçbir şey bulamazsa yedeğe geçer.
class FallbackPlaceSearch implements PlaceSearchService {
  FallbackPlaceSearch(this.primary, this.fallback);

  final PlaceSearchService primary;
  final PlaceSearchService fallback;

  @override
  String get name => '${primary.name}+${fallback.name}';

  @override
  Future<List<Place>> search(
    String query, {
    GeoPoint? near,
    int limit = 15,
  }) async {
    try {
      final r = await primary.search(query, near: near, limit: limit);
      if (r.isNotEmpty) return r;
    } catch (_) {}
    return fallback.search(query, near: near, limit: limit);
  }

  @override
  Future<List<Place>> nearby(
    PlaceCategory category, {
    required GeoPoint near,
    GeoBounds? area,
    int limit = 20,
  }) async {
    try {
      final r = await primary.nearby(category, near: near, area: area, limit: limit);
      if (r.isNotEmpty) return r;
    } catch (_) {}
    return fallback.nearby(category, near: near, area: area, limit: limit);
  }
}

/// Çevrimdışı demo araması: testlerde ve `PLACE_SEARCH=demo` derlemesinde.
/// Yerler, arayanın çevresine göre konumlanır (demo arkadaşları gibi), böylece
/// her zaman "yakında" sonuç çıkar.
class DemoPlaceSearch implements PlaceSearchService {
  const DemoPlaceSearch();

  /// (ad, tür, adres, doğuya m, kuzeye m)
  static const places = <(String, String, String, double, double)>[
    ("McDonald's", 'fast_food', 'Bahariye Cd. 12', 350, 220),
    ("McDonald's", 'fast_food', 'Rıhtım Cd. 3', -900, 650),
    ("McDonald's", 'fast_food', 'Bağdat Cd. 210', 2600, -1800),
    ('Starbucks', 'cafe', 'Moda Cd. 40', 180, -260),
    ('Kahve Dünyası', 'cafe', 'Söğütlüçeşme Cd. 7', -420, 120),
    ('Moda Parkı', 'park', 'Moda', 600, -900),
    ('Yoğurtçu Parkı', 'park', 'Feneryolu', 1500, -400),
    ('Kadıköy İskelesi', 'ferry_terminal', 'Rıhtım', -1100, 500),
    ('Halk Kütüphanesi', 'library', 'Kadıköy', 250, 600),
    ('Sinema Rexx', 'cinema', 'Bahariye Cd. 25', 420, 80),
    ('Moda Dondurmacısı', 'ice_cream', 'Moda Cd. 120', 450, -500),
    ('Arka Oda', 'bar', 'Kadife Sk. 18', 520, -150),
  ];

  @override
  String get name => 'demo';

  @override
  Future<List<Place>> search(
    String query, {
    GeoPoint? near,
    int limit = 15,
  }) async {
    final q = normalizeSearch(query);
    if (q.isEmpty) return const [];
    final center = near ?? const GeoPoint(40.9905, 29.0290);
    final found = [
      for (final (name, cat, addr, dx, dy) in places)
        if (normalizeSearch(name).contains(q) || normalizeSearch(cat).contains(q))
          Place(
            name: name,
            point: offsetMeters(center, dx, dy),
            category: cat,
            address: addr,
            osmRef: 'N0',
          ),
    ];
    return sortAndDedupe(found, center, limit);
  }

  /// Demo yerleri [area]'nın (yoksa [near]'ın) çevresine dizilir.
  @override
  Future<List<Place>> nearby(
    PlaceCategory category, {
    required GeoPoint near,
    GeoBounds? area,
    int limit = 20,
  }) async {
    final center = area?.center ?? near;
    final found = [
      for (final (name, cat, addr, dx, dy) in places)
        if (category.osmValues.contains(cat))
          Place(
            name: name,
            point: offsetMeters(center, dx, dy),
            category: cat,
            address: addr,
            osmRef: 'N0',
          ),
    ];
    return sortAndDedupe(found, near, limit);
  }
}
