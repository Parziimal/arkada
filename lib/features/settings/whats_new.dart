import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../state/providers.dart';
import '../../theme/motion.dart';

/// Çalışan sürüm (derlemede `--dart-define=APP_VERSION=…`); yerel
/// derlemede boş.
const appVersion = String.fromEnvironment('APP_VERSION');

/// Son "Yenilikler"i gördüğüm sürüm (D155).
const whatsNewSeenKey = 'whatsNewSeen';

/// Açılışta, uygulama arayüzü kurulmadan: ilk kez kuran kullanıcı için
/// "yenilik" yok, gördü sayılır. Güncelleyen (karşılamayı geçmiş) kullanıcının
/// kaydı yoksa bir sonraki açılışta pencere çıkar.
void markFreshInstallSeen(SharedPreferences prefs, {String version = appVersion}) {
  if (version.isEmpty || prefs.containsKey(whatsNewSeenKey)) return;
  if (!(prefs.getBool('onboardingDone') ?? false)) {
    prefs.setString(whatsNewSeenKey, version);
  }
}

/// Bu sürümün yenilikleri gösterilmeli mi.
bool shouldShowWhatsNew(SharedPreferences prefs, {String version = appVersion}) =>
    version.isNotEmpty &&
    (prefs.getBool('onboardingDone') ?? false) &&
    prefs.getString(whatsNewSeenKey) != version;

/// Son sürümlerde gelenler (en yeni üstte). Yeni bir özellik eklenince başa
/// bir satır eklenir; liste kısa kalsın (en çok 6).
List<(String, String, String)> whatsNewItems(AppLocalizations l) => [
      ('🗓️', l.whatsNewScheduledTitle, l.whatsNewScheduledBody),
      ('⚡', l.whatsNewShortcutsTitle, l.whatsNewShortcutsBody),
      ('📥', l.whatsNewOfflineTitle, l.whatsNewOfflineBody),
      ('🔔', l.whatsNewAlertsTitle, l.whatsNewAlertsBody),
      ('🧭', l.whatsNewNavTitle, l.whatsNewNavBody),
    ];

class WhatsNewSheet extends ConsumerWidget {
  const WhatsNewSheet({super.key});

  /// Gösterir ve bu sürüm için görüldü işaretler.
  static Future<void> open(BuildContext context, WidgetRef ref) {
    if (appVersion.isNotEmpty) {
      ref.read(sharedPrefsProvider).setString(whatsNewSeenKey, appVersion);
    }
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      sheetAnimationStyle: sheetMotion(context),
      builder: (_) => const WhatsNewSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SafeArea(
      key: const Key('whats-new-sheet'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(l.whatsNewTitle, style: theme.textTheme.titleLarge),
            ),
            if (appVersion.isNotEmpty)
              Text(l.appVersion(appVersion), style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            for (final (emoji, title, body) in whatsNewItems(l))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(child: Text(emoji, style: const TextStyle(fontSize: 24))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: theme.textTheme.titleSmall),
                          Text(body, style: theme.textTheme.bodyMedium),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('whats-new-ok'),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l.whatsNewOk),
            ),
          ],
        ),
      ),
    );
  }
}
