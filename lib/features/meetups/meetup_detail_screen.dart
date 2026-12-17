import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/async/queued_write.dart';
import '../../core/geo/geo.dart';
import '../../core/places/external_maps.dart';
import '../../data/models/meetup.dart';
import '../../state/location_tracker.dart';
import '../../state/meetup_reporter.dart';
import '../../state/providers.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/confetti.dart';
import '../../widgets/background_write.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/time_format.dart';
import '../navigation/navigation_screen.dart';
import 'meetup_chat_screen.dart';

/// Buluşma detayı: katılımcılar varış sırasıyla; yoldakiler noktaya
/// uzaklıkları ve tahmini varış süreleriyle (D10, D67).
///
/// Her katılımcı kendi mesafe/ETA'sını yayınlar. Benim satırım canlı
/// konumumdan hesaplanır; normal buluşmada ekran açıkken periyodik olarak
/// yayınlanır, yarış modunda bunu uygulama geneli [MeetupReporter] yapar.
/// Bu oturumda konfetisi oynamış yarışlar (D112): ekran her açılışta
/// yeniden kutlamasın.
class CelebratedMeetups extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void add(String id) => state = {...state, id};
}

final celebratedMeetupsProvider =
    NotifierProvider<CelebratedMeetups, Set<String>>(CelebratedMeetups.new);

/// Yarışta kabul eden herkes (en az iki kişi) noktaya vardı mı?
bool everyoneArrived(Meetup m, List<Standing> standings) =>
    m.race &&
    m.acceptedUids.length >= 2 &&
    standings.where((s) => s.kind == StandingKind.arrived).length >= m.acceptedUids.length;

class MeetupDetailScreen extends ConsumerStatefulWidget {
  const MeetupDetailScreen({super.key, required this.meetupId});

  final String meetupId;

  @override
  ConsumerState<MeetupDetailScreen> createState() => _MeetupDetailScreenState();
}

class _MeetupDetailScreenState extends ConsumerState<MeetupDetailScreen> {
  DateTime? _lastPublished;
  bool _confetti = false;

  Future<void> _maybePublishMine(Meetup m, String uid, MeetupProgress mine) async {
    if (m.race) return;
    final now = mine.updatedAt;
    if (_lastPublished != null &&
        now.difference(_lastPublished!) < const Duration(seconds: 30)) {
      return;
    }
    _lastPublished = now;
    try {
      await ref.read(meetupRepoProvider).publishProgress(m.id, uid, mine);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final uid = ref.watch(currentUidProvider);
    final sample = ref.watch(locationTrackerProvider.select((s) => s.me));
    final reporter = ref.watch(meetupReporterProvider);
    final me = sample?.point;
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
    final status = m.statusOf(uid);
    final isOwner = m.ownerId == uid;
    final now = DateTime.now();
    MeetupProgress? mine;
    if (sample != null && status == ParticipantStatus.accepted) {
      mine = straightLineProgress(
        from: sample.point,
        to: m.point,
        mode: reporter.modeFor(m.id, sample),
        at: now,
      );
      _maybePublishMine(m, uid, mine);
    }
    final standings = m.standings(now, me: uid, mine: mine);
    // Herkes vardı: bir kez konfeti ve titreşim (§4.7, D112).
    if (everyoneArrived(m, standings) &&
        !_confetti &&
        !ref.read(celebratedMeetupsProvider).contains(m.id)) {
      _confetti = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(celebratedMeetupsProvider.notifier).add(m.id);
        HapticFeedback.mediumImpact();
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(m.title),
        actions: [
          // Uygulamada olmayan biriyle de paylaşılabilsin (D156): başlık,
          // başlangıç ve Google Maps bağlantısı.
          IconButton(
            key: const Key('meetup-share'),
            tooltip: l.meetupShare,
            icon: const Icon(Icons.share_rounded),
            onPressed: () => SharePlus.instance.share(ShareParams(
              text: meetupShareText(l, m, m.upcoming(now) ? startsText(context, m.startsAt!) : null),
            )),
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(child: _body(context, l, m, uid, status, isOwner, now, me, standings)),
          if (_confetti)
            Positioned.fill(
              child: ConfettiBurst(onDone: () {
                if (mounted) setState(() => _confetti = false);
              }),
            ),
        ],
      ),
    );
  }

  Widget _body(
    BuildContext context,
    AppLocalizations l,
    Meetup m,
    String uid,
    ParticipantStatus? status,
    bool isOwner,
    DateTime now,
    GeoPoint? me,
    List<Standing> standings,
  ) {
    return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.invitedBy(m.ownerName)),
                  if (m.upcoming(now))
                    Text(
                      key: const Key('meetup-starts'),
                      l.meetupStartsLabel(startsText(context, m.startsAt!)),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  Text(l.expiresIn(formatDuration(
                    m.expiresAt.difference(now).inSeconds.toDouble(),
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
                          onPressed: () => writeInBackground(
                              context, ref.read(meetupRepoProvider).respond(m.id, uid, true)),
                          child: Text(l.accept),
                        ),
                        TextButton(
                          onPressed: () => writeInBackground(
                              context, ref.read(meetupRepoProvider).respond(m.id, uid, false)),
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
          const SizedBox(height: 8),
          // Buluşma sohbeti (D122): okunmamış varsa sayısı.
          Consumer(builder: (context, ref, _) {
            final unread = ref.watch(chatUnreadProvider(m.id));
            return OutlinedButton.icon(
              key: const Key('meetup-chat'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => MeetupChatScreen(meetupId: m.id),
              )),
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text('$unread'),
                child: const Icon(Icons.chat_bubble_outline_rounded),
              ),
              label: Text(unread > 0 ? l.chatUnread(unread) : l.chat),
            );
          }),
          if (m.race) ...[
            const SizedBox(height: 12),
            _RaceCard(meetup: m, standings: standings, me: uid),
          ],
          const SizedBox(height: 12),
          Text(l.participants, style: Theme.of(context).textTheme.titleMedium),
          for (final s in standings)
            _ParticipantTile(meetup: m, standing: s, isMe: s.uid == uid),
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
                  // Çevrimdışıyken kuyrukta bekler; ekran kilitli kalmasın (D142).
                  await awaitOrQueue(ref.read(meetupRepoProvider).end(m.id));
                  if (context.mounted) Navigator.of(context).pop();
                }
              },
              icon: const Icon(Icons.flag_outlined),
              label: Text(l.endMeetup),
            ),
          ],
        ],
    );
  }
}

/// Yarış özeti: kaç kişi vardı, ilk kim geldi, güvenlik notu (D67).
class _RaceCard extends ConsumerWidget {
  const _RaceCard({required this.meetup, required this.standings, required this.me});

  final Meetup meetup;
  final List<Standing> standings;
  final String me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final arrived = standings.where((s) => s.kind == StandingKind.arrived).length;
    final first = standings.firstOrNull;
    String? winner;
    if (first != null && first.kind == StandingKind.arrived) {
      final time = clockTime(context, first.arrivedAt!);
      winner = first.uid == me
          ? l.raceWinnerYou(time)
          : l.raceWinner(
              ref.watch(userProfileProvider(first.uid)).value?.displayName ?? '…',
              time,
            );
    }
    return Card(
      key: const Key('race-card'),
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.raceMode, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              l.raceArrivedCount(arrived, meetup.acceptedUids.length),
              key: const Key('race-count'),
            ),
            if (everyoneArrived(meetup, standings))
              Text(
                l.raceAllHere,
                key: const Key('race-all-here'),
                style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
            if (winner != null)
              Text(
                winner,
                key: const Key('race-winner'),
                style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.health_and_safety_outlined, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text(l.raceSafety, style: theme.textTheme.bodySmall)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ParticipantTile extends ConsumerWidget {
  const _ParticipantTile({
    required this.meetup,
    required this.standing,
    required this.isMe,
  });

  final Meetup meetup;
  final Standing standing;
  final bool isMe;

  static const _medals = ['🥇', '🥈', '🥉'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final lang = context.lang;
    final s = standing;
    final user = ref.watch(userProfileProvider(s.uid)).value;
    final name = isMe ? l.you : (user?.displayName ?? '…');

    final info = switch (s.kind) {
      StandingKind.arrived => [
          l.arrivedAtTime(clockTime(context, s.arrivedAt!)),
          if (meetup.race && s.place! > 1) formatGap(s.behind!, locale: lang),
        ].join(' · '),
      StandingKind.enRoute =>
        '${formatDistance(s.progress!.distanceM, locale: lang)} · '
            '${formatDuration(s.progress!.etaS, locale: lang)}',
      StandingKind.noInfo => l.noEta,
      StandingKind.invited => l.statusInvited,
      StandingKind.declined => l.statusDeclined,
    };
    final place = s.place;
    final medal = !meetup.race || place == null
        ? null
        : place <= _medals.length
            ? _medals[place - 1]
            : l.placeNth(place);
    return Card(
      key: Key('participant-${s.uid}'),
      child: ListTile(
        leading: UserAvatar(user: user, radius: 20),
        title: Text(medal == null ? name : '$medal $name'),
        subtitle: Text(info),
        trailing: Icon(
          switch (s.kind) {
            StandingKind.arrived => Icons.sports_score,
            StandingKind.enRoute || StandingKind.noInfo => Icons.check_circle,
            StandingKind.declined => Icons.cancel,
            StandingKind.invited => Icons.schedule,
          },
          color: switch (s.kind) {
            StandingKind.arrived ||
            StandingKind.enRoute ||
            StandingKind.noInfo =>
              const Color(0xFF7BC67E),
            StandingKind.declined => Colors.grey,
            StandingKind.invited => const Color(0xFFE6B84D),
          },
        ),
      ),
    );
  }
}

/// Paylaşılan metin: "Moda sahil\nBaşlangıç: bugün 19:00\nhttps://www.google.com/maps/…".
@visibleForTesting
String meetupShareText(AppLocalizations l, Meetup m, String? when) => [
      l.meetupShareText(m.title),
      if (when != null) l.meetupStartsLabel(when),
      ExternalMaps.place(m.point).toString(),
    ].join('\n');

