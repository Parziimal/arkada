import 'package:material_ui/material_ui.dart';

import 'accent.dart';

export 'accent.dart';

/// Uygulamanın yazı tipi (pubspec.yaml, D103).
const appFontFamily = 'Nunito';

/// Arkada'nın pastel paleti. Harita işaretleri ve haritanın üstündeki pastel
/// şeritler bu sabit renkleri kullanır.
class AppColors {
  static const pink = Color(0xFFFF8FAB);
  static const lavender = Color(0xFFCDB4DB);
  static const mint = Color(0xFFB9FBC0);
  static const cream = Color(0xFFFBF6EF);
  static const ink = Color(0xFF4A3F55);

  /// Açık temada kart dışı yüzeyler (alt pencere, menü): kremden bir ton açık.
  static const creamSurface = Color(0xFFFFFBF7);

  // Koyu tema (GELISTIRME_PLANI §4.3, D77).
  static const night = Color(0xFF17141F);
  static const nightSurface = Color(0xFF221D2E);
  static const nightInput = Color(0xFF2A2438);
  static const nightInk = Color(0xFFEDE7F6);
  static const nightMuted = Color(0xFFB9AFC8);
  static const nightSecondary = Color(0xFFB79CED);
  static const nightSuccess = Color(0xFF7EDC9B);
  static const nightError = Color(0xFFFF6B81);
  static const nightOnError = Color(0xFF3A0A14);

  /// Koyu temada pembe düğmenin yazısı (aynı tonun çok koyusu).
  static const nightOnPink = Color(0xFF3A1027);

  /// Gece haritasının üstündeki kartlar: harita zemininden (#1E1B2E) ayrışsın
  /// diye uygulamanın koyu kartından biraz açık (D88).
  static const nightChrome = Color(0xFF342D47);
}

/// Temaya göre değişen, Material renk şemasında karşılığı olmayan renkler
/// (D77). Kodda sabit renk yerine bunlar kullanılır; koyu temada "beyaz kart"
/// sürprizi olmasın.
@immutable
class ArkadaColors extends ThemeExtension<ArkadaColors> {
  const ArkadaColors({required this.roseTint, required this.lavenderTint});

  /// Öne çıkan satır: gelen arkadaşlık isteği, arkadaş kartındaki durum.
  final Color roseTint;

  /// Bilgi kartı: hayalet mod açıklaması.
  final Color lavenderTint;

  static const light = ArkadaColors(
    roseTint: Color(0xFFFFF0F4),
    lavenderTint: Color(0xFFEDE7F6),
  );

  static const dark = ArkadaColors(
    roseTint: Color(0xFF3A2433),
    lavenderTint: Color(0xFF2E2640),
  );

  static ArkadaColors of(BuildContext context) =>
      Theme.of(context).extension<ArkadaColors>() ?? light;

  @override
  ArkadaColors copyWith({Color? roseTint, Color? lavenderTint}) => ArkadaColors(
        roseTint: roseTint ?? this.roseTint,
        lavenderTint: lavenderTint ?? this.lavenderTint,
      );

  @override
  ArkadaColors lerp(ArkadaColors? other, double t) {
    if (other == null) return this;
    return ArkadaColors(
      roseTint: Color.lerp(roseTint, other.roseTint, t)!,
      lavenderTint: Color.lerp(lavenderTint, other.lavenderTint, t)!,
    );
  }
}

/// Seçili vurgu rengi (D106). Haritanın üstündeki denetimler
/// ([MapChromeTheme]) uygulamanın temasından değil haritadan renk alır; vurgu
/// rengini buradan okur.
@immutable
class AccentTheme extends ThemeExtension<AccentTheme> {
  const AccentTheme(this.accent);

  final AccentColor accent;

  static AccentColor of(BuildContext context) =>
      Theme.of(context).extension<AccentTheme>()?.accent ?? AccentColor.pink;

  @override
  AccentTheme copyWith({AccentColor? accent}) => AccentTheme(accent ?? this.accent);

  @override
  AccentTheme lerp(AccentTheme? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

/// Uygulama teması: açık (pastel krem) ya da koyu (gece moru), seçili vurgu
/// rengiyle (D106). Açık temada vurgu rengi Material'ın tohum rengidir:
/// düğmeler aynı tonun okunaklı koyusu olur. Koyu temada düğme pastel tonun
/// kendisidir, üstündeki yazı aynı tonun çok koyusu.
ThemeData buildTheme([
  Brightness brightness = Brightness.light,
  AccentColor accent = AccentColor.pink,
]) {
  final dark = brightness == Brightness.dark;
  final scheme = dark
      ? ColorScheme.fromSeed(
          seedColor: accent.color,
          brightness: Brightness.dark,
          primary: accent.color,
          onPrimary: accent == AccentColor.pink ? AppColors.nightOnPink : accent.onColor,
          secondary: AppColors.nightSecondary,
          tertiary: AppColors.nightSuccess,
          error: AppColors.nightError,
          onError: AppColors.nightOnError,
          surface: AppColors.nightSurface,
          onSurface: AppColors.nightInk,
          onSurfaceVariant: AppColors.nightMuted,
        )
      : ColorScheme.fromSeed(
          seedColor: accent.color,
          brightness: Brightness.light,
          surface: AppColors.creamSurface,
        );
  final background = dark ? AppColors.night : AppColors.cream;
  final card = dark ? AppColors.nightSurface : Colors.white;
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    // Yuvarlak, sıcak yazı tipi (§4.8, D103). Emoji ve Türkçe dışı yazılar
    // sistemin yedek yazı tiplerinden gelir.
    fontFamily: appFontFamily,
    scaffoldBackgroundColor: background,
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: dark ? AppColors.nightInk : AppColors.ink,
      elevation: 0,
      centerTitle: true,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? AppColors.nightInput : Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    chipTheme: const ChipThemeData(shape: StadiumBorder()),
    extensions: [dark ? ArkadaColors.dark : ArkadaColors.light, AccentTheme(accent)],
  );
}

final _themes = <(Brightness, AccentColor), ThemeData>{};

/// Her tema bir kez kurulur: haritalı ekranlar her karede yeniden kurmasın.
ThemeData themeFor(Brightness brightness, [AccentColor accent = AccentColor.pink]) =>
    _themes.putIfAbsent((brightness, accent), () => buildTheme(brightness, accent));

/// Varsayılan (pembe) açık tema.
final ThemeData arkadaLightTheme = themeFor(Brightness.light);

/// Varsayılan (pembe) koyu tema.
final ThemeData arkadaDarkTheme = themeFor(Brightness.dark);

/// Haritanın üstündeki denetimler uygulamanın temasını değil haritanın
/// koyuluğunu izler (D77, D88): açık haritada açık, Gece harita temasında
/// koyu. Uygulama koyu temadayken pastel harita üstünde denetimler açık kalır.
///
/// Buradan açılan alt pencereler ve sayfalar, çağıranın bağlamı bu
/// sarmalayıcının dışında olduğu sürece uygulamanın temasını kullanır.
class MapChromeTheme extends StatelessWidget {
  const MapChromeTheme({super.key, required this.child, this.dark = false});

  final Widget child;

  /// Harita koyu temada mı (Gece).
  final bool dark;

  @override
  Widget build(BuildContext context) => Theme(
        data: themeFor(dark ? Brightness.dark : Brightness.light, AccentTheme.of(context)),
        child: child,
      );
}

/// Harita üstündeki kart ve düğmelerin zemini: açık haritada beyaz, gece
/// haritasında koyu kart (D88).
Color mapChromeSurface(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? AppColors.nightChrome : Colors.white;

/// Harita üstündeki simge ve yazıların rengi.
Color mapChromeInk(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? AppColors.nightInk : AppColors.ink;

/// "Görünüm" ayarının kayıtlı değeri.
ThemeMode parseThemeMode(String? raw) => switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
