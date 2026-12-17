import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/geo/geo.dart';
import '../../core/map_style/offline_maps.dart';
import '../../state/location_tracker.dart';
import '../../state/offline_maps.dart';
import '../../state/providers.dart';
import '../../widgets/time_format.dart';

/// Ayarlar → Çevrimdışı harita (GELISTIRME_PLANI §8, D151): bulunduğun
/// bölgenin haritasını telefona indir, internet yokken de harita görünsün.
class OfflineMapsScreen extends ConsumerWidget {
  const OfflineMapsScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const OfflineMapsScreen()),
      );

  /// [center] verilmezse bulunduğum yerin çevresi indirilir.
  Future<void> _download(BuildContext context, WidgetRef ref, {GeoPoint? center}) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final at = center ?? ref.read(locationTrackerProvider).point;
    if (at == null) {
      messenger.showSnackBar(SnackBar(content: Text(l.chatLocationUnknown)));
      return;
    }
    HapticFeedback.selectionClick();
    final ok = await ref
        .read(offlineMapsControllerProvider.notifier)
        .download(at, center == null ? l.offlineAreaName : l.offlineAreaMapName);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        key: Key(ok ? 'offline-done' : 'offline-failed'),
        content: Text(ok ? l.offlineDone : l.actionFailed),
      ));
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, OfflineArea area) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.offlineDeleteTitle),
        content: Text(l.offlineDeleteBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.cancel)),
          FilledButton(
            key: const Key('offline-delete-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.offlineDelete),
          ),
        ],
      ),
    );
    if (ok ?? false) await ref.read(offlineMapsControllerProvider.notifier).delete(area.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final state = ref.watch(offlineMapsControllerProvider);
    final me = ref.watch(locationTrackerProvider.select((s) => s.point)) ??
        ref.watch(backendProvider).seed?.center;
    final mb = me == null ? null : offlineEstimateMb(me, OfflineMapsController.radiusM);
    // Harita başka bir yerde duruyorsa orayı da indirebilmeli (D152).
    final seen = ref.watch(lastMapCenterProvider);
    final mine = ref.watch(locationTrackerProvider.select((s) => s.point));
    final elsewhere = seen != null &&
        (mine == null || haversineMeters(mine, seen) > OfflineMapsController.radiusM / 2);
    final theme = Theme.of(context);
    final date = DateFormat.yMMMd(context.lang);
    String size(int bytes) =>
        NumberFormat('0.#', context.lang).format(bytes / (1024 * 1024));

    return Scaffold(
      appBar: AppBar(title: Text(l.offlineMapsTitle)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Text(l.offlineMapsIntro, style: theme.textTheme.bodyMedium),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: FilledButton.icon(
              key: const Key('offline-download'),
              onPressed: state.downloading ? null : () => _download(context, ref),
              icon: const Icon(Icons.download_for_offline_outlined),
              label: Text(l.offlineDownloadHere),
            ),
          ),
          if (mb != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text(
                l.offlineDownloadSize(mb),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ),
          if (elsewhere) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: OutlinedButton.icon(
                key: const Key('offline-download-map'),
                onPressed: state.downloading
                    ? null
                    : () => _download(context, ref, center: seen),
                icon: const Icon(Icons.travel_explore),
                label: Text(l.offlineDownloadMap),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text(
                l.offlineDownloadSize(offlineEstimateMb(seen, OfflineMapsController.radiusM)),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
          if (state.progress case final p?)
            Padding(
              key: const Key('offline-progress'),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LinearProgressIndicator(value: p > 0 ? p : null),
                  const SizedBox(height: 6),
                  Text(l.offlineDownloading((p * 100).round()),
                      style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          const Divider(height: 32),
          if (state.loaded && state.areas.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: Column(
                children: [
                  ExcludeSemantics(
                    child: Icon(Icons.map_outlined,
                        size: 56, color: theme.colorScheme.outline),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l.offlineNone,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          for (final a in state.areas)
            ListTile(
              key: Key('offline-area-${a.id}'),
              leading: const Icon(Icons.map_outlined),
              title: Text(a.name),
              subtitle: Text([
                if (a.savedAt.millisecondsSinceEpoch > 0) date.format(a.savedAt),
                l.offlineAreaSize(size(a.bytes)),
                if (!a.complete) l.offlineIncomplete,
              ].join(' · ')),
              trailing: IconButton(
                key: Key('offline-delete-${a.id}'),
                tooltip: l.offlineDelete,
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(context, ref, a),
              ),
            ),
        ],
      ),
    );
  }
}
