import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/geo/geo.dart';
import '../../data/models/my_place.dart';
import '../../state/location_tracker.dart';
import '../../state/places.dart';
import '../../widgets/time_format.dart';

/// Ayarlar → Yerlerim (GELISTIRME_PLANI §5.5, D111): ev, iş, okul. Yerler
/// yalnız telefonda; arkadaşlar yalnız "🏠 evde" gibi bir etiket görür.
class PlacesScreen extends ConsumerWidget {
  const PlacesScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const PlacesScreen()),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final places = ref.watch(myPlacesProvider);
    final me = ref.watch(locationTrackerProvider.select((s) => s.point));
    return Scaffold(
      appBar: AppBar(title: Text(l.myPlaces)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(l.myPlacesInfo),
          ),
          for (final kind in PlaceKind.values)
            _PlaceCard(kind: kind, at: places[kind], me: me),
        ],
      ),
    );
  }
}

class _PlaceCard extends ConsumerWidget {
  const _PlaceCard({required this.kind, required this.at, required this.me});

  final PlaceKind kind;
  final GeoPoint? at;
  final GeoPoint? me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final name = l.placeName(kind.name);
    final at = this.at;
    final me = this.me;
    final status = switch ((at, me)) {
      (null, _) => l.placeNotSet,
      (final GeoPoint p, final GeoPoint m) when haversineMeters(p, m) <= placeEnterM =>
        l.placeYouAreHere,
      (final GeoPoint p, final GeoPoint m) =>
        l.placeDistance(formatDistance(haversineMeters(p, m), locale: context.lang)),
      (_, null) => l.placeDistance('…'),
    };
    void save() {
      final messenger = ScaffoldMessenger.of(context);
      if (me == null) {
        messenger.showSnackBar(SnackBar(content: Text(l.placeNeedsLocation)));
        return;
      }
      HapticFeedback.selectionClick();
      ref.read(myPlacesProvider.notifier).set(kind, me);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l.placeSaved(name))));
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              key: Key('place-${kind.name}'),
              leading: ExcludeSemantics(
                child: Text(kind.emoji, style: const TextStyle(fontSize: 28)),
              ),
              title: Text(name),
              subtitle: Text(status),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              // Büyük yazıda düğmeler alt alta (D57).
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  if (at != null)
                    TextButton(
                      key: Key('place-remove-${kind.name}'),
                      onPressed: () => ref.read(myPlacesProvider.notifier).remove(kind),
                      child: Text(
                        l.placeRemove,
                        semanticsLabel: '${l.placeRemove}: $name',
                      ),
                    ),
                  FilledButton.tonalIcon(
                    key: Key('place-set-${kind.name}'),
                    onPressed: save,
                    icon: const Icon(Icons.my_location_rounded),
                    label: Text(l.placeSetHere, semanticsLabel: l.placeSetHereHint(name)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
