import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:arkada_takip/core/geo/geo.dart';
import 'package:arkada_takip/core/map_style/height_grid.dart';
import 'package:arkada_takip/core/map_style/map_style.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 4 × 3 hücrelik küçük ızgara (Kadıköy civarı), hücre 0,01°.
HeightGrid _grid() => HeightGrid(
      west: 29.00,
      north: 41.00,
      cellLon: 0.01,
      cellLat: 0.01,
      cols: 4,
      rows: 3,
      data: Uint8List.fromList([
        0, 10, 20, 30, //
        40, 50, 60, 70,
        80, 90, 0, 255,
      ]),
    );

/// (lng, lat) merkezli, kenarı ≈ [m] metre kare bina halkası.
List<List<double>> _square(double lng, double lat, double m) {
  final dLat = m / 2 / 110540;
  final dLng = m / 2 / (111320 * 0.7547); // cos(41°)
  return [
    [lng - dLng, lat - dLat],
    [lng + dLng, lat - dLat],
    [lng + dLng, lat + dLat],
    [lng - dLng, lat + dLat],
    [lng - dLng, lat - dLat],
  ];
}

Map<String, dynamic> _building(
  List<List<List<double>>> poly, {
  num? renderHeight = 5,
  num? minHeight = 0,
  bool multi = false,
}) => {
      'type': 'Feature',
      'properties': {
        'render_height': ?renderHeight,
        'render_min_height': ?minHeight,
      },
      'geometry': multi
          ? {'type': 'MultiPolygon', 'coordinates': [poly, poly]}
          : {'type': 'Polygon', 'coordinates': poly},
    };

class _Bundle extends CachingAssetBundle {
  _Bundle(this.files);
  final Map<String, List<int>> files;
  int loads = 0;
  @override
  Future<ByteData> load(String key) async {
    loads++;
    final f = files[key];
    if (f == null) throw StateError('yok: $key');
    return ByteData.sublistView(Uint8List.fromList(f));
  }
}

void main() {
  test('AGH1: yaz → oku aynı; hücre araması; sınır dışı ve boş hücre null', () {
    final g = HeightGrid.parse(_grid().encode());
    expect(g.cols, 4);
    expect(g.rows, 3);
    expect(g.east, closeTo(29.04, 1e-9));
    expect(g.south, closeTo(40.97, 1e-9));
    expect(g.heightAt(const GeoPoint(40.995, 29.015)), 10); // satır 0, sütun 1
    expect(g.heightAt(const GeoPoint(40.985, 29.035)), 70); // satır 1, sütun 3
    expect(g.heightAt(const GeoPoint(40.975, 29.035)), 255);
    expect(g.heightAt(const GeoPoint(40.995, 29.005)), isNull); // 0 = bina yok
    expect(g.heightAt(const GeoPoint(40.975, 29.025)), isNull);
    expect(g.heightAt(const GeoPoint(41.5, 29.01)), isNull); // dışarıda
    expect(g.heightAt(const GeoPoint(40.99, 28.99)), isNull);
  });

  test('AGH1: bozuk dosya reddedilir', () {
    expect(() => HeightGrid.parse(Uint8List.fromList(utf8.encode('merhaba dünya'))),
        throwsFormatException);
    final bytes = _grid().encode();
    bytes[4] = 9; // bilinmeyen sürüm
    expect(() => HeightGrid.parse(bytes), throwsFormatException);
    final short = _grid().encode();
    // Boyut başlıkta büyütülürse veri tutmaz.
    ByteData.sublistView(short).setUint32(40, 5, Endian.little);
    expect(() => HeightGrid.parse(short), throwsFormatException);
  });

  test('halka alanı ve merkezi (≈ 20 × 20 m kare)', () {
    final m = ringMetrics(_square(29.025, 40.985, 20))!;
    expect(m.areaM2, closeTo(400, 8));
    expect(m.centroid.lat, closeTo(40.985, 1e-6));
    expect(m.centroid.lng, closeTo(29.025, 1e-6));
    expect(ringMetrics([[29.0, 41.0], [29.1, 41.0]]), isNull);
  });

  test('yalnız bilgisi olmayan, yeterince büyük ve hücresi yüksek binalar yükselir', () {
    final g = _grid();
    final out = enrichBuildings([
      // satır 1 sütun 3 = 70 m → yükselir
      _building([_square(29.035, 40.985, 30)]),
      // bilgisi var (render_height 45) → dokunulmaz
      _building([_square(29.035, 40.985, 30)], renderHeight: 45),
      // parça binası (taban 10) → dokunulmaz
      _building([_square(29.035, 40.985, 30)], minHeight: 10),
      // çok küçük (5 × 5 m büfe) → atlanır
      _building([_square(29.025, 40.985, 5)]),
      // hücre 10 m: varsayılan 12 m zaten yüksek → atlanır
      _building([_square(29.015, 40.995, 30)]),
      // hücre boş → atlanır
      _building([_square(29.005, 40.995, 30)]),
      // render_height alanı hiç yoksa da bilgisiz sayılır; hücre 255 → 255
      _building([_square(29.035, 40.975, 30)], renderHeight: null, minHeight: null),
      // MultiPolygon: aynı çokgen iki kez → bir kez (tekleşir)
      _building([_square(29.015, 40.985, 30)], multi: true),
      'çöp',
    ], g, defaultHeightM: MapStyleBuilder.unknownBuildingHeightM);
    expect([for (final f in out) (f['properties'] as Map)['h']], [70.0, 255.0, 50.0]);
    expect((out.first['geometry'] as Map)['type'], 'Polygon');
  });

  test('en yüksek ve en çok sınırı', () {
    final g = _grid();
    final many = [
      for (var i = 0; i < 20; i++)
        _building([_square(29.0301 + i * 0.0003, 40.9751, 20)]),
    ];
    final out = enrichBuildings(many, g, defaultHeightM: 12, maxHeightM: 200, maxOut: 5);
    expect(out, hasLength(5));
    expect((out.first['properties'] as Map)['h'], 200);
  });

  test('arka planda (isolate) aynı sonuç', () async {
    final g = _grid();
    final many = [
      for (var i = 0; i < 400; i++)
        _building([_square(29.0301 + (i % 30) * 0.0003, 40.9851 + (i ~/ 30) * 0.0003, 20)]),
    ];
    final a = enrichBuildings(many, g, defaultHeightM: 12);
    final b = await enrichBuildingsAsync(many, g, defaultHeightM: 12);
    expect(b.length, a.length);
    expect(b.length, greaterThan(300));
  });

  test('varlıklardan şehir ızgarası: dizinde yoksa / dosya bozuksa null, bir kez yüklenir', () async {
    final bundle = _Bundle({
      'assets/heights/index.json': utf8.encode(jsonEncode({
        'cities': {
          'istanbul': {'bbox': [29.0, 40.97, 29.04, 41.0], 'file': 'istanbul.bin'},
          'bozuk': {'bbox': [32.0, 39.0, 33.0, 40.0], 'file': 'bozuk.bin'},
        },
      })),
      'assets/heights/istanbul.bin': _grid().encode(),
      'assets/heights/bozuk.bin': utf8.encode('xx'),
    });
    final store = HeightGridStore(bundle);
    final g = await store.gridFor(const GeoPoint(40.985, 29.035));
    expect(g?.heightAt(const GeoPoint(40.985, 29.035)), 70);
    await store.gridFor(const GeoPoint(40.99, 29.01));
    expect(bundle.loads, 2); // dizin + istanbul.bin, ikinci istekte önbellekten
    expect(await store.gridFor(const GeoPoint(39.5, 32.5)), isNull);
    expect(await store.gridFor(const GeoPoint(37.0, 35.3)), isNull); // dizinde yok
  });

  test('gerçek İstanbul ızgarası: Levent yüksek, Moda tipik apartman (D54)', () {
    final idx = HeightGridIndex.parse(File('assets/heights/index.json').readAsStringSync());
    final c = idx.cities['istanbul'];
    if (c == null) return; // ızgara henüz üretilmemiş
    final g = HeightGrid.parse(File('assets/heights/${c.file}').readAsBytesSync());
    expect(g.heightAt(const GeoPoint(41.0790, 29.0110))!, greaterThan(30)); // Levent
    expect(g.heightAt(const GeoPoint(40.9820, 29.0270))!, inInclusiveRange(6, 18)); // Moda
    expect(g.heightAt(const GeoPoint(41.20, 29.40)), isNull); // Karadeniz kıyısı/orman
  });

  test('depodaki dizin geçerli; ızgaralar varsa dizindekilerle tutarlı', () {
    final idx = HeightGridIndex.parse(File('assets/heights/index.json').readAsStringSync());
    for (final e in idx.cities.entries) {
      final f = File('assets/heights/${e.value.file}');
      expect(f.existsSync(), isTrue, reason: e.key);
      final g = HeightGrid.parse(f.readAsBytesSync());
      expect(g.west, closeTo(e.value.west, 1e-6));
      expect(g.north, closeTo(e.value.north, 1e-6));
      expect(g.east, closeTo(e.value.east, 1e-3));
      expect(g.south, closeTo(e.value.south, 1e-3));
    }
  });
}
