import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/geo/geo.dart';
import '../../core/places/place.dart';
import '../../data/models/chat_message.dart';
import '../../data/models/meetup.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../state/location_tracker.dart';
import '../../state/providers.dart';
import '../../state/settings_controller.dart';
import '../../widgets/time_format.dart';
import '../navigation/navigation_screen.dart';
import '../safety/safety_actions.dart';

/// Buluşma sohbeti (DECISIONS D122). Davetliler okur; davetli ya da katılan
/// buluşma sürerken yazar. Hazır yanıtlar: "Yoldayım", "Gecikeceğim"...
/// Kendi mesajına uzun basınca silinir, başkasınınkine uzun basınca şikâyet.
class MeetupChatScreen extends ConsumerStatefulWidget {
  const MeetupChatScreen({super.key, required this.meetupId});

  final String meetupId;

  @override
  ConsumerState<MeetupChatScreen> createState() => _MeetupChatScreenState();
}

class _MeetupChatScreenState extends ConsumerState<MeetupChatScreen> {
  final _text = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  static List<String> quickReplies(AppLocalizations l) =>
      [l.chatQuickOnMyWay, l.chatQuickLate, l.chatQuickHere, l.chatQuickOk];

  /// Konum kartı (D127): onaydan sonra o anki konumum, buluşmadaki herkese.
  Future<void> _sendLocation(Meetup m) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    if (ref.read(settingsProvider).ghostMode) {
      messenger.showSnackBar(SnackBar(content: Text(l.chatLocationGhost)));
      return;
    }
    final at = ref.read(locationTrackerProvider).point;
    if (at == null) {
      messenger.showSnackBar(SnackBar(content: Text(l.chatLocationUnknown)));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(l.chatLocationConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          FilledButton(
            key: const Key('chat-location-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.chatLocationSend),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    // Onay beklerken yürümüş olabilir: en son konum.
    await _send(m, l.chatLocationText, at: ref.read(locationTrackerProvider).point ?? at);
  }

  Future<void> _send(Meetup m, String raw, {GeoPoint? at}) async {
    final text = raw.trim();
    final me = ref.read(currentUidProvider);
    if (text.isEmpty || me == null || _sending) return;
    final name = ref.read(myProfileProvider).value?.displayName ??
        (await ref.read(userRepoProvider).getUser(me))?.displayName ??
        '';
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.l10n.chatSendFailed;
    HapticFeedback.selectionClick();
    setState(() => _sending = true);
    try {
      await ref.read(chatRepoProvider).send(
            meetupId: m.id,
            from: me,
            name: name,
            text: text.length > ChatMessage.maxLength
                ? text.substring(0, ChatMessage.maxLength)
                : text,
            meetupExpiresAt: m.expiresAt,
            at: at,
          );
      if (at == null && raw == _text.text) _text.clear();
    } on FirebaseException {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _onLongPress(ChatMessage msg, bool mine) async {
    final l = context.l10n;
    if (!mine) {
      await showReportDialog(context, ref, uid: msg.from, name: msg.name, quote: msg.text);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(l.chatDeleteConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          FilledButton(
            key: const Key('chat-delete-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.chatDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(chatRepoProvider).delete(widget.meetupId, msg.id);
    } on FirebaseException {
      // Silinemediyse mesaj yerinde kalır; ağ dönünce yeniden denenebilir.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final me = ref.watch(currentUidProvider);
    // Gönderirken adım hazır olsun.
    ref.watch(myProfileProvider);
    Meetup? meetup;
    for (final m in ref.watch(liveMeetupsProvider)) {
      if (m.id == widget.meetupId) meetup = m;
    }
    final messages = ref.watch(meetupMessagesProvider(widget.meetupId)).value ?? const [];
    // Konum kartlarında uzaklık ve yön (D127).
    final myPoint = ref.watch(locationTrackerProvider.select((s) => s.point));
    // Açıkken gelenler okunmuş sayılır.
    if (messages.isNotEmpty) {
      final last = messages.last.createdAt;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(chatSeenProvider.notifier).markSeen(widget.meetupId, last);
      });
    }
    final status = meetup == null || me == null ? null : meetup.statusOf(me);
    final canWrite =
        status == ParticipantStatus.invited || status == ParticipantStatus.accepted;
    final closedNote = meetup == null
        ? l.chatClosed
        : status == ParticipantStatus.declined
            ? l.chatDeclined
            : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(meetup == null ? l.chat : l.chatTitle(meetup.title)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: messages.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          key: const Key('chat-empty'),
                          l.chatEmpty,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.builder(
                      key: const Key('chat-list'),
                      reverse: true,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      itemCount: messages.length,
                      itemBuilder: (context, i) {
                        final msg = messages[messages.length - 1 - i];
                        final mine = msg.from == me;
                        return _Bubble(
                          key: Key('chat-msg-${msg.id}'),
                          message: msg,
                          mine: mine,
                          me: myPoint,
                          onLongPress: () => _onLongPress(msg, mine),
                        );
                      },
                    ),
            ),
            if (closedNote != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  key: const Key('chat-closed'),
                  closedNote,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              )
            else if (canWrite) ...[
              // Hazır yanıtlar: yolda tek dokunuşla.
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  children: [
                    for (final (i, q) in quickReplies(l).indexed)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ActionChip(
                          key: Key('chat-quick-$i'),
                          label: Text(q),
                          onPressed: _sending ? null : () => _send(meetup!, q),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                child: Row(
                  children: [
                    IconButton(
                      key: const Key('chat-location'),
                      tooltip: l.chatSendLocation,
                      onPressed: _sending ? null : () => _sendLocation(meetup!),
                      icon: const Icon(Icons.my_location_rounded),
                    ),
                    Expanded(
                      child: TextField(
                        key: const Key('chat-input'),
                        controller: _text,
                        minLines: 1,
                        maxLines: 4,
                        maxLength: ChatMessage.maxLength,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (v) => _send(meetup!, v),
                        decoration: InputDecoration(
                          hintText: l.chatHint,
                          counterText: '',
                          border: const OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(24)),
                          ),
                          isDense: true,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('chat-send'),
                      tooltip: l.chatSend,
                      onPressed: _sending ? null : () => _send(meetup!, _text.text),
                      icon: const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    super.key,
    required this.message,
    required this.mine,
    required this.me,
    required this.onLongPress,
  });

  final ChatMessage message;
  final bool mine;

  /// Benim konumum (konum kartında uzaklık için), bilinmiyorsa null.
  final GeoPoint? me;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = Theme.of(context).colorScheme;
    final time = clockTime(context, message.createdAt);
    final who = mine ? l.chatYou : message.name;
    final at = message.at;
    final me = this.me;
    // "350 m kuzeydoğuda" (D127).
    final where = at == null || me == null || mine
        ? null
        : l.distanceDirection(
            formatDistance(haversineMeters(me, at), locale: context.lang),
            l.compassDir(compassPoint(bearingDegrees(me, at))),
          );
    final text = [message.text, ?where].join(' · ');
    void directions() => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => NavigationScreen.place(
            place: Place(name: '${message.name} 📍', point: at!),
          ),
        ));
    return Semantics(
      label: l.chatMessageLabel(who, time, text),
      onTap: at == null || mine ? null : directions,
      hint: mine ? l.chatDelete : l.chatReport,
      onLongPress: onLongPress,
      excludeSemantics: true,
      child: Align(
        alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
          child: GestureDetector(
            onLongPress: onLongPress,
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 3),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: mine ? c.primaryContainer : c.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!mine)
                    Text(
                      message.name,
                      style: Theme.of(context)
                          .textTheme
                          .labelMedium
                          ?.copyWith(fontWeight: FontWeight.w700, color: c.onSurface),
                    ),
                  Text(
                    message.text,
                    style: TextStyle(color: mine ? c.onPrimaryContainer : c.onSurface),
                  ),
                  if (where != null)
                    Text(
                      where,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.onSurface),
                    ),
                  if (at != null && !mine)
                    TextButton.icon(
                      key: Key('chat-loc-go-${message.id}'),
                      onPressed: directions,
                      icon: const Icon(Icons.directions_rounded),
                      label: Text(l.directions),
                    ),
                  Text(
                    time,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: mine ? c.onPrimaryContainer : c.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
