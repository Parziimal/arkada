import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/background_write.dart';
import '../../widgets/time_format.dart';

/// Ayarlar → Engellenenler: engeli kaldırma (D43).
class BlockedUsersScreen extends ConsumerWidget {
  const BlockedUsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final blocked = (ref.watch(blockedUidsProvider).value ?? const <String>{})
        .toList()
      ..sort();
    return Scaffold(
      appBar: AppBar(title: Text(l.blockedUsers)),
      body: blocked.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(l.noBlockedUsers, textAlign: TextAlign.center),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final uid in blocked) _BlockedTile(uid: uid),
              ],
            ),
    );
  }
}

class _BlockedTile extends ConsumerWidget {
  const _BlockedTile({required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final user = ref.watch(userProfileProvider(uid)).value;
    return Card(
      child: ListTile(
        leading: UserAvatar(user: user),
        // Hesabını silmiş biri olabilir: isim yoksa boş bırakma.
        title: Text(user?.displayName ?? '—'),
        trailing: TextButton(
          key: Key('unblock-$uid'),
          onPressed: () {
            final me = ref.read(currentUidProvider);
            if (me != null) {
              writeInBackground(context, ref.read(safetyRepoProvider).unblock(me, uid));
            }
          },
          child: Text(l.unblock),
        ),
      ),
    );
  }
}
