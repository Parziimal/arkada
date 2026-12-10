import 'dart:convert';
import 'dart:io' show ZLibCodec;
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetBundle;

import '../geo/geo.dart';

/// Bir şehrin bina yüksekliği ızgarası (D54): JRC GHSL GHS-BUILT-H, hücredeki
/// binaların ortalama yüksekliği (metre). `scripts/data/build_height_grids.py`
/// üretir; biçim orada anlatılıyor ('AGH1').
class HeightGrid {
  HeightGrid({
    required this.west,
    required this.north,
    required this.cellLon,
    required this.cellLat,
    required this.cols,
    required this.rows,
    required this.data,
  }) : assert(data.length == cols * rows);

  final double west;
  final double north;
  final double cellLon;
  final double cellLat;
  final int cols;
  final int rows;

  /// Kuzeyden güneye satır satır, metre (0 = bina yok / veri yok).
  final Uint8List data;

  double get east => west + cols * cellLon;
  double get south => north - rows * cellLat;

  static const magic = 'AGH1';
  static const _headerBytes = 4 + 4 + 4 * 8 + 2 * 4;

  /// Dosyayı çözer. Biçim tanınmazsa [FormatException].
  factory HeightGrid.parse(Uint8List bytes) {
    if (bytes.length < _headerBytes ||
        ascii.decode(bytes.sublist(0, 4), allowInvalid: true) != magic) {
      throw const FormatException('AGH1 değil');
    }
    final b = ByteData.sublistView(bytes);
    final version = b.getUint8(4);
    if (version != 1) throw FormatException('AGH1 sürümü $version desteklenmiyor');
    final west = b.getFloat64(8, Endian.little);
    final north = b.getFloat64(16, Endian.little);
    final cellLon = b.getFloat64(24, Endian.little);
    final cellLat = b.getFloat64(32, Endian.little);
    final cols = b.getUint32(40, Endian.little);
    final rows = b.getUint32(44, Endian.little);
    final raw = ZLibCodec().decode(bytes.sublist(_headerBytes));
    if (raw.length != cols * rows || cellLon <= 0 || cellLat <= 0) {
      throw const FormatException('AGH1 boyutları tutmuyor');
    }
    return HeightGrid(
      west: west,
      north: north,
      cellLon: cellLon,
      cellLat: cellLat,
      cols: cols,
      rows: rows,
      data: Uint8List.fromList(raw),
    );
  }

  /// Testler ve araçlar için: aynı biçimde yazar.
  Uint8List encode() {
    final head = ByteData(_headerBytes)
      ..setUint8(0, 0x41) // A
      ..setUint8(1, 0x47) // G
      ..setUint8(2, 0x48) // H
      ..setUint8(3, 0x31) // 1
      ..setUint8(4, 1)
      ..setFloat64(8, west, Endian.little)
      ..setFloat64(16, north, Endian.little)
      ..setFloat64(24, cellLon, Endian.little)
      ..setFloat64(32, cellLat, Endian.little)
      ..setUint32(40, cols, Endian.little)
      ..setUint32(44, rows, Endian.little);
    return Uint8List.fromList([
      ...head.buffer.asUint8List(),
      ...ZLibCodec(level: 9).encode(data),
    ]);
  }

  bool contains(GeoPoint p) =>
      p.lng >= west && p.lng < east && p.lat <= north && p.lat > south;

  /// Noktanın hücresindeki ortalama bina yüksekliği; ızgara dışında ya da
  /// hücrede bina yoksa null.
  double? heightAt(GeoPoint p) {
    if (!contains(p)) return null;
    final c = ((p.lng - west) / cellLon).floor();
    final r = ((north - p.lat) / cellLat).floor();
    if (c < 0 || c >= cols || r < 0 || r >= rows) return null;
    final v = data[r * cols + c];
    return v == 0 ? null : v.toDouble();
  }
}

/// `assets/heights/index.json`: hangi şehrin ızgarası var, sınırları ne.
class HeightGridIndex {
  const HeightGridIndex(this.cities, {this.attribution = ''});

  /// şehir → (batı, güney, doğu, kuzey, dosya)
  final Map<String, ({double west, double south, double east, double north, String file})>
      cities;
  final String attribution;

  factory HeightGridIndex.parse(String json) {
    final j = jsonDecode(json) as Map<String, dynamic>;
    final out = <String, ({double west, double south, double east, double north, String file})>{};
    for (final e in ((j['cities'] as Map<String, dynamic>?) ?? const {}).entries) {
      final v = e.value as Map<String, dynamic>;
      final b = (v['bbox'] as List<dynamic>).map((x) => (x as num).toDouble()).toList();
      out[e.key] = (
        west: b[0],
        south: b[1],
        east: b[2],
        north: b[3],
        file: v['file'] as String? ?? '${e.key}.bin',
      );
    }
    return HeightGridIndex(out, attribution: j['attribution'] as String? ?? '');
  }

  String? cityFor(GeoPoint p) {
    for (final e in cities.entries) {
      final c = e.value;
      if (p.lng >= c.west && p.lng < c.east && p.lat >= c.south && p.lat < c.north) {
        return e.key;
      }
    }
    return null;
  }
}

/// Izgaraları uygulama varlıklarından gerektiğinde yükler ve saklar.
/// Varlık yoksa ya da bozuksa sessizce null döner: haritada OSM yüksekliği
/// ve varsayılan (12 m) kalır.
class HeightGridStore {
  HeightGridStore(this._bundle, {this.dir = 'assets/heights'});

  final AssetBundle _bundle;
  final String dir;
  HeightGridIndex? _index;
  final _grids = <String, HeightGrid?>{};

  Future<HeightGridIndex> index() async {
    final cached = _index;
    if (cached != null) return cached;
    try {
      return _index = HeightGridIndex.parse(await _bundle.loadString('$dir/index.json'));
    } catch (_) {
      return _index = const HeightGridIndex({});
    }
  }

  Future<HeightGrid?> gridFor(GeoPoint p) async {
    final idx = await index();
    final city = idx.cityFor(p);
    if (city == null) return null;
    if (_grids.containsKey(city)) return _grids[city];
    try {
      final data = await _bundle.load('$dir/${idx.cities[city]!.file}');
      return _grids[city] = HeightGrid.parse(data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      ));
    } catch (_) {
      return _grids[city] = null;
    }
  }
}

/// Ekranda yüksekliği bilinmeyen binalardan (render_height 5 ve taban 0)
/// GHSL yüksekliğiyle yeniden çizilecek olanları seçer (D54).
///
/// [features]: `queryRenderedFeatures` sonucu (GeoJSON Feature haritaları).
/// Dönen liste GeoJSON Polygon özellikleri, `h` = yükseklik (metre).
///
/// - Taban alanı [minAreaM2]'den küçükler (büfe, kulübe) atlanır.
/// - Hücre ortalaması varsayılandan ([defaultHeightM]) en az [minGainM] yüksek
///   değilse atlanır: zaten varsayılanla çiziliyor.
/// - Aynı çokgen birden çok karoda gelebilir: merkez + alan ile tekleşir.
List<Map<String, dynamic>> enrichBuildings(
  List<dynamic> features,
  HeightGrid grid, {
  double defaultHeightM = 12,
  double minGainM = 3,
  double minAreaM2 = 80,
  double maxHeightM = 300,
  int maxOut = 4000,
}) {
  final out = <Map<String, dynamic>>[];
  final seen = <String>{};
  for (final f in features) {
    if (out.length >= maxOut) break;
    if (f is! Map) continue;
    final props = (f['properties'] as Map?) ?? const {};
    final rh = (props['render_height'] as num?)?.toDouble() ?? 5;
    final rmh = (props['render_min_height'] as num?)?.toDouble() ?? 0;
    if (rh != 5 || rmh != 0 || props['hide_3d'] == true) continue;
    final geom = f['geometry'] as Map?;
    if (geom == null) continue;
    final type = geom['type'];
    final coords = geom['coordinates'];
    final polygons = <List<dynamic>>[
      if (type == 'Polygon' && coords is List) coords,
      if (type == 'MultiPolygon' && coords is List)
        for (final p in coords)
          if (p is List) p,
    ];
    for (final poly in polygons) {
      if (poly.isEmpty || poly.first is! List) continue;
      final ring = poly.first as List;
      final m = ringMetrics(ring);
      if (m == null || m.areaM2 < minAreaM2) continue;
      final h = grid.heightAt(m.centroid);
      if (h == null || h < defaultHeightM + minGainM) continue;
      final key = '${m.centroid.lat.toStringAsFixed(6)},'
          '${m.centroid.lng.toStringAsFixed(6)},${m.areaM2.round()}';
      if (!seen.add(key)) continue;
      out.add({
        'type': 'Feature',
        'properties': {'h': math.min(h, maxHeightM)},
        'geometry': {'type': 'Polygon', 'coordinates': poly},
      });
      if (out.length >= maxOut) break;
    }
  }
  return out;
}

/// [enrichBuildings]; çok bina varsa arka planda (ayrı isolate), arayüz
/// takılmasın. Üst düzey fonksiyon: kapanış yalnız bu parametreleri taşır
/// (bir State'in içinden çağrılan kapanış gönderilemeyen nesneleri de
/// yakalayabiliyordu).
Future<List<Map<String, dynamic>>> enrichBuildingsAsync(
  List<dynamic> features,
  HeightGrid grid, {
  required double defaultHeightM,
}) {
  if (features.length <= 300) {
    return Future.value(enrichBuildings(features, grid, defaultHeightM: defaultHeightM));
  }
  return Isolate.run(
    () => enrichBuildings(features, grid, defaultHeightM: defaultHeightM),
  );
}

/// Halkanın alanı (m², eşdikdörtgen yaklaşımı; bina ölçeğinde yeterli) ve
/// alan ağırlıklı merkezi. Geçersiz halkada null.
({double areaM2, GeoPoint centroid})? ringMetrics(List<dynamic> ring) {
  final pts = <(double, double)>[];
  for (final p in ring) {
    if (p is List && p.length >= 2 && p[0] is num && p[1] is num) {
      pts.add(((p[0] as num).toDouble(), (p[1] as num).toDouble()));
    }
  }
  if (pts.length < 3) return null;
  final lat0 = pts.first.$2;
  final kx = 111320.0 * math.cos(lat0 * math.pi / 180);
  const ky = 110540.0;
  var a2 = 0.0, cx = 0.0, cy = 0.0;
  for (var i = 0; i < pts.length; i++) {
    final (x0, y0) = pts[i];
    final (x1, y1) = pts[(i + 1) % pts.length];
    final cross = (x0 - pts.first.$1) * kx * (y1 - lat0) * ky -
        (x1 - pts.first.$1) * kx * (y0 - lat0) * ky;
    a2 += cross;
    cx += ((x0 - pts.first.$1) * kx + (x1 - pts.first.$1) * kx) * cross;
    cy += ((y0 - lat0) * ky + (y1 - lat0) * ky) * cross;
  }
  if (a2.abs() < 1e-9) return null;
  final area = a2.abs() / 2;
  final mx = cx / (3 * a2);
  final my = cy / (3 * a2);
  return (
    areaM2: area,
    centroid: GeoPoint(lat0 + my / ky, pts.first.$1 + mx / kx),
  );
}
