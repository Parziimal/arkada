import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/async/queued_write.dart';
import '../../core/geo/geo.dart';
import '../../data/models/chat_message.dart';
import '../../data/models/meetup.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../state/providers.dart';
import '../../widgets/time_format.dart';
import '../chat/chat_widgets.dart';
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
  bool _sending = false;

  static List<String> quickReplies(AppLocalizations l) =>
      [l.chatQuickOnMyWay, l.chatQuickLate, l.chatQuickHere, l.chatQuickOk];

  /// Konum kartı (D127): onaydan sonra o anki konumum, buluşmadaki herkese.
  Future<void> _sendLocation(Meetup m) async {
    final l = context.l10n;
    final at = await confirmLocationShare(context, ref, question: l.chatLocationConfirm);
    if (at == null || !mounted) return;
    await _send(m, l.chatLocationText, at: at);
  }

  Future<bool> _send(Meetup m, String raw, {GeoPoint? at}) async {
    final text = raw.trim();
    final me = ref.read(currentUidProvider);
    if (text.isEmpty || me == null || _sending) return false;
    final name = ref.read(myProfileProvider).value?.displayName ??
        (await ref.read(userRepoProvider).getUser(me))?.displayName ??
        '';
    if (!mounted) return false;
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.l10n.chatSendFailed;
    HapticFeedback.selectionClick();
    setState(() => _sending = true);
    try {
      // Çevrimdışıyken mesaj kuyrukta bekler; kutu kilitli kalmasın (D142).
      await awaitOrQueue(ref.read(chatRepoProvider).send(
            meetupId: m.id,
            from: me,
            name: name,
            text: text.length > ChatMessage.maxLength
                ? text.substring(0, ChatMessage.maxLength)
                : text,
            meetupExpiresAt: m.expiresAt,
            at: at,
          ));
      return true;
    } on FirebaseException {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
      return false;
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _onLongPress(ChatMessage msg, bool mine) async {
    if (!mine) {
      await showReportDialog(context, ref, uid: msg.from, name: msg.name, quote: msg.text);
      return;
    }
    if (!await confirmDeleteMessage(context)) return;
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
              child: ChatMessageList(messages: messages, me: me, onLongPress: _onLongPress),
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
            else if (canWrite)
              ChatComposer(
                quickReplies: quickReplies(l),
                sending: _sending,
                onSend: (t) => _send(meetup!, t),
                onLocation: () => _sendLocation(meetup!),
              ),
          ],
        ),
      ),
    );
  }
}
