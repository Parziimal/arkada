import 'dart:async';

import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/map_style/map_theme.dart';
import '../theme/accent.dart';
import '../theme/arkada_theme.dart' show parseThemeMode;
import 'providers.dart';

/// Harita görünümü: yürüyüş (3B, eğik kamera) ya da araç (2B kuş bakışı).
/// Eski "normal" modu araçla neredeyse aynıydı, kaldırıldı; kayıtlı "normal"
/// değeri araca döner.
enum MapMode { walking, driving }

class AppSettings {
  const AppSettings({
    required this.localeCode,
    required this.ghostMode,
    this.ghostUntil,
    required this.mapMode,
    required this.backgroundSharing,
    required this.onboardingDone,
    this.crashReports = true,
    this.themeMode = ThemeMode.system,
    this.introSeen = true,
    this.mapTheme = MapThemeId.pastel,
    this.autoNightMap = false,
    this.seasonalMap = false,
    this.accent = AccentColor.pink,
    this.shareBattery = false,
    this.navVoice = false,
    this.snowfall = false,
    this.eventAlerts = true,
  });

  final String localeCode; // 'tr' | 'en'
  final bool ghostMode;

  /// Süreli hayalet mod (D134): bu anda kendiliğinden kapanır; null: ben
  /// kapatana kadar (ya da hayalet mod kapalı).
  final DateTime? ghostUntil;
  final MapMode mapMode;

  /// Kullanıcı arka planda paylaşmayı istedi mi (izin ayrıca gerekli).
  final bool backgroundSharing;
  final bool onboardingDone;

  /// Çökme raporları gönderilsin mi (D73). Rıza verilmeden hiç gönderilmez;
  /// rızadan sonra varsayılan açık, Ayarlar'dan kapatılır.
  final bool crashReports;

  /// Görünüm: sistem (varsayılan) / açık / koyu (D77).
  final ThemeMode themeMode;

  /// Girişten önceki karşılama sayfaları görüldü/atlandı mı (§4.9, D85).
  final bool introSeen;

  /// Seçili harita teması (D87).
  final MapThemeId mapTheme;

  /// Güneş batınca harita kendiliğinden Gece temasına geçsin mi (D87).
  final bool autoNightMap;

  /// Kış aylarında gündüz teması kendiliğinden Kış olsun mu (D129).
  final bool seasonalMap;

  /// Vurgu rengi (D106).
  final AccentColor accent;

  /// Pil durumum konumumu tam görenlere gitsin mi (D116). Varsayılan kapalı.
  final bool shareBattery;

  /// Navigasyonda sesli yönlendirme (D117). Varsayılan kapalı; seçim hatırlanır.
  final bool navVoice;

  /// Kış temasında haritanın üstünde hafif kar yağışı (D139). Sürekli çizim
  /// gerektirdiği için (pil) varsayılan kapalı.
  final bool snowfall;

  /// Uygulama arka plandayken istek, davet, dürt ve mesaj için telefon
  /// bildirimi (D149). Android'de varsayılan açık, iOS'ta kullanıcı açınca izin
  /// istenir; telefonun bildirim izni ayrıca gerekir.
  final bool eventAlerts;

  Locale get locale => Locale(localeCode);

  static const _keep = Object();

  AppSettings copyWith({
    String? localeCode,
    bool? ghostMode,
    Object? ghostUntil = _keep,
    MapMode? mapMode,
    bool? backgroundSharing,
    bool? onboardingDone,
    bool? crashReports,
    ThemeMode? themeMode,
    bool? introSeen,
    MapThemeId? mapTheme,
    bool? autoNightMap,
    bool? seasonalMap,
    AccentColor? accent,
    bool? shareBattery,
    bool? navVoice,
    bool? snowfall,
    bool? eventAlerts,
  }) =>
      AppSettings(
        localeCode: localeCode ?? this.localeCode,
        ghostMode: ghostMode ?? this.ghostMode,
        ghostUntil: identical(ghostUntil, _keep) ? this.ghostUntil : ghostUntil as DateTime?,
        mapMode: mapMode ?? this.mapMode,
        backgroundSharing: backgroundSharing ?? this.backgroundSharing,
        onboardingDone: onboardingDone ?? this.onboardingDone,
        crashReports: crashReports ?? this.crashReports,
        themeMode: themeMode ?? this.themeMode,
        introSeen: introSeen ?? this.introSeen,
        mapTheme: mapTheme ?? this.mapTheme,
        autoNightMap: autoNightMap ?? this.autoNightMap,
        seasonalMap: seasonalMap ?? this.seasonalMap,
        accent: accent ?? this.accent,
        shareBattery: shareBattery ?? this.shareBattery,
        navVoice: navVoice ?? this.navVoice,
        snowfall: snowfall ?? this.snowfall,
        eventAlerts: eventAlerts ?? this.eventAlerts,
      );
}

class SettingsController extends Notifier<AppSettings> {
  static const _kLocale = 'locale';
  static const _kGhost = 'ghost';
  static const _kGhostUntil = 'ghostUntil';
  static const _kMapMode = 'mapMode';
  static const _kBackground = 'backgroundSharing';
  static const _kOnboarding = 'onboardingDone';
  static const _kCrashReports = 'crashReports';
  static const _kThemeMode = 'themeMode';
  static const _kIntro = 'introSeen';
  static const _kMapTheme = 'mapTheme';
  static const _kAutoNight = 'autoNightMap';
  static const _kSeasonal = 'seasonalMap';
  static const _kAccent = 'accent';
  static const _kShareBattery = 'shareBattery';
  static const _kNavVoice = 'navVoice';
  static const _kSnowfall = 'snowfall';
  static const _kEventAlerts = 'eventAlerts';

  Timer? _ghostTimer;

  @override
  AppSettings build() {
    final prefs = ref.watch(sharedPrefsProvider);
    final systemLang =
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    ref.onDispose(() => _ghostTimer?.cancel());
    // Süreli hayalet mod (D134): uygulama kapalıyken süre dolduysa açılışta
    // kapalı başlar; dolmadıysa bitişte kendiliğinden kapanır.
    var ghost = prefs.getBool(_kGhost) ?? false;
    final untilMs = prefs.getInt(_kGhostUntil);
    DateTime? until = untilMs == null ? null : DateTime.fromMillisecondsSinceEpoch(untilMs);
    if (!ghost) {
      until = null;
    } else if (until != null && !until.isAfter(DateTime.now())) {
      ghost = false;
      until = null;
      prefs.setBool(_kGhost, false);
      prefs.remove(_kGhostUntil);
    }
    _scheduleGhostEnd(until);
    return AppSettings(
      localeCode:
          prefs.getString(_kLocale) ?? (systemLang == 'tr' ? 'tr' : 'en'),
      ghostMode: ghost,
      ghostUntil: until,
      mapMode: MapMode.values.firstWhere(
        (m) => m.name == prefs.getString(_kMapMode),
        orElse: () => MapMode.driving,
      ),
      backgroundSharing: prefs.getBool(_kBackground) ?? true,
      onboardingDone: prefs.getBool(_kOnboarding) ?? false,
      crashReports: prefs.getBool(_kCrashReports) ?? true,
      themeMode: parseThemeMode(prefs.getString(_kThemeMode)),
      // Güncelleyen eski kullanıcı (izin akışını bitirmiş) karşılamayı görmez.
      introSeen: prefs.getBool(_kIntro) ?? prefs.getBool(_kOnboarding) ?? false,
      mapTheme: MapThemeId.values.firstWhere(
        (t) => t.name == prefs.getString(_kMapTheme),
        orElse: () => MapThemeId.pastel,
      ),
      autoNightMap: prefs.getBool(_kAutoNight) ?? false,
      seasonalMap: prefs.getBool(_kSeasonal) ?? false,
      accent: AccentColor.parse(prefs.getString(_kAccent)),
      shareBattery: prefs.getBool(_kShareBattery) ?? false,
      navVoice: prefs.getBool(_kNavVoice) ?? false,
      snowfall: prefs.getBool(_kSnowfall) ?? false,
      // iOS'ta izin ancak kullanıcı açınca istenir (izin penceresi); Android'de
      // bildirim izni konum izin akışında zaten soruldu.
      eventAlerts: prefs.getBool(_kEventAlerts) ?? defaultTargetPlatform != TargetPlatform.iOS,
    );
  }

  void setAccent(AccentColor accent) {
    ref.read(sharedPrefsProvider).setString(_kAccent, accent.name);
    state = state.copyWith(accent: accent);
  }

  void setShareBattery(bool value) {
    ref.read(sharedPrefsProvider).setBool(_kShareBattery, value);
    state = state.copyWith(shareBattery: value);
  }

  void setNavVoice(bool value) {
    ref.read(sharedPrefsProvider).setBool(_kNavVoice, value);
    state = state.copyWith(navVoice: value);
  }

  void setEventAlerts(bool value) {
    ref.read(sharedPrefsProvider).setBool(_kEventAlerts, value);
    state = state.copyWith(eventAlerts: value);
  }

  void setSnowfall(bool value) {
    ref.read(sharedPrefsProvider).setBool(_kSnowfall, value);
    state = state.copyWith(snowfall: value);
  }

  void setLocale(String code) {
    ref.read(sharedPrefsProvider).setString(_kLocale, code);
    state = state.copyWith(localeCode: code);
  }

  /// [until] verilirse hayalet mod o anda kendiliğinden kapanır (D134).
  void setGhostMode(bool ghost, {DateTime? until}) {
    final prefs = ref.read(sharedPrefsProvider);
    final end = ghost ? until : null;
    prefs.setBool(_kGhost, ghost);
    if (end == null) {
      prefs.remove(_kGhostUntil);
    } else {
      prefs.setInt(_kGhostUntil, end.millisecondsSinceEpoch);
    }
    _scheduleGhostEnd(end);
    state = state.copyWith(ghostMode: ghost, ghostUntil: end);
  }

  /// Uygulama arka planda donmuşsa (iOS) zamanlayıcı geri dönünce hemen
  /// çalışır; kapatılmışsa açılışta [build] kapatır.
  void _scheduleGhostEnd(DateTime? until) {
    _ghostTimer?.cancel();
    _ghostTimer = null;
    if (until == null) return;
    final left = until.difference(DateTime.now());
    _ghostTimer = Timer(left.isNegative ? Duration.zero : left, () {
      if (state.ghostMode && state.ghostUntil == until) setGhostMode(false);
    });
  }

  void setMapMode(MapMode mode) {
    ref.read(sharedPrefsProvider).setString(_kMapMode, mode.name);
    state = state.copyWith(mapMode: mode);
  }

  void setBackgroundSharing(bool value) {
    ref.read(sharedPrefsProvider).setBool(_kBackground, value);
    state = state.copyWith(backgroundSharing: value);
  }

  void setCrashReports(bool value) {
    ref.read(sharedPrefsProvider).setBool(_kCrashReports, value);
    state = state.copyWith(crashReports: value);
  }

  void setThemeMode(ThemeMode mode) {
    ref.read(sharedPrefsProvider).setString(_kThemeMode, mode.name);
    state = state.copyWith(themeMode: mode);
  }

  void setMapTheme(MapThemeId theme) {
    ref.read(sharedPrefsProvider).setString(_kMapTheme, theme.name);
    state = state.copyWith(mapTheme: theme);
  }

  void setAutoNightMap(bool value) {
    ref.read(sharedPrefsProvider).setBool(_kAutoNight, value);
    state = state.copyWith(autoNightMap: value);
  }

  void setSeasonalMap(bool value) {
    ref.read(sharedPrefsProvider).setBool(_kSeasonal, value);
    state = state.copyWith(seasonalMap: value);
  }

  void setIntroSeen() {
    ref.read(sharedPrefsProvider).setBool(_kIntro, true);
    state = state.copyWith(introSeen: true);
  }

  void setOnboardingDone() {
    ref.read(sharedPrefsProvider).setBool(_kOnboarding, true);
    state = state.copyWith(onboardingDone: true);
  }
}

final settingsProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);
