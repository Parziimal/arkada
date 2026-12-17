import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/geo/geo.dart';
import '../../data/models/meetup.dart';
import '../../state/location_tracker.dart';
import '../../state/providers.dart';
import '../../widgets/time_format.dart';
import 'meetup_detail_screen.dart';
import '../../theme/arkada_theme.dart';

class MeetupsScreen extends ConsumerWidget {
  const MeetupsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final uid = ref.watch(currentUidProvider);
    final meetups = ref.watch(liveMeetupsProvider);
    // Arkadaş listesindeki gibi uzaklık ve yön (D92): ekran okuyucu haritayı
    // göremez; satırda "1,2 km kuzeydoğuda" okunur.
    final me = ref.watch(locationTrackerProvider.select((s) => s.point));
    return Scaffold(
      appBar: AppBar(title: Text(l.meetups)),
      body: meetups.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(l.noMeetups, textAlign: TextAlign.center),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final m in meetups)
                  Card(
                    child: ListTile(
                      leading: const Text('📍', style: TextStyle(fontSize: 28)),
                      title: Text(m.title),
                      subtitle: Text(key: Key('meetup-where-${m.id}'), [
                        if (me != null)
                          l.distanceDirection(
                            formatDistance(haversineMeters(me, m.point), locale: context.lang),
                            l.compassDir(compassPoint(bearingDegrees(me, m.point))),
                          ),
                        if (m.race) l.raceMode,
                        if (m.ownerId != uid) l.invitedBy(m.ownerName),
                        if (m.upcoming(DateTime.now()))
                          l.meetupStartsLabel(startsText(context, m.startsAt!))
                        else
                          l.expiresIn(formatDuration(
                            m.expiresAt.difference(DateTime.now()).inSeconds.toDouble(),
                            locale: context.lang,
                          )),
                      ].join(' · ')),
                      trailing: uid == null
                          ? null
                          : _StatusBadge(status: m.statusOf(uid)),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => MeetupDetailScreen(meetupId: m.id),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final ParticipantStatus status;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final (text, color) = switch (status) {
      ParticipantStatus.accepted => (l.statusAccepted, const Color(0xFFB9FBC0)),
      ParticipantStatus.declined => (l.statusDeclined, const Color(0xFFE0E0E0)),
      ParticipantStatus.invited => (l.statusInvited, const Color(0xFFFFE5A0)),
    };
    // Pastel etiket: iki temada da koyu yazı (D77).
    return Chip(
      label: Text(text, style: const TextStyle(color: AppColors.ink)),
      backgroundColor: color,
      side: BorderSide.none,
    );
  }
}
