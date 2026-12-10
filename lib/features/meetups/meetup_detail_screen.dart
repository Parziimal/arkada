import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/geo/geo.dart';
import '../../core/routing/route_service.dart';
import '../../data/models/meetup.dart';
import '../../state/location_tracker.dart';
import '../../state/providers.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/time_format.dart';
import '../navigation/navigation_screen.dart';

/// Buluşma detayı: katılımcılar, noktaya uzaklıkları ve tahmini varış süreleri.
///
/// Her katılımcı kendi mesafe/ETA'sını yayınlar (DECISIONS D10). Benim satırım
/// canlı konumumdan hesaplanır ve ekran açıkken periyodik olarak yayınlanır.
class MeetupDetailScreen extends ConsumerStatefulWidget {
  const MeetupDetailScreen({super.key, required this.meetupId});

  final String meetupId;

  @override
  ConsumerState<MeetupDetailScreen> createState() => _MeetupDetailScreenState();
}

class _MeetupDetailScreenState extends ConsumerState<MeetupDetailScreen> {
  DateTime? _lastPublished;

  Future<void> _maybePublishMine(Meetup m, GeoPoint me) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null || m.statusOf(uid) != ParticipantStatus.accepted) return;
    final now = DateTime.now();
    if (_lastPublished != null &&
        now.difference(_lastPublished!) < const Duration(seconds: 30)) {
      return;
    }
    _lastPublished = now;
    final d = haversineMeters(me, m.point) * 1.3;
    try {
      await ref.read(meetupRepoProvider).publishProgress(
            m.id,
            uid,
            MeetupProgress(
              distanceM: d,
              etaS: d / TravelMode.walking.averageSpeedMps,
              updatedAt: now,
              arrived: d < 40,
            ),
          );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final uid = ref.watch(currentUidProvider);
    final me = ref.watch(locationTrackerProvider.select((s) => s.point));
    Meetup? meetup;
    for (final m in ref.watch(liveMeetupsProvider)) {
      if (m.id == widget.meetupId) meetup = m;
    }
    final m = meetup;
    if (m == null || uid == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l.noMeetups, textAlign: TextAlign.center)),
      );
    }
    if (me != null) _maybePublishMine(m, me);
    final status = m.statusOf(uid);
    final isOwner = m.ownerId == uid;

    return Scaffold(
      appBar: AppBar(title: Text(m.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.invitedBy(m.ownerName)),
                  Text(l.expiresIn(formatDuration(
                    m.expiresAt.difference(DateTime.now()).inSeconds.toDouble(),
                    locale: context.lang,
                  ))),
                  if (me != null)
                    Text(l.distanceAway(formatDistance(
                      haversineMeters(me, m.point),
                      locale: context.lang,
                    ))),
                  const SizedBox(height: 12),
                  if (status == ParticipantStatus.invited)
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        FilledButton(
                          key: const Key('accept-meetup'),
                          onPressed: () => ref
                              .read(meetupRepoProvider)
                              .respond(m.id, uid, true),
                          child: Text(l.accept),
                        ),
                        TextButton(
                          onPressed: () => ref
                              .read(meetupRepoProvider)
                              .respond(m.id, uid, false),
                          child: Text(l.decline),
                        ),
                      ],
                    ),
                  if (status == ParticipantStatus.accepted)
                    FilledButton.icon(
                      key: const Key('meetup-directions'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => NavigationScreen.meetup(id: m.id),
                        ),
                      ),
                      icon: const Icon(Icons.navigation_rounded),
                      label: Text(l.getDirections),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(l.participants, style: Theme.of(context).textTheme.titleMedium),
          for (final p in m.invitees) _ParticipantTile(meetup: m, uid: p, me: me),
          if (isOwner) ...[
            const SizedBox(height: 24),
            OutlinedButton.icon(
              key: const Key('end-meetup'),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    content: Text(l.endMeetupConfirm),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(l.cancel),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(l.endMeetup),
                      ),
                    ],
                  ),
                );
                if (ok == true) {
                  await ref.read(meetupRepoProvider).end(m.id);
                  if (context.mounted) Navigator.of(context).pop();
                }
              },
              icon: const Icon(Icons.flag_outlined),
              label: Text(l.endMeetup),
            ),
          ],
        ],
      ),
    );
  }
}

class _ParticipantTile extends ConsumerWidget {
  const _ParticipantTile({required this.meetup, required this.uid, this.me});

  final Meetup meetup;
  final String uid;
  final GeoPoint? me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final lang = context.lang;
    final isMe = uid == ref.watch(currentUidProvider);
    final user = ref.watch(userProfileProvider(uid)).value;
    final status = meetup.statusOf(uid);
    final progress = meetup.progress[uid];

    String info;
    if (status != ParticipantStatus.accepted) {
      info = status == ParticipantStatus.declined ? l.statusDeclined : l.statusInvited;
    } else if (isMe && me != null) {
      final d = haversineMeters(me!, meetup.point) * 1.3;
      info = d < 40
          ? l.arrivedShort
          : '${formatDistance(d, locale: lang)} · ${formatDuration(d / TravelMode.walking.averageSpeedMps, locale: lang)}';
    } else if (progress != null) {
      info = progress.arrived
          ? l.arrivedShort
          : '${formatDistance(progress.distanceM, locale: lang)} · ${formatDuration(progress.etaS, locale: lang)}';
    } else {
      info = l.noEta;
    }
    return Card(
      child: ListTile(
        leading: UserAvatar(user: user, radius: 20),
        title: Text(isMe ? l.you : (user?.displayName ?? '…')),
        subtitle: Text(info),
        trailing: Icon(
          switch (status) {
            ParticipantStatus.accepted => Icons.check_circle,
            ParticipantStatus.declined => Icons.cancel,
            ParticipantStatus.invited => Icons.schedule,
          },
          color: switch (status) {
            ParticipantStatus.accepted => const Color(0xFF7BC67E),
            ParticipantStatus.declined => Colors.grey,
            ParticipantStatus.invited => const Color(0xFFE6B84D),
          },
        ),
      ),
    );
  }
}
