import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/async/queued_write.dart';
import '../../core/geo/geo.dart';
import '../../data/models/chat_message.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../state/providers.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/time_format.dart';
import '../safety/safety_actions.dart';
import 'chat_widgets.dart';

/// İki arkadaşın sohbeti (DECISIONS D130). Yalnız ikisi görür, yalnız
/// arkadaşken yazılır; mesajlar 7 gün sonra silinir. Kendi mesajına uzun
/// basınca sil, onunkine uzun basınca şikâyet; 📍 ile konum kartı (D127).
class DirectChatScreen extends ConsumerStatefulWidget {
  const DirectChatScreen({super.key, required this.peer});

  final String peer;

  @override
  ConsumerState<DirectChatScreen> createState() => _DirectChatScreenState();
}

class _DirectChatScreenState extends ConsumerState<DirectChatScreen> {
  bool _sending = false;

  static List<String> quickReplies(AppLocalizations l) =>
      [l.chatQuickWhere, l.chatQuickOnMyWay, l.chatQuickHere, l.chatQuickOk];

  String get _peerName => ref.read(userProfileProvider(widget.peer)).value?.displayName ?? '';

  Future<void> _sendLocation() async {
    final l = context.l10n;
    final at = await confirmLocationShare(
      context,
      ref,
      question: l.chatLocationConfirmDirect(_peerName),
    );
    if (at == null || !mounted) return;
    await _send(l.chatLocationText, at: at);
  }

  Future<bool> _send(String raw, {GeoPoint? at}) async {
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
      await awaitOrQueue(ref.read(directChatRepoProvider).send(
            me: me,
            peer: widget.peer,
            name: name,
            text: text.length > ChatMessage.maxLength
                ? text.substring(0, ChatMessage.maxLength)
                : text,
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
    final me = ref.read(currentUidProvider);
    if (me == null || !await confirmDeleteMessage(context)) return;
    try {
      await ref.read(directChatRepoProvider).delete(me, widget.peer, msg.id);
    } on FirebaseException {
      // Silinemediyse mesaj yerinde kalır.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final me = ref.watch(currentUidProvider);
    ref.watch(myProfileProvider);
    final peer = ref.watch(userProfileProvider(widget.peer)).value;
    final messages = ref.watch(directMessagesProvider(widget.peer)).value ?? const [];
    final thread = ref.watch(chatThreadsProvider.select((s) => s.value?[widget.peer]));
    // Arkadaşlık bilinene dek yazılabilir say: açılışta not yanıp sönmesin.
    final friends = ref.watch(friendsProvider).value;
    final isFriend = friends == null || friends.any((f) => f.friendUid == widget.peer);
    // Açıkken gelenler okunmuş sayılır.
    final seenAt = [
      if (messages.isNotEmpty) messages.last.createdAt,
      ?thread?.at,
    ].fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    if (seenAt != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(chatSeenProvider.notifier).markSeen(directSeenKey(widget.peer), seenAt);
        }
      });
    }

    return Scaffold(
      appBar: AppBar(
        // Geri düğmesinin hemen yanında avatar; düğme yoksa kenara yapışmasın.
        titleSpacing: Navigator.of(context).canPop() ? 0 : null,
        title: Row(
          children: [
            UserAvatar(user: peer, radius: 16),
            const SizedBox(width: 10),
            Flexible(
              child: Text(peer?.displayName ?? l.chat, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ChatMessageList(
                messages: messages,
                me: me,
                onLongPress: _onLongPress,
                emptyText: l.chatDirectEmpty,
              ),
            ),
            if (!isFriend)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  key: const Key('chat-closed'),
                  l.chatDirectNotFriends,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              )
            else
              ChatComposer(
                quickReplies: quickReplies(l),
                sending: _sending,
                onSend: _send,
                onLocation: _sendLocation,
              ),
          ],
        ),
      ),
    );
  }
}
