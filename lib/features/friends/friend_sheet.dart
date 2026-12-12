import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/geo/geo.dart';
import '../../core/location/motion.dart';
import '../../data/models/user_status.dart';
import '../../state/location_tracker.dart';
import '../../state/providers.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/time_format.dart';
import '../navigation/navigation_screen.dart';
import '../safety/safety_actions.dart';
import '../status/status_sheet.dart';
import '../../theme/arkada_theme.dart';

/// Haritada avatara dokununca açılan kart: "Yanına git".
class FriendSheet extends ConsumerWidget {
  const FriendSheet({super.key, required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final view = ref.watch(friendViewProvider(uid));
    final me = ref.watch(locationTrackerProvider.select((s) => s.point));
    final user = view?.user ?? ref.watch(userProfileProvider(uid)).value;
    final loc = view?.location;
    final distance =
        me != null && loc != null ? haversineMeters(me, loc.point) : null;
    final where = <String>[
      if (me != null && loc != null)
        l.distanceDirection(
          formatDistance(distance!, locale: context.lang),
          l.compassDir(compassPoint(bearingDegrees(me, loc.point))),
        ),
      if (loc != null)
        ?switch (motionOf(loc, DateTime.now())) {
          Motion.walking => l.motionWalking,
          Motion.driving => l.motionDriving,
          null => null,
        },
    ];
    // Kaydırılabilir: yatay ekranda alt pencere alçak, içerik taşmasın (D70, D96).
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            UserAvatar(user: user, radius: 40),
            const SizedBox(height: 12),
            Text(
              user?.displayName ?? '…',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            if (view?.status != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: ArkadaColors.of(context).roseTint,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: StatusLine(
                  status: view!.status!,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ],
            const SizedBox(height: 4),
            if (loc == null)
              Text(l.locationHidden)
            else ...[
              // "1,2 km kuzeydoğuda · 🚶 yürüyor" (GELISTIRME_PLANI §4.6, D96).
              if (where.isNotEmpty)
                Text(key: const Key('friend-sheet-where'), where.join(' · ')),
              Text(
                l.updatedAgo(timeAgo(context, loc.updatedAt)),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 20),
            // "Geliyorum" yol tarifinin hemen üstünde: önce haber ver, sonra git.
            if (view?.status?.preset == StatusPreset.available) ...[
              _ComingReply(
                owner: uid,
                status: view!.status!,
                name: user?.displayName ?? '',
              ),
              const SizedBox(height: 8),
            ],
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('go-to-friend'),
                onPressed: loc == null
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => NavigationScreen.friend(uid: uid),
                        ));
                      },
                icon: const Icon(Icons.navigation_rounded),
                label: Text(l.goToFriend),
              ),
            ),
            const SizedBox(height: 4),
            // Wrap: büyük yazıda iki düğme yan yana sığmazsa alt alta (D57).
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton.icon(
                  key: const Key('sheet-report'),
                  onPressed: () => showReportDialog(
                    context,
                    ref,
                    uid: uid,
                    name: user?.displayName ?? '',
                  ),
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: Text(l.report),
                ),
                TextButton.icon(
                  key: const Key('sheet-block'),
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  onPressed: () async {
                    final navigator = Navigator.of(context);
                    final done = await confirmAndBlock(
                      context,
                      ref,
                      uid: uid,
                      name: user?.displayName ?? '',
                    );
                    if (done) navigator.pop();
                  },
                  icon: const Icon(Icons.block, size: 18),
                  label: Text(l.block),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "🙋 Müsaitim" diyen arkadaşa tek dokunuşla "Geliyorum 👋" (D65). Bildirim
/// yok: arkadaş uygulamayı açınca haritadaki durum şeridinde görür.
class _ComingReply extends ConsumerStatefulWidget {
  const _ComingReply({required this.owner, required this.status, required this.name});

  final String owner;
  final UserStatus status;
  final String name;

  @override
  ConsumerState<_ComingReply> createState() => _ComingReplyState();
}

class _ComingReplyState extends ConsumerState<_ComingReply> {
  bool _busy = false;

  Future<void> _run(Future<void> Function(String me) action) async {
    final me = ref.read(currentUidProvider);
    if (me == null || _busy) return;
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.l10n.replyFailed;
    setState(() => _busy = true);
    try {
      await action(me);
    } on FirebaseException {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final repo = ref.watch(statusRepoProvider);
    final reply = ref.watch(myReplyProvider(widget.owner)).value;
    if (reply != null && reply.answers(widget.status)) {
      return Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            key: const Key('reply-sent'),
            l.replySent(widget.name),
            textAlign: TextAlign.center,
          ),
          TextButton(
            key: const Key('reply-cancel'),
            onPressed: _busy ? null : () => _run((me) => repo.cancelReply(widget.owner, me)),
            child: Text(l.replyUndo),
          ),
        ],
      );
    }
    return SizedBox(
      width: double.infinity,
      child: FilledButton.tonal(
        key: const Key('reply-coming'),
        onPressed: _busy
            ? null
            : () {
                // Dokunsal geri bildirim: "Geliyorum" (§4.7, D90).
                HapticFeedback.lightImpact();
                _run((me) => repo.reply(widget.owner, me, widget.status));
              },
        child: Text(l.replyComing),
      ),
    );
  }
}
