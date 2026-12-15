import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/async/queued_write.dart';
import '../../core/geo/geo.dart';
import '../../core/location/motion.dart';
import '../../data/models/poke.dart';
import '../../data/models/status_reply.dart';
import '../../data/models/user_status.dart';
import '../../state/location_tracker.dart';
import '../../state/providers.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/time_format.dart';
import '../chat/direct_chat_screen.dart';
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
    final unread = ref.watch(directUnreadProvider(uid));
    final distance =
        me != null && loc != null ? haversineMeters(me, loc.point) : null;
    final where = <String>[
      // Yalnız semt (D110): uzaklık hücre merkezine, ~1 km oynar.
      if (loc != null && loc.approximate) l.approxShown,
      // "🏠 evde" (D111): yerin kendisi değil, yalnız etiketi.
      if (loc?.place case final place?) l.atPlace(place.name),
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
      // "🔋 %10" ya da "⚡ %80 · şarjda" (D116).
      if (loc?.battery case final b?) l.batteryLevel(b.charging ? 'yes' : 'no', '${b.level}'),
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
              // Sahte konum uygulamasından gelen konum (D133).
              if (loc.mocked && !loc.approximate)
                Text(
                  key: const Key('friend-mock'),
                  l.locationMocked,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
                ),
            ],
            const SizedBox(height: 20),
            // "Geliyorum" yol tarifinin hemen üstünde: önce haber ver, sonra git.
            // Öbür durumlara "Ben de" (D118); yalnız kalmak isteyene yanıt yok.
            if (view?.status case final status? when StatusReply.kindFor(status) != null) ...[
              _StatusReplyButton(
                owner: uid,
                status: status,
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
            const SizedBox(height: 8),
            // Birebir sohbet (D130); okunmamış mesaj varsa "Mesaj · yeni".
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                key: const Key('friend-chat'),
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => DirectChatScreen(peer: uid),
                  ));
                },
                icon: Badge(
                  isLabelVisible: unread,
                  smallSize: 8,
                  child: const Icon(Icons.chat_bubble_outline_rounded),
                ),
                label: Text(unread ? l.chatMessageNew : l.chatMessage),
              ),
            ),
            const SizedBox(height: 12),
            // Hızlı tepki: 👋 ❤️ 😂 🔥 🤗 (§5.6, D109).
            _PokeRow(to: uid, name: user?.displayName ?? ''),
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
                    final done = await confirmAndBlock(
                      context,
                      ref,
                      uid: uid,
                      name: user?.displayName ?? '',
                    );
                    // Engelleme sunucuyu bekler; kart o arada kapandıysa
                    // alttaki ekranı kapatma.
                    if (done && context.mounted) Navigator.of(context).pop();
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

/// "🙋 Müsaitim" diyen arkadaşa tek dokunuşla "Geliyorum 👋" (D65), öbür
/// durumlara "Ben de ☕" (D118). Bildirim yok: arkadaş uygulamayı açınca
/// haritadaki durum şeridinde görür.
class _StatusReplyButton extends ConsumerStatefulWidget {
  const _StatusReplyButton({required this.owner, required this.status, required this.name});

  final String owner;
  final UserStatus status;
  final String name;

  @override
  ConsumerState<_StatusReplyButton> createState() => _StatusReplyButtonState();
}

class _StatusReplyButtonState extends ConsumerState<_StatusReplyButton> {
  bool _busy = false;

  Future<void> _run(Future<void> Function(String me) action) async {
    final me = ref.read(currentUidProvider);
    if (me == null || _busy) return;
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.l10n.replyFailed;
    setState(() => _busy = true);
    try {
      await awaitOrQueue(action(me));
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
    final coming = StatusReply.kindFor(widget.status) == StatusReply.coming;
    return SizedBox(
      width: double.infinity,
      child: FilledButton.tonal(
        key: Key(coming ? 'reply-coming' : 'reply-metoo'),
        onPressed: _busy
            ? null
            : () {
                // Dokunsal geri bildirim: "Geliyorum" (§4.7, D90).
                HapticFeedback.lightImpact();
                _run((me) => repo.reply(widget.owner, me, widget.status));
              },
        child: Text(coming ? l.replyComing : l.replyMeToo(widget.status.emoji)),
      ),
    );
  }
}

/// Arkadaşa tek dokunuşla hızlı tepki (D109). Anlık bildirim yok (Spark planı,
/// §5.1): arkadaş uygulamayı açınca haritada görür. Sonuç kartın içinde yazar
/// (alttaki SnackBar kartın arkasında kalırdı).
class _PokeRow extends ConsumerStatefulWidget {
  const _PokeRow({required this.to, required this.name});

  final String to;
  final String name;

  @override
  ConsumerState<_PokeRow> createState() => _PokeRowState();
}

class _PokeRowState extends ConsumerState<_PokeRow> {
  bool _busy = false;
  String? _note;

  Future<void> _send(String emoji) async {
    final me = ref.read(currentUidProvider);
    if (me == null || _busy) return;
    final l = context.l10n;
    final now = DateTime.now();
    final last = ref.read(pokesSentProvider)[widget.to];
    if (last != null && now.difference(last) < Poke.cooldown) {
      setState(() => _note = l.pokeWait);
      return;
    }
    // Dokunsal geri bildirim (§4.7).
    HapticFeedback.selectionClick();
    setState(() => _busy = true);
    // Gönderim sürerken kart kapanabilir; ref'e o noktadan sonra dokunulmaz,
    // bekleme süresi yine kaydedilir.
    final sent = ref.read(pokesSentProvider.notifier);
    String note;
    try {
      // Çevrimdışıyken tepki kuyrukta bekler (D142).
      await awaitOrQueue(ref.read(pokeRepoProvider).send(from: me, to: widget.to, emoji: emoji));
      sent.sent(widget.to, now);
      note = l.pokeSent(emoji, widget.name);
    } on FirebaseException {
      note = l.pokeFailed;
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _note = note;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = Theme.of(context).colorScheme;
    String what(String emoji) => switch (emoji) {
          '👋' => l.pokeWave,
          '❤️' => l.pokeHeart,
          '😂' => l.pokeLaugh,
          '🔥' => l.pokeFire,
          _ => l.pokeHug,
        };
    return Column(
      children: [
        Text(l.pokeTitle, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final (i, emoji) in Poke.emojis.indexed)
              Semantics(
                button: true,
                label: l.pokeSend(what(emoji)),
                enabled: !_busy,
                onTap: _busy ? null : () => _send(emoji),
                excludeSemantics: true,
                child: InkResponse(
                  key: Key('poke-$i'),
                  radius: 26,
                  onTap: _busy ? null : () => _send(emoji),
                  child: Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.surfaceContainerHighest,
                    ),
                    child: Text(emoji, style: const TextStyle(fontSize: 24)),
                  ),
                ),
              ),
          ],
        ),
        if (_note != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Semantics(
              liveRegion: true,
              child: Text(
                key: const Key('poke-note'),
                _note!,
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }
}

