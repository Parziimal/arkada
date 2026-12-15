import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/map_style/map_theme.dart';
import '../../theme/accent.dart';
import '../../widgets/map_theme_preview.dart';
import '../../widgets/time_format.dart';
import '../../state/settings_controller.dart';

/// Ayarlar → Görünüm: sistem / açık / koyu (D77), vurgu rengi (D106); harita
/// teması ve otomatik gece haritası (D87).
class AppearanceSetting extends ConsumerWidget {
  const AppearanceSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final mode = ref.watch(settingsProvider.select((s) => s.themeMode));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: const Icon(Icons.contrast),
            title: Text(l.appearance),
            subtitle: Text(l.appearanceDesc),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ThemeMode>(
              key: const Key('theme-mode'),
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: const Icon(Icons.brightness_auto_outlined),
                  label: Text(l.themeSystem),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: const Icon(Icons.light_mode_outlined),
                  label: Text(l.themeLight),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: const Icon(Icons.dark_mode_outlined),
                  label: Text(l.themeDark),
                ),
              ],
              selected: {mode},
              onSelectionChanged: (s) =>
                  ref.read(settingsProvider.notifier).setThemeMode(s.first),
            ),
          ),
          const _AccentPicker(),
          const _MapThemePicker(),
        ],
      ),
    );
  }
}

/// Vurgu rengi: altı pastel daire (D106). Seçili olanın içinde tik ve
/// dışında kalın halka; renk adı ekran okuyucuya söylenir.
class _AccentPicker extends ConsumerWidget {
  const _AccentPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final c = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final chosen = ref.watch(settingsProvider.select((s) => s.accent));
    String name(AccentColor a) => switch (a) {
          AccentColor.pink => l.accentPink,
          AccentColor.lavender => l.accentLavender,
          AccentColor.mint => l.accentMint,
          AccentColor.peach => l.accentPeach,
          AccentColor.sky => l.accentSky,
          AccentColor.lemon => l.accentLemon,
        };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: Text(l.accentColor, style: t.titleSmall),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: Text(
            l.accentColorDesc,
            style: t.bodySmall?.copyWith(color: c.onSurfaceVariant),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final a in AccentColor.values)
                Semantics(
                  selected: a == chosen,
                  button: true,
                  label: name(a),
                  // Alttaki dokunma alanı dışlandığı için ekran okuyucunun
                  // "çift dokun" eylemi burada.
                  onTap: () => ref.read(settingsProvider.notifier).setAccent(a),
                  excludeSemantics: true,
                  child: Tooltip(
                    message: name(a),
                    child: InkResponse(
                      key: Key('accent-${a.name}'),
                      radius: 26,
                      onTap: () => ref.read(settingsProvider.notifier).setAccent(a),
                      child: SizedBox(
                        width: 52,
                        height: 52,
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: a.color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: a == chosen ? c.onSurface : c.outlineVariant,
                                width: a == chosen ? 3 : 1,
                              ),
                            ),
                            child: a == chosen
                                ? Icon(Icons.check, size: 22, color: a.onColor)
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Harita teması kartları + otomatik gece anahtarı (D87).
class _MapThemePicker extends ConsumerWidget {
  const _MapThemePicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final c = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final chosen = ref.watch(settingsProvider.select((s) => s.mapTheme));
    final auto = ref.watch(settingsProvider.select((s) => s.autoNightMap));
    final seasonal = ref.watch(settingsProvider.select((s) => s.seasonalMap));
    String name(MapThemeId id) => switch (id) {
          MapThemeId.pastel => l.mapThemePastel,
          MapThemeId.night => l.mapThemeNight,
          MapThemeId.paper => l.mapThemePaper,
          MapThemeId.contrast => l.mapThemeContrast,
          MapThemeId.ocean => l.mapThemeOcean,
          MapThemeId.forest => l.mapThemeForest,
          MapThemeId.sunset => l.mapThemeSunset,
          MapThemeId.neon => l.mapThemeNeon,
          MapThemeId.atlas => l.mapThemeAtlas,
          MapThemeId.winter => l.mapThemeWinter,
        };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
          child: Text(l.mapTheme, style: t.titleSmall),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final id in MapThemeId.values)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Semantics(
                    selected: id == chosen,
                    button: true,
                    label: name(id),
                    // excludeSemantics InkWell'in dokunma eylemini de
                    // dışlıyordu: TalkBack'te çift dokunma bir şey yapmıyordu.
                    onTap: () => ref.read(settingsProvider.notifier).setMapTheme(id),
                    excludeSemantics: true,
                    child: InkWell(
                      key: Key('map-theme-${id.name}'),
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => ref.read(settingsProvider.notifier).setMapTheme(id),
                      child: Container(
                        width: 112,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: id == chosen ? c.primary : c.outlineVariant,
                            width: id == chosen ? 2.5 : 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            SizedBox(
                              height: 64,
                              width: double.infinity,
                              child: MapThemePreview(MapPalette.of(id)),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (id == chosen) ...[
                                  Icon(Icons.check_circle, size: 16, color: c.primary),
                                  const SizedBox(width: 4),
                                ],
                                Flexible(
                                  child: Text(
                                    name(id),
                                    textAlign: TextAlign.center,
                                    style: t.labelLarge,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        // Telefonda "kontrastı artır" açıksa Yüksek kontrast haritayı öner (D113).
        if (MediaQuery.highContrastOf(context) && chosen != MapThemeId.contrast)
          ListTile(
            key: const Key('suggest-contrast-map'),
            leading: const Icon(Icons.contrast_rounded),
            title: Text(l.mapThemeContrastSuggest),
            trailing: TextButton(
              onPressed: () =>
                  ref.read(settingsProvider.notifier).setMapTheme(MapThemeId.contrast),
              child: Text(l.mapThemeContrastUse),
            ),
          ),
        SwitchListTile(
          key: const Key('auto-night-map'),
          value: auto,
          onChanged: (v) => ref.read(settingsProvider.notifier).setAutoNightMap(v),
          secondary: const Icon(Icons.nights_stay_outlined),
          title: Text(l.autoNightMap),
          subtitle: Text(l.autoNightMapDesc),
        ),
        SwitchListTile(
          key: const Key('seasonal-map'),
          value: seasonal,
          onChanged: (v) => ref.read(settingsProvider.notifier).setSeasonalMap(v),
          secondary: const Icon(Icons.ac_unit_rounded),
          title: Text(l.seasonalMap),
          subtitle: Text(l.seasonalMapDesc),
        ),
        // Kar yağışı (D139): yalnız Kış ya da mevsimsel tema seçiliyken.
        if (chosen == MapThemeId.winter || seasonal)
          SwitchListTile(
            key: const Key('snowfall'),
            value: ref.watch(settingsProvider.select((s) => s.snowfall)),
            onChanged: (v) => ref.read(settingsProvider.notifier).setSnowfall(v),
            secondary: const Text('❄️', style: TextStyle(fontSize: 22)),
            title: Text(l.snowfall),
            subtitle: Text(l.snowfallDesc),
          ),
      ],
    );
  }
}
