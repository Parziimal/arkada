import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/geo/geo.dart';
import '../core/map_style/map_theme.dart';
import '../core/map_style/sun_times.dart';
import 'location_tracker.dart';
import 'providers.dart';
import 'settings_controller.dart';

/// Şimdiki zaman (testlerde sabitlenir).
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Güneş hesabı için yaklaşık konum: ≈ 10 km'ye yuvarlanır ki konum her
/// değiştiğinde tema yeniden hesaplanmasın. Konum yoksa tohum merkezi ya da
/// İstanbul.
final sunPlaceProvider = Provider<GeoPoint>((ref) {
  final p = ref.watch(locationTrackerProvider.select((s) {
    final q = s.point;
    return q == null ? null : GeoPoint((q.lat * 10).round() / 10, (q.lng * 10).round() / 10);
  }));
  return p ?? ref.read(backendProvider).seed?.center ?? const GeoPoint(41.0082, 28.9784);
});

/// Haritada şu an kullanılacak tema (D87): seçili tema; "otomatik gece"
/// açıksa güneş battıktan 30 dk sonra Gece, doğduktan 30 dk sonra yine seçili
/// tema. Geçiş anı için zamanlayıcı kurulur; uygulama arka plandayken
/// kaçırılırsa öne gelince ilk karede düzelir.
final effectiveMapThemeProvider =
    NotifierProvider<EffectiveMapTheme, MapThemeId>(EffectiveMapTheme.new);

class EffectiveMapTheme extends Notifier<MapThemeId> {
  Timer? _timer;

  @override
  MapThemeId build() {
    _timer?.cancel();
    ref.onDispose(() => _timer?.cancel());
    final chosen = ref.watch(settingsProvider.select((s) => s.mapTheme));
    final auto = ref.watch(settingsProvider.select((s) => s.autoNightMap));
    // Yüksek kontrast bilinçli bir erişilebilirlik seçimi: geceleyin de
    // değişmez (D113).
    if (!auto || chosen == MapThemeId.night || chosen == MapThemeId.contrast) return chosen;
    final at = ref.watch(sunPlaceProvider);
    final now = ref.read(clockProvider)();
    final s = nightState(now, at.lat, at.lng);
    var wait = s.next.difference(now.toUtc()) + const Duration(seconds: 5);
    if (wait < const Duration(minutes: 1)) wait = const Duration(minutes: 1);
    if (wait > const Duration(hours: 6)) wait = const Duration(hours: 6);
    _timer = Timer(wait, ref.invalidateSelf);
    return s.night ? MapThemeId.night : chosen;
  }

  /// Uygulama öne gelince: arka planda geçen süre zamanlayıcıyı geciktirmiş
  /// olabilir.
  void recheck() => ref.invalidateSelf();
}
