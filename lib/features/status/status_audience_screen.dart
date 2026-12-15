import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/circles.dart';
import '../../state/providers.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/time_format.dart';

/// "Durumumu kimler görsün" (D136): konumumu gören arkadaşlardan bazılarına
/// durumu gizle. Konum paylaşımı değişmez. Çemberler (D124) tek dokunuşla
/// "yalnız bu çember görsün" yapar. İşaret arkadaşlık belgemde (`noStatus`);
/// kurallar okumayı ve yanıtı (Geliyorum, Ben de) aynı koşulla süzer.
class StatusAudienceScreen extends ConsumerWidget {
  const StatusAudienceScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const StatusAudienceScreen()),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final me = ref.watch(currentUidProvider);
    final friends = [
      for (final f in ref.watch(friendViewsProvider))
        if (f.user != null) f,
    ];
    final circles = ref.watch(myCirclesProvider);
    final sharing = [for (final f in friends) if (f.link.shareLocation) f.uid];
    final seeing = {for (final f in friends) if (f.link.seesStatus) f.uid};

    /// Durumu yalnız [who] görsün (null: hepsi). Konumu görmeyenlerin işareti
    /// de ayarlanır ki sonradan paylaşım açılınca seçim bozulmasın.
    Future<void> only(Set<String>? who) async {
      if (me == null) return;
      HapticFeedback.selectionClick();
      final repo = ref.read(friendRepoProvider);
      // Hepsi birden başlatılır: çevrimdışıyken sırayla beklenirse yalnız ilki
      // kuyruğa girer, gerisi bağlantı gelene dek yazılmaz (D142).
      await Future.wait([
        for (final f in friends)
          if (f.link.noStatus == (who == null || who.contains(f.uid)))
            repo.setStatusVisible(me, f.uid, who == null || who.contains(f.uid)),
      ]);
    }

    bool sameAs(Set<String> who) {
      final target = {for (final uid in sharing) if (who.contains(uid)) uid};
      return target.isNotEmpty &&
          target.length == seeing.length &&
          target.containsAll(seeing);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l.statusAudienceTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(l.statusAudienceDesc),
          ),
          if (friends.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l.noFriends, textAlign: TextAlign.center),
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  key: const Key('audience-all'),
                  label: Text(l.statusAudienceEveryone),
                  selected: sharing.isNotEmpty && seeing.length == sharing.length,
                  onSelected: me == null ? null : (_) => only(null),
                ),
                for (final c in circles)
                  if (c.members.any(friends.map((f) => f.uid).contains))
                    ChoiceChip(
                      key: Key('audience-circle-${c.id}'),
                      label: Text('${c.emoji} ${c.name}'),
                      selected: sameAs(c.members),
                      onSelected: me == null ? null : (_) => only(c.members),
                    ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  for (final f in friends)
                    CheckboxListTile(
                      key: Key('audience-${f.uid}'),
                      secondary: UserAvatar(user: f.user),
                      title: Text(f.user!.displayName),
                      subtitle: f.link.shareLocation ? null : Text(l.statusAudienceNoLocation),
                      value: f.link.seesStatus,
                      onChanged: me == null || !f.link.shareLocation
                          ? null
                          : (v) => ref
                              .read(friendRepoProvider)
                              .setStatusVisible(me, f.uid, v ?? true),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
