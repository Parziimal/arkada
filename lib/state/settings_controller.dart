import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// Harita görünümü: yürüyüş (3B, eğik kamera) ya da araç (2B kuş bakışı).
/// Eski "normal" modu araçla neredeyse aynıydı, kaldırıldı; kayıtlı "normal"
/// değeri araca döner.
enum MapMode { walking, driving }

class AppSettings {
  const AppSettings({
    required this.localeCode,
    required this.ghostMode,
    required this.mapMode,
    required this.backgroundSharing,
    required this.onboardingDone,
  });

  final String localeCode; // 'tr' | 'en'
  final bool ghostMode;
  final MapMode mapMode;

  /// Kullanıcı arka planda paylaşmayı istedi mi (izin ayrıca gerekli).
  final bool backgroundSharing;
  final bool onboardingDone;

  Locale get locale => Locale(localeCode);

  AppSettings copyWith({
    String? localeCode,
    bool? ghostMode,
    MapMode? mapMode,
    bool? backgroundSharing,
    bool? onboardingDone,
  }) =>
      AppSettings(
        localeCode: localeCode ?? this.localeCode,
        ghostMode: ghostMode ?? this.ghostMode,
        mapMode: mapMode ?? this.mapMode,
        backgroundSharing: backgroundSharing ?? this.backgroundSharing,
        onboardingDone: onboardingDone ?? this.onboardingDone,
      );
}

class SettingsController extends Notifier<AppSettings> {
  static const _kLocale = 'locale';
  static const _kGhost = 'ghost';
  static const _kMapMode = 'mapMode';
  static const _kBackground = 'backgroundSharing';
  static const _kOnboarding = 'onboardingDone';

  @override
  AppSettings build() {
    final prefs = ref.watch(sharedPrefsProvider);
    final systemLang =
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    return AppSettings(
      localeCode:
          prefs.getString(_kLocale) ?? (systemLang == 'tr' ? 'tr' : 'en'),
      ghostMode: prefs.getBool(_kGhost) ?? false,
      mapMode: MapMode.values.firstWhere(
        (m) => m.name == prefs.getString(_kMapMode),
        orElse: () => MapMode.driving,
      ),
      backgroundSharing: prefs.getBool(_kBackground) ?? true,
      onboardingDone: prefs.getBool(_kOnboarding) ?? false,
    );
  }

  void setLocale(String code) {
    ref.read(sharedPrefsProvider).setString(_kLocale, code);
    state = state.copyWith(localeCode: code);
  }

  void setGhostMode(bool ghost) {
    ref.read(sharedPrefsProvider).setBool(_kGhost, ghost);
    state = state.copyWith(ghostMode: ghost);
  }

  void setMapMode(MapMode mode) {
    ref.read(sharedPrefsProvider).setString(_kMapMode, mode.name);
    state = state.copyWith(mapMode: mode);
  }

  void setBackgroundSharing(bool value) {
    ref.read(sharedPrefsProvider).setBool(_kBackground, value);
    state = state.copyWith(backgroundSharing: value);
  }

  void setOnboardingDone() {
    ref.read(sharedPrefsProvider).setBool(_kOnboarding, true);
    state = state.copyWith(onboardingDone: true);
  }
}

final settingsProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);
