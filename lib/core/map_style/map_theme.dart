/// Harita temaları (GELISTIRME_PLANI §4.5, DECISIONS D87).
///
/// Plandaki tablonun ilk üç teması: Pastel (varsayılan), Gece, Kâğıt. Tabloda
/// olmayan ara renkler (arazi kullanımı, yol kenarı, hale…) her temanın
/// karakterine göre seçildi. Pastel'in değerleri önceki `PastelPalette` ile
/// birebir aynı: CI'daki piksel kontrolü (`scripts/ci/map_check.py`) bu
/// renkleri arıyor.
enum MapThemeId { pastel, night, paper }

/// Bir harita temasının renkleri (`#RRGGBB`).
class MapPalette {
  const MapPalette({
    required this.id,
    required this.dark,
    required this.background,
    required this.water,
    required this.waterLine,
    required this.park,
    required this.wood,
    required this.grass,
    required this.sand,
    required this.residential,
    required this.commercial,
    required this.industrial,
    required this.hospital,
    required this.school,
    required this.building,
    required this.buildingOutline,
    required this.buildingLow,
    required this.buildingHigh,
    required this.roadMinor,
    required this.roadCasing,
    required this.roadSecondary,
    required this.roadPrimary,
    required this.roadMotorway,
    required this.path,
    required this.rail,
    required this.label,
    required this.labelHalo,
    required this.waterLabel,
    required this.poiLabel,
    required this.boundary,
    this.waterGlow,
  });

  final MapThemeId id;

  /// Koyu zeminli tema mı (gece).
  final bool dark;

  final String background;
  final String water;
  final String waterLine;
  final String park;
  final String wood;
  final String grass;
  final String sand;
  final String residential;
  final String commercial;
  final String industrial;
  final String hospital;
  final String school;
  final String building;
  final String buildingOutline;
  final String buildingLow;
  final String buildingHigh;
  final String roadMinor;
  final String roadCasing;
  final String roadSecondary;
  final String roadPrimary;
  final String roadMotorway;
  final String path;
  final String rail;

  /// Yol ve yer adları (zemine karşı ≥ 4,5:1).
  final String label;
  final String labelHalo;

  /// Su adları (suya karşı ≥ 4,5:1).
  final String waterLabel;

  /// Mekân adları (zemine karşı ≥ 4,5:1).
  final String poiLabel;
  final String boundary;

  /// Kıyı boyunca yumuşak parıltı (yalnız Gece, D93); null: yok.
  final String? waterGlow;

  static MapPalette of(MapThemeId id) => switch (id) {
        MapThemeId.pastel => pastel,
        MapThemeId.night => night,
        MapThemeId.paper => paper,
      };

  /// Bugünkü, şekerleme tonlar.
  static const pastel = MapPalette(
    id: MapThemeId.pastel,
    dark: false,
    background: '#FBF6EF', // krem
    water: '#BFE3F2', // bebek mavisi
    waterLine: '#A9D6EA',
    park: '#CFEFC9', // nane yeşili
    wood: '#BFE6B8',
    grass: '#DDF3D2',
    sand: '#F7EBC8',
    residential: '#F6EEE6',
    commercial: '#FBE8E3',
    industrial: '#EFE7F3',
    hospital: '#FCE1E4',
    school: '#FFF3D6',
    building: '#EADFF2', // lavanta
    buildingOutline: '#DACBE6',
    buildingLow: '#F2E6F7',
    buildingHigh: '#C9B3E0',
    roadMinor: '#FFFFFF',
    roadCasing: '#EADCCD',
    roadSecondary: '#FFF4D6',
    roadPrimary: '#FFE3B8', // şeftali
    roadMotorway: '#FFC9B9', // mercan pastel
    path: '#E7C9D9',
    rail: '#D6CCE0',
    label: '#6B5E70',
    labelHalo: '#FFFFFF',
    waterLabel: '#355F75', // su üstünde 5,1:1 kontrast (WCAG AA)
    // Önce #9A8A9E'ydi: kremde 3,2:1, küçük yazı için düşük (D87).
    poiLabel: '#75677A',
    boundary: '#D9C7E4',
  );

  /// Koyu lacivert, yumuşak mor. Otomatik gece bunu kullanır.
  static const night = MapPalette(
    id: MapThemeId.night,
    dark: true,
    background: '#1E1B2E',
    water: '#22385A',
    waterLine: '#2C4A73',
    park: '#1F3B33',
    wood: '#1C362F',
    grass: '#223A31',
    sand: '#38332A',
    residential: '#231F35',
    commercial: '#2B2236',
    industrial: '#262338',
    hospital: '#33222F',
    school: '#2F2A2B',
    building: '#2E2A45',
    buildingOutline: '#3B3657',
    buildingLow: '#2A2640',
    buildingHigh: '#6E5A7A', // yüksek binalar sıcak: ışıklı pencereler (D93)
    roadMinor: '#3A3452',
    roadCasing: '#151320',
    roadSecondary: '#4A3F60',
    roadPrimary: '#5B4B6E',
    roadMotorway: '#7A5C7E',
    path: '#4D3D58',
    rail: '#4A4562',
    label: '#E3DAF2',
    labelHalo: '#1E1B2E',
    waterLabel: '#9CC3E6',
    poiLabel: '#B9AFC8',
    boundary: '#4D4268',
    waterGlow: '#5C8FD6',
  );

  /// Gri-beyaz, sade; avatarlar öne çıkar.
  static const paper = MapPalette(
    id: MapThemeId.paper,
    dark: false,
    background: '#F7F7F5',
    water: '#D6E2EA',
    waterLine: '#C3D4DF',
    park: '#E6EDE3',
    wood: '#DCE6D8',
    grass: '#EBF0E8',
    sand: '#F1EEE5',
    residential: '#F2F2EF',
    commercial: '#F3EFEC',
    industrial: '#EFEFEC',
    hospital: '#F4ECEC',
    school: '#F4F2EA',
    building: '#E4E4E0',
    buildingOutline: '#D6D6D1',
    buildingLow: '#ECECE8',
    buildingHigh: '#CFCFCA',
    roadMinor: '#FFFFFF',
    roadCasing: '#E0DED8',
    roadSecondary: '#F6F4EF',
    roadPrimary: '#ECE8DF',
    roadMotorway: '#E3DACB',
    path: '#DAD4CE',
    rail: '#D3D3CE',
    label: '#4F5358',
    labelHalo: '#FFFFFF',
    waterLabel: '#3D5E73',
    poiLabel: '#62666B',
    boundary: '#D1D1CC',
  );
}
