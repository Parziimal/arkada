import 'dart:convert';

/// Vektör karo kaynağı. OpenMapTiles şemasıyla uyumlu olmalı.
///
/// - Çevrimiçi: OpenFreeMap (anahtarsız, OSM verisi).
/// - Çevrimdışı (ileride): Protomaps/Planetiler ile OpenMapTiles şemasında
///   üretilmiş bir Türkiye `.pmtiles` dosyası → `TileSource.pmtiles(...)`.
class TileSource {
  const TileSource({
    required this.url,
    required this.glyphs,
    this.attribution =
        '<a href="https://openfreemap.org">OpenFreeMap</a> © <a href="https://www.openmaptiles.org/">OpenMapTiles</a> Data from <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>',
  });

  /// OpenFreeMap "planet" TileJSON.
  const TileSource.openFreeMap()
      : this(
          url: 'https://tiles.openfreemap.org/planet',
          glyphs: 'https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf',
        );

  /// Cihazdaki ya da uzaktaki bir PMTiles arşivi. Örn:
  /// `TileSource.pmtiles('file:///data/user/0/com.arkadatakip.app/files/turkey.pmtiles')`
  /// Glyph'ler de çevrimdışı istenirse `asset://` / `file://` bir klasöre yönlendirilebilir.
  TileSource.pmtiles(
    String archiveUrl, {
    String glyphs = 'https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf',
  }) : this(url: 'pmtiles://$archiveUrl', glyphs: glyphs);

  /// `.env` TILE_SOURCE değerinden: boş → OpenFreeMap; `pmtiles://...` → PMTiles;
  /// diğer → TileJSON URL'si.
  factory TileSource.fromConfig(String raw) {
    final v = raw.trim();
    if (v.isEmpty) return const TileSource.openFreeMap();
    if (v.startsWith('pmtiles://')) {
      return TileSource.pmtiles(v.substring('pmtiles://'.length));
    }
    return TileSource(
      url: v,
      glyphs: 'https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf',
    );
  }

  final String url;
  final String glyphs;
  final String attribution;
}

/// Pastel, yumuşak renk paleti.
class PastelPalette {
  static const background = '#FBF6EF'; // krem
  static const water = '#BFE3F2'; // bebek mavisi
  static const waterLine = '#A9D6EA';
  static const park = '#CFEFC9'; // nane yeşili
  static const wood = '#BFE6B8';
  static const grass = '#DDF3D2';
  static const sand = '#F7EBC8';
  static const residential = '#F6EEE6';
  static const commercial = '#FBE8E3';
  static const industrial = '#EFE7F3';
  static const hospital = '#FCE1E4';
  static const school = '#FFF3D6';
  static const building = '#EADFF2'; // lavanta
  static const buildingOutline = '#DACBE6';
  static const buildingLow = '#F2E6F7';
  static const buildingHigh = '#C9B3E0';
  static const roadMinor = '#FFFFFF';
  static const roadCasing = '#EADCCD';
  static const roadSecondary = '#FFF4D6';
  static const roadPrimary = '#FFE3B8'; // şeftali
  static const roadMotorway = '#FFC9B9'; // mercan pastel
  static const path = '#E7C9D9';
  static const rail = '#D6CCE0';
  static const label = '#6B5E70';
  static const labelHalo = '#FFFFFF';
  static const waterLabel = '#355F75'; // su üstünde 5,1:1 kontrast (WCAG AA)
  static const boundary = '#D9C7E4';
}

/// MapLibre stil JSON'unu üretir.
class MapStyleBuilder {
  const MapStyleBuilder({this.source = const TileSource.openFreeMap()});

  final TileSource source;

  static const sourceId = 'openmaptiles';
  static const building2dLayer = 'building-2d';
  static const building3dLayer = 'building-3d';

  /// Yüksekliği bilinmeyen binaların GHSL'den yükseltilmiş kopyaları (D54).
  /// Uygulama ekrandaki binaları sorgulayıp bu GeoJSON kaynağına yazar; boşken
  /// hiçbir şey değişmez.
  static const buildingGhslSource = 'buildings-ghsl';
  static const buildingGhslLayer = 'building-3d-ghsl';

  /// Yüksekliği bilinmeyen binaları seçen süzgeç (sorgu için).
  static const List<Object> unknownHeightFilter = [
    'all',
    ['==', ['coalesce', ['get', 'render_height'], omtUnknownHeightM], omtUnknownHeightM],
    ['==', ['coalesce', ['get', 'render_min_height'], 0], 0],
  ];

  /// OpenMapTiles, OSM'de yükseklik ve kat bilgisi olmayan binaya
  /// `render_height = 5` yazar (tek kat). Türkiye'de şehir merkezlerindeki
  /// binaların %75–99'u böyle; hepsi tek katlı görünüyordu (DECISIONS D50).
  static const omtUnknownHeightM = 5;

  /// Bilgisi olmayan binanın çizileceği yükseklik: tipik şehir apartmanı
  /// (≈ 4 kat). Yüksekliği girilmiş binalar (kuleler dahil) gerçek değeriyle.
  static const unknownBuildingHeightM = 12.0;

  String buildJson() => jsonEncode(build());

  Map<String, dynamic> build() {
    return {
      'version': 8,
      'name': 'Arkada Pastel',
      'glyphs': source.glyphs,
      'sources': {
        sourceId: {
          'type': 'vector',
          'url': source.url,
          'attribution': source.attribution,
        },
        buildingGhslSource: {
          'type': 'geojson',
          'data': {'type': 'FeatureCollection', 'features': <Object>[]},
          'attribution': '<a href="https://human-settlement.emergency.copernicus.eu/">'
              'GHSL</a> © EU/JRC',
        },
      },
      'layers': [
        {
          'id': 'background',
          'type': 'background',
          'paint': {'background-color': PastelPalette.background},
        },
        _fill('landuse-residential', 'landuse', PastelPalette.residential,
            filter: ['in', ['get', 'class'], ['literal', ['residential', 'suburb', 'neighbourhood']]]),
        _fill('landuse-commercial', 'landuse', PastelPalette.commercial,
            filter: ['in', ['get', 'class'], ['literal', ['commercial', 'retail']]]),
        _fill('landuse-industrial', 'landuse', PastelPalette.industrial,
            filter: ['in', ['get', 'class'], ['literal', ['industrial', 'garages', 'railway']]]),
        _fill('landuse-hospital', 'landuse', PastelPalette.hospital,
            filter: ['==', ['get', 'class'], 'hospital']),
        _fill('landuse-school', 'landuse', PastelPalette.school,
            filter: ['in', ['get', 'class'], ['literal', ['school', 'university', 'college', 'kindergarten']]]),
        _fill('landcover-grass', 'landcover', PastelPalette.grass,
            filter: ['in', ['get', 'class'], ['literal', ['grass', 'farmland']]]),
        _fill('landcover-wood', 'landcover', PastelPalette.wood,
            filter: ['==', ['get', 'class'], 'wood']),
        _fill('landcover-sand', 'landcover', PastelPalette.sand,
            filter: ['==', ['get', 'class'], 'sand']),
        _fill('park', 'park', PastelPalette.park),
        _fill('landuse-park', 'landuse', PastelPalette.park,
            filter: ['in', ['get', 'class'], ['literal', ['park', 'cemetery', 'pitch', 'playground', 'stadium']]]),
        _fill('water', 'water', PastelPalette.water),
        {
          'id': 'waterway',
          'type': 'line',
          'source': sourceId,
          'source-layer': 'waterway',
          'paint': {
            'line-color': PastelPalette.waterLine,
            'line-width': ['interpolate', ['linear'], ['zoom'], 10, 1, 16, 4],
          },
        },
        {
          'id': 'boundary',
          'type': 'line',
          'source': sourceId,
          'source-layer': 'boundary',
          'filter': ['<=', ['get', 'admin_level'], 4],
          'paint': {
            'line-color': PastelPalette.boundary,
            'line-width': 1.5,
            'line-dasharray': [3, 2],
          },
        },
        // Yollar: önce kenar (casing), sonra dolgu — yuvarlak uçlar.
        ..._roads(),
        {
          'id': 'rail',
          'type': 'line',
          'source': sourceId,
          'source-layer': 'transportation',
          'filter': ['==', ['get', 'class'], 'rail'],
          'paint': {
            'line-color': PastelPalette.rail,
            'line-width': ['interpolate', ['linear'], ['zoom'], 12, 1, 18, 3],
            'line-dasharray': [2, 2],
          },
        },
        // 2D binalar (kuş bakışı)
        {
          'id': building2dLayer,
          'type': 'fill',
          'source': sourceId,
          'source-layer': 'building',
          'minzoom': 13,
          'paint': {
            'fill-color': PastelPalette.building,
            'fill-outline-color': PastelPalette.buildingOutline,
            'fill-opacity': ['interpolate', ['linear'], ['zoom'], 13, 0, 15, 1],
          },
        },
        // 3D binalar (yürüyüş modu). Yükseklik: OSM height / building:levels
        // (OpenMapTiles render_height), yoksa varsayılan.
        {
          'id': building3dLayer,
          'type': 'fill-extrusion',
          'source': sourceId,
          'source-layer': 'building',
          'minzoom': 14,
          // Parçaları (building:part) ayrıca çizilen binanın dış hattı: kendi
          // yüksekliğiyle çizilirse parçaların içinden geçer.
          'filter': ['!=', ['get', 'hide_3d'], true],
          'layout': {'visibility': 'none'},
          'paint': {
            'fill-extrusion-color': [
              'interpolate',
              ['linear'],
              _heightExpr,
              0, PastelPalette.buildingLow,
              10, PastelPalette.building,
              40, PastelPalette.buildingHigh,
            ],
            'fill-extrusion-height': _heightExpr,
            'fill-extrusion-base': [
              'coalesce',
              ['get', 'render_min_height'],
              0,
            ],
            'fill-extrusion-opacity': 0.92,
            'fill-extrusion-vertical-gradient': true,
          },
        },
        // Aynı binanın GHSL yüksekliğiyle kopyası (D54): 12 m'lik çizimin
        // üstüne, aynı taban üzerinde daha uzun bir kutu. 3B katmanlar aynı
        // derinlik tamponunu paylaştığı için önde/arkada doğru görünür.
        {
          'id': buildingGhslLayer,
          'type': 'fill-extrusion',
          'source': buildingGhslSource,
          'minzoom': 14,
          'layout': {'visibility': 'none'},
          'paint': {
            'fill-extrusion-color': [
              'interpolate',
              ['linear'],
              ['get', 'h'],
              0, PastelPalette.buildingLow,
              10, PastelPalette.building,
              40, PastelPalette.buildingHigh,
            ],
            'fill-extrusion-height': ['get', 'h'],
            'fill-extrusion-base': 0,
            'fill-extrusion-opacity': 0.92,
            'fill-extrusion-vertical-gradient': true,
          },
        },
        // Etiketler
        {
          'id': 'water-name',
          'type': 'symbol',
          'source': sourceId,
          'source-layer': 'water_name',
          'layout': {
            'text-field': ['coalesce', ['get', 'name:tr'], ['get', 'name']],
            'text-font': ['Noto Sans Italic'],
            'text-size': 13,
          },
          'paint': {
            'text-color': PastelPalette.waterLabel,
            'text-halo-color': PastelPalette.labelHalo,
            'text-halo-width': 1.2,
          },
        },
        {
          'id': 'road-label',
          'type': 'symbol',
          'source': sourceId,
          'source-layer': 'transportation_name',
          'minzoom': 14,
          'layout': {
            'symbol-placement': 'line',
            'text-field': ['coalesce', ['get', 'name:tr'], ['get', 'name']],
            'text-font': ['Noto Sans Regular'],
            'text-size': ['interpolate', ['linear'], ['zoom'], 14, 10, 18, 13],
          },
          'paint': {
            'text-color': PastelPalette.label,
            'text-halo-color': PastelPalette.labelHalo,
            'text-halo-width': 1.5,
          },
        },
        {
          'id': 'poi',
          'type': 'symbol',
          'source': sourceId,
          'source-layer': 'poi',
          'minzoom': 16,
          'filter': ['<=', ['get', 'rank'], 20],
          'layout': {
            'text-field': ['coalesce', ['get', 'name:tr'], ['get', 'name']],
            'text-font': ['Noto Sans Regular'],
            'text-size': 11,
            'text-max-width': 8,
          },
          'paint': {
            'text-color': '#9A8A9E',
            'text-halo-color': PastelPalette.labelHalo,
            'text-halo-width': 1.2,
          },
        },
        {
          'id': 'place-label',
          'type': 'symbol',
          'source': sourceId,
          'source-layer': 'place',
          'filter': [
            'in',
            ['get', 'class'],
            ['literal', ['city', 'town', 'village', 'suburb', 'quarter', 'neighbourhood']],
          ],
          'layout': {
            'text-field': ['coalesce', ['get', 'name:tr'], ['get', 'name']],
            'text-font': ['Noto Sans Bold'],
            'text-size': [
              'match',
              ['get', 'class'],
              'city', 18,
              'town', 15,
              13,
            ],
            'text-transform': 'none',
            'text-max-width': 8,
          },
          'paint': {
            'text-color': PastelPalette.label,
            'text-halo-color': PastelPalette.labelHalo,
            'text-halo-width': 2,
          },
        },
      ],
    };
  }

  static const List<Object> _heightExpr = [
    'case',
    [
      'all',
      [
        '==',
        ['coalesce', ['get', 'render_height'], omtUnknownHeightM],
        omtUnknownHeightM,
      ],
      ['==', ['coalesce', ['get', 'render_min_height'], 0], 0],
    ],
    unknownBuildingHeightM,
    ['get', 'render_height'],
  ];

  static Map<String, dynamic> _fill(
    String id,
    String sourceLayer,
    String color, {
    List<Object>? filter,
  }) =>
      {
        'id': id,
        'type': 'fill',
        'source': sourceId,
        'source-layer': sourceLayer,
        'filter': ?filter,
        'paint': {'fill-color': color, 'fill-antialias': true},
      };

  static List<Map<String, dynamic>> _roads() {
    // (sınıflar, dolgu rengi, z12 genişlik, z18 genişlik)
    final classes = <(List<String>, String, double, double)>[
      (['path', 'track'], PastelPalette.path, 0.5, 2),
      (['minor', 'service'], PastelPalette.roadMinor, 0.8, 9),
      (['tertiary', 'secondary'], PastelPalette.roadSecondary, 1.2, 13),
      (['primary', 'trunk'], PastelPalette.roadPrimary, 1.6, 16),
      (['motorway'], PastelPalette.roadMotorway, 2, 18),
    ];
    final layers = <Map<String, dynamic>>[];
    for (final (cls, color, w12, w18) in classes) {
      final filter = [
        'all',
        ['in', ['get', 'class'], ['literal', cls]],
        ['!=', ['get', 'brunnel'], 'tunnel'],
      ];
      final isPath = cls.first == 'path';
      if (!isPath) {
        layers.add({
          'id': 'road-${cls.first}-casing',
          'type': 'line',
          'source': sourceId,
          'source-layer': 'transportation',
          'filter': filter,
          'layout': {'line-cap': 'round', 'line-join': 'round'},
          'paint': {
            'line-color': PastelPalette.roadCasing,
            'line-width': ['interpolate', ['exponential', 1.5], ['zoom'], 12, w12 + 1, 18, w18 + 3],
          },
        });
      }
      layers.add({
        'id': 'road-${cls.first}',
        'type': 'line',
        'source': sourceId,
        'source-layer': 'transportation',
        'filter': filter,
        'layout': {'line-cap': 'round', 'line-join': 'round'},
        'paint': {
          'line-color': color,
          'line-width': ['interpolate', ['exponential', 1.5], ['zoom'], 12, w12, 18, w18],
          if (isPath) 'line-dasharray': [1.5, 1.5],
        },
      });
    }
    return layers;
  }
}
