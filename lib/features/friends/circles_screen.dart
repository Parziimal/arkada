import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/friend_circle.dart';
import '../../state/circles.dart';
import '../../state/providers.dart';
import '../../state/settings_controller.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/time_format.dart';

/// Ayarlar → Çemberlerim (§5.8, D124): "Aile", "Okul" gibi gruplar. Yalnız
/// bu telefonda; haritayı süzmek ve paylaşımı toplu açıp kapatmak için.
class CirclesScreen extends ConsumerWidget {
  const CirclesScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const CirclesScreen()),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final circles = ref.watch(myCirclesProvider);
    final friends = {for (final f in ref.watch(friendViewsProvider)) f.uid};
    final full = circles.length >= FriendCircle.maxCircles;
    return Scaffold(
      appBar: AppBar(title: Text(l.circles)),
      floatingActionButton: full
          ? null
          : FloatingActionButton.extended(
              key: const Key('circle-add'),
              onPressed: () => _create(context, ref),
              icon: const Icon(Icons.add_rounded),
              label: Text(l.circleNew),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(l.circlesInfo),
          ),
          if (circles.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l.circlesEmpty, textAlign: TextAlign.center),
            ),
          for (final c in circles)
            Card(
              child: ListTile(
                key: Key('circle-${c.id}'),
                leading: ExcludeSemantics(
                  child: Text(c.emoji, style: const TextStyle(fontSize: 28)),
                ),
                title: Text(c.name),
                subtitle: Text(l.circleMembers(c.members.where(friends.contains).length)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => CircleScreen.open(context, c.id),
              ),
            ),
          if (full)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l.circleLimit, textAlign: TextAlign.center),
            ),
        ],
      ),
    );
  }

  static Future<void> _create(BuildContext context, WidgetRef ref) async {
    final r = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const CircleNameDialog(),
    );
    if (r == null || !context.mounted) return;
    final id = ref.read(myCirclesProvider.notifier).add(r.$1, r.$2);
    if (id != null) await CircleScreen.open(context, id);
  }
}

/// Çemberin adı ve simgesi. (ad, simge) ile kapanır.
class CircleNameDialog extends StatefulWidget {
  const CircleNameDialog({super.key, this.name = '', this.emoji});

  final String name;
  final String? emoji;

  @override
  State<CircleNameDialog> createState() => _CircleNameDialogState();
}

class _CircleNameDialogState extends State<CircleNameDialog> {
  late final _name = TextEditingController(text: widget.name);
  late String _emoji = widget.emoji ?? FriendCircle.emojis.first;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ok = _name.text.trim().isNotEmpty;
    void save() => Navigator.of(context).pop((_name.text, _emoji));
    return AlertDialog(
      title: Text(widget.name.isEmpty ? l.circleNew : l.circleRename),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('circle-name'),
              controller: _name,
              autofocus: true,
              maxLength: FriendCircle.maxName,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: l.circleName, hintText: l.circleNameHint),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => ok ? save() : null,
            ),
            const SizedBox(height: 8),
            Text(l.circleIcon, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 4),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final (i, e) in FriendCircle.emojis.indexed)
                  ChoiceChip(
                    key: Key('circle-emoji-$i'),
                    label: Text(e, style: const TextStyle(fontSize: 20)),
                    selected: e == _emoji,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _emoji = e),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const Key('circle-save'),
          onPressed: ok ? save : null,
          child: Text(l.save),
        ),
      ],
    );
  }
}

/// Bir çember: üyeler ve toplu paylaşım.
class CircleScreen extends ConsumerWidget {
  const CircleScreen({super.key, required this.id});

  final String id;

  static Future<void> open(BuildContext context, String id) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => CircleScreen(id: id)),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    FriendCircle? circle;
    for (final c in ref.watch(myCirclesProvider)) {
      if (c.id == id) circle = c;
    }
    if (circle == null) return Scaffold(appBar: AppBar());
    final c = circle;
    final me = ref.watch(currentUidProvider);
    final ghost = ref.watch(settingsProvider.select((s) => s.ghostMode));
    final friends = [
      for (final f in ref.watch(friendViewsProvider))
        if (f.user != null) f,
    ];
    final members = [for (final f in friends) if (c.members.contains(f.uid)) f];
    final on = members.where((f) => f.link.shareLocation).length;
    final notifier = ref.read(myCirclesProvider.notifier);

    Future<void> shareAll(bool share) async {
      if (me == null) return;
      HapticFeedback.selectionClick();
      final repo = ref.read(friendRepoProvider);
      // Hepsi birden başlatılır: çevrimdışıyken sırayla beklenirse yalnız ilki
      // kuyruğa girer, gerisi bağlantı gelene dek yazılmaz (D142).
      await Future.wait([
        for (final f in members)
          if (f.link.shareLocation != share) repo.setShareLocation(me, f.uid, share),
      ]);
    }

    Future<void> rename() async {
      final r = await showDialog<(String, String)>(
        context: context,
        builder: (_) => CircleNameDialog(name: c.name, emoji: c.emoji),
      );
      if (r != null) notifier.rename(c.id, r.$1, r.$2);
    }

    Future<void> delete() async {
      final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Text(l.circleDeleteConfirm(c.name)),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l.cancel)),
            FilledButton(
              key: const Key('circle-delete-confirm'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l.circleDelete),
            ),
          ],
        ),
      );
      if (yes != true || !context.mounted) return;
      notifier.remove(c.id);
      Navigator.of(context).pop();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('${c.emoji} ${c.name}'),
        actions: [
          IconButton(
            key: const Key('circle-rename'),
            tooltip: l.circleRename,
            onPressed: rename,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            key: const Key('circle-delete'),
            tooltip: l.circleDelete,
            onPressed: delete,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (members.isNotEmpty)
            Card(
              child: SwitchListTile(
                key: const Key('circle-share'),
                title: Text(l.circleShare),
                subtitle: Text(ghost ? l.circleShareGhost : l.circleShareState(on, members.length)),
                value: on == members.length,
                onChanged: me == null ? null : shareAll,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
            child: Text(l.circleWho, style: Theme.of(context).textTheme.titleSmall),
          ),
          if (friends.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l.circleNoFriends, textAlign: TextAlign.center),
            ),
          for (final f in friends)
            CheckboxListTile(
              key: Key('circle-member-${f.uid}'),
              secondary: UserAvatar(user: f.user),
              title: Text(f.user!.displayName),
              value: c.members.contains(f.uid),
              onChanged: (v) => notifier.setMember(c.id, f.uid, v ?? false),
            ),
        ],
      ),
    );
  }
}

/// Arkadaş listesinin üstünde çember seçimi (D124): seçilen çember listede
/// ve haritada süzgeç olur.
class CircleChips extends ConsumerWidget {
  const CircleChips({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final circles = ref.watch(myCirclesProvider);
    final active = ref.watch(activeCircleProvider);
    final select = ref.read(activeCircleIdProvider.notifier).select;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          ChoiceChip(
            key: const Key('circle-chip-all'),
            label: Text(l.circleAll),
            selected: active == null,
            onSelected: (_) => select(null),
          ),
          for (final c in circles)
            ChoiceChip(
              key: Key('circle-chip-${c.id}'),
              label: Text('${c.emoji} ${c.name}'),
              selected: active?.id == c.id,
              onSelected: (on) => select(on ? c.id : null),
            ),
          ActionChip(
            key: const Key('circles-edit'),
            avatar: const Icon(Icons.tune_rounded, size: 18),
            label: Text(l.circleEdit),
            onPressed: () => CirclesScreen.open(context),
          ),
        ],
      ),
    );
  }
}
