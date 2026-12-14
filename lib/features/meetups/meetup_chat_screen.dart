import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/chat_message.dart';
import '../../data/models/meetup.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../state/providers.dart';
import '../../widgets/time_format.dart';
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

  Future<void> _send(Meetup m, String raw) async {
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
          );
      if (raw == _text.text) _text.clear();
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
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
                child: Row(
                  children: [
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
    required this.onLongPress,
  });

  final ChatMessage message;
  final bool mine;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = Theme.of(context).colorScheme;
    final time = clockTime(context, message.createdAt);
    final who = mine ? l.chatYou : message.name;
    return Semantics(
      label: l.chatMessageLabel(who, time, message.text),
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
