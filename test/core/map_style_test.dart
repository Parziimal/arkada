import 'dart:convert';

import 'package:arkada_takip/core/map_style/map_style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('stil geçerli JSON, OpenFreeMap kaynağı ve 2D/3D bina katmanları', () {
    final json = jsonDecode(const MapStyleBuilder().buildJson()) as Map<String, dynamic>;
    expect(json['version'], 8);
    expect(json['sources']['openmaptiles']['url'], 'https://tiles.openfreemap.org/planet');
    final layers = (json['layers'] as List).cast<Map<String, dynamic>>();
    final ids = layers.map((l) => l['id']).toList();
    expect(ids.toSet().length, ids.length, reason: 'katman id\'leri benzersiz');
    final b3d = layers.firstWhere((l) => l['id'] == MapStyleBuilder.building3dLayer);
    expect(b3d['type'], 'fill-extrusion');
    expect(b3d['layout']['visibility'], 'none');
    // Yüksekliği bilinmeyen bina (OpenMapTiles: render_height 5, taban 0)
    // tek kat değil, tipik apartman yüksekliğinde; bilinen değer olduğu gibi.
    final h = b3d['paint']['fill-extrusion-height'] as List;
    expect(h.first, 'case');
    expect(h[2], MapStyleBuilder.unknownBuildingHeightM);
    expect(h[3], ['get', 'render_height']);
    expect(jsonEncode(h[1]), contains('"render_height"'));
    expect(jsonEncode(h[1]), contains('"render_min_height"'));
    // Parçaları ayrıca çizilen binanın dış hattı 3B'de gizli.
    expect(b3d['filter'], ['!=', ['get', 'hide_3d'], true]);
    expect(layers.any((l) => l['id'] == MapStyleBuilder.building2dLayer), isTrue);
  });

  test('GHSL ile yükseltilen binalar: boş GeoJSON kaynağı, 3B katmanın hemen üstünde (D54)', () {
    final style = const MapStyleBuilder().build();
    final src = style['sources'][MapStyleBuilder.buildingGhslSource] as Map;
    expect(src['type'], 'geojson');
    expect((src['data'] as Map)['features'], isEmpty);
    expect(src['attribution'], contains('GHSL'));
    final ids = [for (final l in style['layers'] as List) (l as Map)['id']];
    final i3d = ids.indexOf(MapStyleBuilder.building3dLayer);
    expect(ids[i3d + 1], MapStyleBuilder.buildingGhslLayer);
    final l = (style['layers'] as List)[i3d + 1] as Map;
    expect(l['type'], 'fill-extrusion');
    expect(l['layout']['visibility'], 'none');
    expect(l['paint']['fill-extrusion-height'], ['get', 'h']);
    // Sorgu süzgeci stildeki "bilgisi yok" koşuluyla aynı.
    final b3d = (style['layers'] as List).cast<Map>()[i3d];
    final h = b3d['paint']['fill-extrusion-height'] as List;
    expect(jsonEncode(MapStyleBuilder.unknownHeightFilter), jsonEncode(h[1]));
  });

  test('TILE_SOURCE: pmtiles ve özel URL', () {
    expect(TileSource.fromConfig('').url, 'https://tiles.openfreemap.org/planet');
    expect(TileSource.fromConfig('pmtiles://file:///x/turkey.pmtiles').url,
        'pmtiles://file:///x/turkey.pmtiles');
    final style = MapStyleBuilder(source: TileSource.fromConfig('https://my/tiles.json')).build();
    expect(style['sources']['openmaptiles']['url'], 'https://my/tiles.json');
  });
}
