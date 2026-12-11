import 'package:material_ui/material_ui.dart';

/// Arkada'nın pastel paleti. Haritanın üstündeki denetimler ve harita
/// işaretleri bu sabit renkleri kullanır (harita şimdilik hep açık renkli).
class AppColors {
  static const pink = Color(0xFFFF8FAB);
  static const lavender = Color(0xFFCDB4DB);
  static const mint = Color(0xFFB9FBC0);
  static const cream = Color(0xFFFBF6EF);
  static const ink = Color(0xFF4A3F55);

  // Koyu tema (GELISTIRME_PLANI §4.3, D77).
  static const night = Color(0xFF17141F);
  static const nightSurface = Color(0xFF221D2E);
  static const nightInput = Color(0xFF2A2438);
  static const nightInk = Color(0xFFEDE7F6);
  static const nightMuted = Color(0xFFB9AFC8);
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

/// Uygulama teması: açık (pastel krem) ya da koyu (gece moru).
ThemeData buildTheme([Brightness brightness = Brightness.light]) {
  final dark = brightness == Brightness.dark;
  final scheme = dark
      ? ColorScheme.fromSeed(
          seedColor: AppColors.pink,
          brightness: Brightness.dark,
          primary: AppColors.pink,
          onPrimary: const Color(0xFF3A1027),
          secondary: const Color(0xFFB79CED),
          tertiary: const Color(0xFF7EDC9B),
          error: const Color(0xFFFF6B81),
          onError: const Color(0xFF3A0A14),
          surface: AppColors.nightSurface,
          onSurface: AppColors.nightInk,
          onSurfaceVariant: AppColors.nightMuted,
        )
      : ColorScheme.fromSeed(
          seedColor: AppColors.pink,
          brightness: Brightness.light,
          surface: const Color(0xFFFFFBF7),
        );
  final background = dark ? AppColors.night : AppColors.cream;
  final card = dark ? AppColors.nightSurface : Colors.white;
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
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
    extensions: [dark ? ArkadaColors.dark : ArkadaColors.light],
  );
}

/// Açık tema bir kez kurulur: haritalı ekranlar her karede yeniden kurmasın.
final ThemeData arkadaLightTheme = buildTheme();

/// Haritanın üstündeki denetimler haritayla aynı (açık) temada kalır (D77).
/// Harita şimdilik hep açık renkli; koyu harita teması (§4.5) gelince bu
/// sarmalayıcı haritanın koyuluğunu izleyecek.
///
/// Buradan açılan alt pencereler ve sayfalar, çağıranın bağlamı bu
/// sarmalayıcının dışında olduğu sürece uygulamanın temasını kullanır.
class MapChromeTheme extends StatelessWidget {
  const MapChromeTheme({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(data: arkadaLightTheme, child: child);
}

/// "Görünüm" ayarının kayıtlı değeri.
ThemeMode parseThemeMode(String? raw) => switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
