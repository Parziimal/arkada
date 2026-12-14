import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../state/providers.dart';
import '../../widgets/avatar_renderer.dart';
import '../status/status_sheet.dart';

/// Haritada en yakın düzeyde bile ayrılmayan (aynı yerdeki) arkadaşların
/// listesi (D123). Birine dokununca onun uid'siyle kapanır.
class ClusterSheet extends ConsumerWidget {
  const ClusterSheet({super.key, required this.uids});

  final List<String> uids;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final views = {for (final f in ref.watch(friendViewsProvider)) f.uid: f};
    final members = [
      for (final u in uids)
        if (views[u] case final f? when f.user != null) f,
    ];
    return SafeArea(
      key: const Key('cluster-sheet'),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 8),
        children: [
          ListTile(
            title: Text(
              l.clusterTitle(members.length),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            subtitle: Text(l.clusterHint),
          ),
          for (final f in members)
            ListTile(
              key: Key('cluster-${f.uid}'),
              leading: UserAvatar(user: f.user),
              title: Text(f.user!.displayName),
              subtitle: f.status == null
                  ? null
                  : Text('${f.status!.emoji} ${statusText(l, f.status!)}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).pop(f.uid),
            ),
        ],
      ),
    );
  }
}
