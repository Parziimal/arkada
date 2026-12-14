import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/geo/geo.dart';
import '../../core/places/opening_hours.dart';
import '../../core/places/place.dart';
import '../../state/providers.dart';
import '../../state/location_tracker.dart';
import '../../widgets/time_format.dart';

/// Yer kartında seçilen işlem.
enum PlaceAction { directions, meetup, googleMaps }

/// Aranıp seçilen yerin kartı: ad, adres, uzaklık ve işlemler.
/// Seçilen işlemi [Navigator.pop] ile döner (işlemi harita ekranı yapar).
class PlaceSheet extends ConsumerWidget {
  const PlaceSheet({super.key, required this.place});

  final Place place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final me = ref.watch(locationTrackerProvider.select((s) => s.point));
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(place.emoji, style: const TextStyle(fontSize: 34)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.name,
                        key: const Key('place-sheet-title'),
                        style: theme.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      if (place.address != null)
                        Text(place.address!, style: theme.textTheme.bodyMedium),
                      if (me != null)
                        Text(
                          l.distanceAway(formatDistance(
                            haversineMeters(me, place.point),
                            locale: context.lang,
                          )),
                          style: theme.textTheme.bodySmall,
                        ),
                      if (place.osmRef case final ref?) _HoursLine(osmRef: ref),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('place-directions'),
              icon: const Icon(Icons.directions),
              label: Text(l.directions),
              onPressed: () => Navigator.of(context).pop(PlaceAction.directions),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('place-meetup'),
              icon: const Icon(Icons.groups_rounded),
              label: Text(l.setMeetupHere),
              onPressed: () => Navigator.of(context).pop(PlaceAction.meetup),
            ),
            TextButton.icon(
              key: const Key('place-google-maps'),
              icon: const Icon(Icons.open_in_new),
              label: Text(l.openInGoogleMaps),
              onPressed: () => Navigator.of(context).pop(PlaceAction.googleMaps),
            ),
          ],
        ),
      ),
    );
  }
}

/// "🟢 Açık · kapanış 23:00" satırı (D120). Saat bilinmiyorsa, sorgu
/// sürüyorsa ya da biçim tanınmıyorsa hiçbir şey yazmaz. Dakikada bir yenilenir.
class _HoursLine extends ConsumerWidget {
  const _HoursLine({required this.osmRef});

  final String osmRef;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(minuteTickerProvider);
    final hours = OpeningHours.parse(ref.watch(placeHoursProvider(osmRef)).value);
    if (hours == null) return const SizedBox.shrink();
    final l = context.l10n;
    final now = DateTime.now();
    final state = hours.stateAt(now);
    String at(DateTime t) {
      final time = TimeOfDay.fromDateTime(t).format(context);
      final sameDay = t.year == now.year && t.month == now.month && t.day == now.day;
      return sameDay ? time : '${DateFormat.E(context.lang).format(t)} $time';
    }

    final text = switch (state) {
      (open: true, change: null) => '🟢 ${l.hoursAlwaysOpen}',
      (open: true, change: final c?) when c.difference(now) <= const Duration(hours: 1) =>
        '🟠 ${l.hoursClosingSoon(at(c))}',
      (open: true, change: final c?) => '🟢 ${l.hoursOpenUntil(at(c))}',
      (open: false, change: null) => '🔴 ${l.hoursClosed}',
      (open: false, change: final c?) => '🔴 ${l.hoursClosedUntil(at(c))}',
    };
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(text, key: const Key('place-hours'), style: Theme.of(context).textTheme.bodySmall),
    );
  }
}
