import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import '../../state/settings_controller.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/time_format.dart';

/// "Konumumu kimler görüyor": her arkadaş için paylaşımı tek tek aç/kapat.
class VisibilityScreen extends ConsumerWidget {
  const VisibilityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final me = ref.watch(currentUidProvider);
    final ghost = ref.watch(settingsProvider.select((s) => s.ghostMode));
    final friends = ref.watch(friendViewsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.whoSeesMe)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(l.whoSeesMeDesc),
          ),
          if (ghost)
            Card(
              color: const Color(0xFFEDE7F6),
              child: ListTile(
                leading: const Text('👻', style: TextStyle(fontSize: 24)),
                title: Text(l.whoSeesMeGhost),
              ),
            ),
          if (friends.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l.noFriends, textAlign: TextAlign.center),
            ),
          for (final f in friends)
            Card(
              child: SwitchListTile(
                key: Key('share-${f.uid}'),
                secondary: UserAvatar(user: f.user),
                title: Text(f.user?.displayName ?? '…'),
                subtitle: Text(
                  ghost
                      ? l.sharingOff
                      : (f.link.shareLocation ? l.sharingOn : l.sharingOff),
                ),
                value: f.link.shareLocation,
                onChanged: me == null
                    ? null
                    : (v) => ref
                        .read(friendRepoProvider)
                        .setShareLocation(me, f.uid, v),
              ),
            ),
        ],
      ),
    );
  }
}
