import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/geo/geo.dart';
import '../../core/places/place.dart';
import '../../data/models/chat_message.dart';
import '../../state/location_tracker.dart';
import '../../state/settings_controller.dart';
import '../../widgets/time_format.dart';
import '../navigation/navigation_screen.dart';

/// Buluşma sohbeti (D122) ve birebir sohbetin (D130) ortak parçaları.

/// Konum kartı (D127) göndermeden önce: hayalet modda ya da konum bilinmiyorsa
/// uyarır; yoksa [question] ile onay ister. Onaylanırsa en son konum.
Future<GeoPoint?> confirmLocationShare(
  BuildContext context,
  WidgetRef ref, {
  required String question,
}) async {
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  if (ref.read(settingsProvider).ghostMode) {
    messenger.showSnackBar(SnackBar(content: Text(l.chatLocationGhost)));
    return null;
  }
  final at = ref.read(locationTrackerProvider).point;
  if (at == null) {
    messenger.showSnackBar(SnackBar(content: Text(l.chatLocationUnknown)));
    return null;
  }
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(question),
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
  if (ok != true || !context.mounted) return null;
  // Onay beklerken yürümüş olabilir: en son konum.
  return ref.read(locationTrackerProvider).point ?? at;
}

/// Kendi mesajını silmeden önce sorar.
Future<bool> confirmDeleteMessage(BuildContext context) async {
  final l = context.l10n;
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
  return ok == true;
}

/// Mesaj listesi (en yeni altta) ya da boşsa not.
class ChatMessageList extends ConsumerWidget {
  const ChatMessageList({
    super.key,
    required this.messages,
    required this.me,
    required this.onLongPress,
    this.emptyText,
  });

  final List<ChatMessage> messages;
  final String? me;

  /// Boşken gösterilen not; verilmezse buluşma sohbetininki.
  final String? emptyText;
  final void Function(ChatMessage message, bool mine) onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Konum kartlarında uzaklık ve yön (D127).
    final myPoint = ref.watch(locationTrackerProvider.select((s) => s.point));
    if (messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            key: const Key('chat-empty'),
            emptyText ?? context.l10n.chatEmpty,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      key: const Key('chat-list'),
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: messages.length,
      itemBuilder: (context, i) {
        final msg = messages[messages.length - 1 - i];
        final mine = msg.from == me;
        return ChatBubble(
          key: Key('chat-msg-${msg.id}'),
          message: msg,
          mine: mine,
          me: myPoint,
          onLongPress: () => onLongPress(msg, mine),
        );
      },
    );
  }
}

/// Hazır yanıtlar, 📍 konum kartı, metin kutusu ve gönder düğmesi.
class ChatComposer extends StatefulWidget {
  const ChatComposer({
    super.key,
    required this.quickReplies,
    required this.sending,
    required this.onSend,
    required this.onLocation,
  });

  final List<String> quickReplies;
  final bool sending;

  /// Metni gönderir; başarılıysa true (kutu temizlenir).
  final Future<bool> Function(String text) onSend;
  final VoidCallback onLocation;

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send(String raw, {bool fromBox = false}) async {
    if (raw.trim().isEmpty || widget.sending) return;
    final ok = await widget.onSend(raw);
    // Gönderim sürerken ekran kapanmış olabilir (denetleyici atılmış).
    if (!mounted) return;
    if (ok && fromBox && raw == _text.text) _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final sending = widget.sending;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Hazır yanıtlar: yolda tek dokunuşla.
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            children: [
              for (final (i, q) in widget.quickReplies.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ActionChip(
                    key: Key('chat-quick-$i'),
                    label: Text(q),
                    onPressed: sending ? null : () => _send(q),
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
                onPressed: sending ? null : widget.onLocation,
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
                  onSubmitted: (v) => _send(v, fromBox: true),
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
                onPressed: sending ? null : () => _send(_text.text, fromBox: true),
                icon: const Icon(Icons.send_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Sohbet balonu: ad, metin, konum kartıysa uzaklık/yön ve "Yol tarifi", saat.
/// Kendi mesajında uzun basma sil, başkasınınkinde şikâyet (D122, D127).
class ChatBubble extends StatelessWidget {
  const ChatBubble({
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
