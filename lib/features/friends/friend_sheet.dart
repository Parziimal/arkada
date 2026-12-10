import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/geo/geo.dart';
import '../../state/location_tracker.dart';
import '../../state/providers.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/time_format.dart';
import '../navigation/navigation_screen.dart';
import '../safety/safety_actions.dart';
import '../status/status_sheet.dart';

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
    return SafeArea(
      child: Padding(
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
                  color: const Color(0xFFFFF0F4),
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
              if (distance != null)
                Text(l.distanceAway(formatDistance(distance, locale: context.lang))),
              Text(
                l.updatedAgo(timeAgo(context, loc.updatedAt)),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 20),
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
