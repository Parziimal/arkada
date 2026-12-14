import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../state/settings_controller.dart';
import '../../theme/motion.dart';

/// Süreli hayalet mod seçenekleri (D134).
enum GhostDuration { hour, threeHours, morning, untilOff }

/// Sabah saati: "sabaha kadar" bir sonraki 08:00.
const ghostMorningHour = 8;

/// Seçeneğin bitiş anı; "ben kapatana kadar" için null.
DateTime? ghostEnd(GhostDuration d, DateTime now) => switch (d) {
      GhostDuration.hour => now.add(const Duration(hours: 1)),
      GhostDuration.threeHours => now.add(const Duration(hours: 3)),
      GhostDuration.morning => _nextMorning(now),
      GhostDuration.untilOff => null,
    };

DateTime _nextMorning(DateTime now) {
  final today = DateTime(now.year, now.month, now.day, ghostMorningHour);
  return now.isBefore(today)
      ? today
      : DateTime(now.year, now.month, now.day + 1, ghostMorningHour);
}

/// "15:30" (cihazın saat biçimiyle).
String clockText(BuildContext context, DateTime t) =>
    TimeOfDay.fromDateTime(t).format(context);

/// Ne kadar gizlenileceğini sorar; seçilince hayalet mod o süreyle açılır.
class GhostDurationSheet extends ConsumerWidget {
  const GhostDurationSheet({super.key});

  static Future<void> open(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        sheetAnimationStyle: sheetMotion(context),
        builder: (_) => const GhostDurationSheet(),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final now = DateTime.now();
    String label(GhostDuration d) => switch (d) {
          GhostDuration.hour => l.ghostFor1h,
          GhostDuration.threeHours => l.ghostFor3h,
          GhostDuration.morning => l.ghostForMorning(clockText(context, ghostEnd(d, now)!)),
          GhostDuration.untilOff => l.ghostForOff,
        };
    return SafeArea(
      key: const Key('ghost-duration-sheet'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Semantics(
                header: true,
                child: Text(l.ghostTimedTitle, style: Theme.of(context).textTheme.titleLarge),
              ),
            ),
            for (final d in GhostDuration.values)
              ListTile(
                key: Key('ghost-for-${d.name}'),
                leading: Text(
                  d == GhostDuration.untilOff ? '👻' : (d == GhostDuration.morning ? '🌙' : '⏱️'),
                  style: const TextStyle(fontSize: 22),
                ),
                title: Text(label(d)),
                onTap: () {
                  ref
                      .read(settingsProvider.notifier)
                      .setGhostMode(true, until: ghostEnd(d, DateTime.now()));
                  Navigator.of(context).pop();
                },
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Text(l.ghostTimedNote, style: Theme.of(context).textTheme.bodySmall),
            ),
          ],
        ),
      ),
    );
  }
}
