/// Harita temaları (GELISTIRME_PLANI §4.5, DECISIONS D87).
///
/// Plandaki tablonun ilk üç teması: Pastel (varsayılan), Gece, Kâğıt; ayrıca
/// erişilebilirlik için Yüksek kontrast (D113); Okyanus, Orman, Gün batımı,
/// Neon, Retro atlas ve Kış (D129). Tabloda
/// olmayan ara renkler (arazi kullanımı, yol kenarı, hale…) her temanın
/// karakterine göre seçildi. Pastel'in değerleri önceki `PastelPalette` ile
/// birebir aynı: CI'daki piksel kontrolü (`scripts/ci/map_check.py`) bu
/// renkleri arıyor.
enum MapThemeId { pastel, night, paper, contrast, ocean, forest, sunset, neon, atlas, winter }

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
    this.casingExtra = (1, 3),
    this.haloScale = 1,
    this.flatBuildings = false,
    this.roadGlow = false,
    this.avatarRing,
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

  /// Yol kenarının dolgudan ne kadar geniş olduğu (zoom 12'de, zoom 18'de).
  final (double, double) casingExtra;

  /// Etiket halelerinin kalınlık çarpanı.
  final double haloScale;

  /// Yürüyüş modunda bile 3B bina yok: kalabalığı azaltır (Yüksek kontrast).
  final bool flatBuildings;

  /// Ana yollar ve otoyollar kendi renginde bulanık bir parıltıyla çizilir
  /// (Neon, D129).
  final bool roadGlow;

  /// Arkadaş avatarlarının halkası (`#RRGGBB`); null: beyaz. Benim halkam her
  /// temada vurgu rengimde kalır (D106). Neon'da ana yollarla aynı camgöbeği
  /// (D138).
  final String? avatarRing;

  static MapPalette of(MapThemeId id) => switch (id) {
        MapThemeId.pastel => pastel,
        MapThemeId.night => night,
        MapThemeId.paper => paper,
        MapThemeId.contrast => contrast,
        MapThemeId.ocean => ocean,
        MapThemeId.forest => forest,
        MapThemeId.sunset => sunset,
        MapThemeId.neon => neon,
        MapThemeId.atlas => atlas,
        MapThemeId.winter => winter,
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

  /// Yüksek kontrast (D113, plan §4.5 #4 ve §6): beyaz zemin, siyah ve kalın
  /// yol kenarları, siyah yazı ve kalın haleler, düz binalar. Telefonda
  /// "kontrastı artır" açıksa Görünüm'de önerilir.
  static const contrast = MapPalette(
    id: MapThemeId.contrast,
    dark: false,
    background: '#FFFFFF',
    water: '#5AA9F5',
    waterLine: '#2F7FD0',
    park: '#7FD17F',
    wood: '#5FB85F',
    grass: '#A8E0A8',
    sand: '#F2E3A0',
    residential: '#F2F2F2',
    commercial: '#F7E4E4',
    industrial: '#E6E6EE',
    hospital: '#FCDADA',
    school: '#FFF0BF',
    building: '#BDBDBD',
    buildingOutline: '#4A4A4A',
    buildingLow: '#CCCCCC',
    buildingHigh: '#8A8A8A',
    roadMinor: '#FFFFFF',
    roadCasing: '#000000',
    roadSecondary: '#FFF59D',
    roadPrimary: '#FFD400',
    roadMotorway: '#FF7A00',
    path: '#4A4A4A',
    rail: '#333333',
    label: '#000000',
    labelHalo: '#FFFFFF',
    waterLabel: '#002E5E',
    poiLabel: '#1F1F1F',
    boundary: '#555555',
    casingExtra: (2, 6),
    haloScale: 1.7,
    flatBuildings: true,
  );

  /// Maviler, ferah (D129, plan §4.5 #5).
  static const ocean = MapPalette(
    id: MapThemeId.ocean,
    dark: false,
    background: '#EEF6FA',
    water: '#86CBEA',
    waterLine: '#6FBCE0',
    park: '#CDEBDF',
    wood: '#BEE3D3',
    grass: '#DCF0E8',
    sand: '#F3EDDA',
    residential: '#E6F0F6',
    commercial: '#E9EDF7',
    industrial: '#E3E9EF',
    hospital: '#F6E6EC',
    school: '#EEF3E2',
    building: '#D3E3EE',
    buildingOutline: '#BDD3E3',
    buildingLow: '#DFEBF3',
    buildingHigh: '#9FC3DB',
    roadMinor: '#FFFFFF',
    roadCasing: '#C9DCE8',
    roadSecondary: '#E2F1FB',
    roadPrimary: '#BEE3F8',
    roadMotorway: '#8DC9EE',
    path: '#A9C9DC',
    rail: '#B8CAD6',
    label: '#24506B',
    labelHalo: '#FFFFFF',
    waterLabel: '#1D4F6E',
    poiLabel: '#3B6680',
    boundary: '#A9C2D3',
  );

  /// Toprak ve yeşil (D129, #6).
  static const forest = MapPalette(
    id: MapThemeId.forest,
    dark: false,
    background: '#F3F1E7',
    water: '#A7D3D9',
    waterLine: '#8EC3CB',
    park: '#A9D8A0',
    wood: '#94CC8A',
    grass: '#C6E3B5',
    sand: '#EBDDB5',
    residential: '#ECE8DA',
    commercial: '#F0E6D8',
    industrial: '#E6E2D6',
    hospital: '#F2E0DA',
    school: '#F3EBCF',
    building: '#D9D3C1',
    buildingOutline: '#C7BFA8',
    buildingLow: '#E3DECF',
    buildingHigh: '#B8AE92',
    roadMinor: '#FFFDF6',
    roadCasing: '#D3C9AE',
    roadSecondary: '#F7E7BF',
    roadPrimary: '#F2D59A',
    roadMotorway: '#E7B56F',
    path: '#BFA77F',
    rail: '#BDB5A0',
    label: '#3E4A35',
    labelHalo: '#FFFDF6',
    waterLabel: '#245860',
    poiLabel: '#4F5A45',
    boundary: '#C2B996',
  );

  /// Şeftali, pembe, mor (D129, #7).
  static const sunset = MapPalette(
    id: MapThemeId.sunset,
    dark: false,
    background: '#FFEFE5',
    water: '#C3B8F0',
    waterLine: '#AFA2EA',
    park: '#FAD6C4',
    wood: '#F5C7B0',
    grass: '#FCE3D4',
    sand: '#FBE6C8',
    residential: '#FDE7DD',
    commercial: '#FDE2E0',
    industrial: '#F3E1E8',
    hospital: '#FCDDE4',
    school: '#FFEED6',
    building: '#F7C8C2',
    buildingOutline: '#EDB3AC',
    buildingLow: '#FAD8D3',
    buildingHigh: '#E89BB1',
    roadMinor: '#FFFFFF',
    roadCasing: '#F0C8BC',
    roadSecondary: '#FFE0C8',
    roadPrimary: '#FFC59E',
    roadMotorway: '#FF9E8C',
    path: '#E6A9BE',
    rail: '#DDB7C4',
    label: '#6A3E5A',
    labelHalo: '#FFFFFF',
    waterLabel: '#4E3F8F',
    poiLabel: '#7A4A68',
    boundary: '#E0B0C4',
  );

  /// Koyu zemin, parlayan yollar (D129, #8). Gece gibi koyu: otomatik gece
  /// bunu değiştirmez, harita denetimleri koyu.
  static const neon = MapPalette(
    id: MapThemeId.neon,
    dark: true,
    background: '#0D0F1A',
    water: '#0F2A44',
    waterLine: '#14385C',
    park: '#0F2B22',
    wood: '#0D261E',
    grass: '#112E25',
    sand: '#262318',
    residential: '#111427',
    commercial: '#17142A',
    industrial: '#131526',
    hospital: '#1E1224',
    school: '#1E1C1A',
    building: '#191D33',
    buildingOutline: '#262B4A',
    buildingLow: '#151930',
    buildingHigh: '#2C2F5A',
    roadMinor: '#232846',
    roadCasing: '#07080F',
    roadSecondary: '#3A3F7A',
    roadPrimary: '#00E5FF',
    roadMotorway: '#FF2BD6',
    path: '#3A3170',
    rail: '#2F3358',
    label: '#E6E9FF',
    labelHalo: '#0D0F1A',
    waterLabel: '#6FD3FF',
    poiLabel: '#B3B9E6',
    boundary: '#3B3F7A',
    roadGlow: true,
    avatarRing: '#00E5FF',
  );

  /// Sepya, eski harita; yollar kahverengi kenarlı (D129, #9).
  static const atlas = MapPalette(
    id: MapThemeId.atlas,
    dark: false,
    background: '#F4E9D2',
    water: '#A9C7C4',
    waterLine: '#93B6B2',
    park: '#CFD8A8',
    wood: '#BCC994',
    grass: '#DDE2B9',
    sand: '#EEDDB4',
    residential: '#EFE2C8',
    commercial: '#F2DEC6',
    industrial: '#E7DCC6',
    hospital: '#F1D8C8',
    school: '#F3E4BE',
    building: '#DCC9A6',
    buildingOutline: '#C7B088',
    buildingLow: '#E6D7B9',
    buildingHigh: '#BFA780',
    roadMinor: '#FBF4E4',
    roadCasing: '#A6825A',
    roadSecondary: '#F2DDB0',
    roadPrimary: '#E9C98F',
    roadMotorway: '#D99A6C',
    path: '#B89870',
    rail: '#A8957A',
    label: '#5A4632',
    labelHalo: '#FBF4E4',
    waterLabel: '#244B48',
    poiLabel: '#6B5640',
    boundary: '#B59A78',
  );

  /// Karlı, buz mavisi; parklar karla kaplı (D129, #10). "Mevsimsel tema"
  /// açıksa kış aylarında kendiliğinden.
  static const winter = MapPalette(
    id: MapThemeId.winter,
    dark: false,
    background: '#F4F8FB',
    water: '#BFD9EA',
    waterLine: '#A9CBE0',
    park: '#E3EEF2',
    wood: '#D6E4EA',
    grass: '#EAF2F5',
    sand: '#EFEDE6',
    residential: '#EDF2F7',
    commercial: '#EFEFF6',
    industrial: '#E9EDF2',
    hospital: '#F5ECF0',
    school: '#F2F2EA',
    building: '#E8EEF5',
    buildingOutline: '#D3DDE8',
    buildingLow: '#EFF3F8',
    buildingHigh: '#C8D6E5',
    roadMinor: '#FFFFFF',
    roadCasing: '#D5DFE8',
    roadSecondary: '#EAF1F8',
    roadPrimary: '#DCE8F3',
    roadMotorway: '#C7D9EA',
    path: '#B9C8D6',
    rail: '#C3CDD8',
    label: '#425566',
    labelHalo: '#FFFFFF',
    waterLabel: '#2D5675',
    poiLabel: '#506375',
    boundary: '#BCC9D6',
  );
}
