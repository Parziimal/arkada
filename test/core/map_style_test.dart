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
    // Verisi olmayan binaya varsayılan yükseklik.
    expect(b3d['paint']['fill-extrusion-height'],
        ['coalesce', ['get', 'render_height'], MapStyleBuilder.defaultBuildingHeightM]);
    expect(layers.any((l) => l['id'] == MapStyleBuilder.building2dLayer), isTrue);
  });

  test('TILE_SOURCE: pmtiles ve özel URL', () {
    expect(TileSource.fromConfig('').url, 'https://tiles.openfreemap.org/planet');
    expect(TileSource.fromConfig('pmtiles://file:///x/turkey.pmtiles').url,
        'pmtiles://file:///x/turkey.pmtiles');
    final style = MapStyleBuilder(source: TileSource.fromConfig('https://my/tiles.json')).build();
    expect(style['sources']['openmaptiles']['url'], 'https://my/tiles.json');
  });
}
