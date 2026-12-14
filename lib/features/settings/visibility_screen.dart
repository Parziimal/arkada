import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../state/providers.dart';
import '../../state/settings_controller.dart';
import '../../state/viewer_watch.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/time_format.dart';
import '../../theme/arkada_theme.dart';

/// "Konumumu kimler görüyor": her arkadaş için paylaşımı tek tek aç/kapat.
/// Yeni eklenenler "Yeni" etiketiyle ve eklenme tarihiyle görünür (D71).
class VisibilityScreen extends ConsumerWidget {
  const VisibilityScreen({super.key, this.highlight = const {}});

  /// Uyarı şeridinden gelindiyse yeni izleyiciler (şerit onaylanınca da
  /// "Yeni" etiketi bu ekranda kalsın).
  final Set<String> highlight;

  static Future<void> open(BuildContext context, {Set<String> highlight = const {}}) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => VisibilityScreen(highlight: highlight)),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final me = ref.watch(currentUidProvider);
    final ghost = ref.watch(settingsProvider.select((s) => s.ghostMode));
    final friends = ref.watch(friendViewsProvider);
    final fresh = {
      ...highlight,
      if (ref.watch(viewerWatchProvider) case NewViewers(:final uids)) ...uids,
    };
    final dates = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.whoSeesMe)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(l.whoSeesMeDesc),
          ),
          if (ghost)
            Card(
              color: ArkadaColors.of(context).lavenderTint,
              child: ListTile(
                leading: const Text('👻', style: TextStyle(fontSize: 24)),
                title: Text(l.whoSeesMeGhost),
              ),
            ),
          if (friends.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l.noFriends, textAlign: TextAlign.center),
            ),
          for (final f in friends)
            Card(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwitchListTile(
                    key: Key('share-${f.uid}'),
                    secondary: UserAvatar(user: f.user),
                    title: Row(
                      children: [
                        Flexible(child: Text(f.user?.displayName ?? '…')),
                        if (fresh.contains(f.uid)) ...[
                          const SizedBox(width: 8),
                          Container(
                            key: Key('viewer-new-${f.uid}'),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFE0B2),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            // Pastel etiket: iki temada da koyu yazı (D77).
                            child: Text(
                              l.viewerNewBadge,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    subtitle: Text([
                      ghost || !f.link.shareLocation
                          ? l.sharingOff
                          : (f.link.approx ? l.sharingApprox : l.sharingOn),
                      if (f.link.since case final since?)
                        l.viewerAddedOn(dates.formatShortDate(since.toLocal())),
                    ].join(' · ')),
                    value: f.link.shareLocation,
                    onChanged: me == null
                        ? null
                        : (v) => ref
                            .read(friendRepoProvider)
                            .setShareLocation(me, f.uid, v),
                  ),
                  // Paylaşım açıksa: tam yer yerine yalnız semt (~1 km, D110).
                  if (f.link.shareLocation)
                    CheckboxListTile(
                      key: Key('approx-${f.uid}'),
                      contentPadding: const EdgeInsetsDirectional.only(start: 72, end: 16),
                      title: Text(l.approxToggle),
                      subtitle: Text(l.approxToggleDesc),
                      value: f.link.approx,
                      onChanged: me == null
                          ? null
                          : (v) => ref
                              .read(friendRepoProvider)
                              .setApprox(me, f.uid, v ?? false),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

String viewerNoticeText(AppLocalizations l, ViewerNotice notice, List<String> names) =>
    switch (notice) {
      ViewerReminder(:final count) => l.viewerReminder(count),
      NewViewers() => switch (names) {
          [final a] => l.viewerNewOne(a),
          [final a, final b] => l.viewerNewTwo(a, b),
          [final a, ...final rest] => l.viewerNewMany(a, rest.length),
          [] => '',
        },
    };

/// Haritadaki uyarı şeridi (D71): yeni izleyici ya da dönemsel hatırlatma.
/// Dokununca "Konumumu kimler görüyor" açılır; ✕ yalnız kapatır. İkisi de
/// uyarıyı onaylanmış sayar.
class ViewerNoticePill extends ConsumerWidget {
  const ViewerNoticePill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notice = ref.watch(viewerWatchProvider);
    if (notice == null) return const SizedBox.shrink();
    final l = context.l10n;
    final names = switch (notice) {
      // En yeni başta.
      NewViewers(:final uids) => [
          for (final uid in uids.reversed)
            ref.watch(userProfileProvider(uid)).value?.displayName ?? '…',
        ],
      ViewerReminder() => const <String>[],
    };
    final isNew = notice is NewViewers;
    final text = '${isNew ? '👀' : '🔒'} ${viewerNoticeText(l, notice, names)}';
    void acknowledge() => ref.read(viewerWatchProvider.notifier).acknowledge();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        key: Key(isNew ? 'viewer-notice-new' : 'viewer-notice-reminder'),
        color: isNew ? const Color(0xFFFFE0B2) : const Color(0xFFFFF8E1),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        // Pastel şerit: gece haritasının koyu denetimleri arasında da koyu
        // mürekkep (D88).
        textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.ink),
        child: IconTheme.merge(
          data: const IconThemeData(color: AppColors.ink),
          child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: InkWell(
                key: const Key('viewer-notice-open'),
                onTap: () {
                  acknowledge();
                  VisibilityScreen.open(
                    context,
                    highlight: {if (notice case NewViewers(:final uids)) ...uids},
                  );
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            text,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.chevron_right_rounded, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              key: const Key('viewer-notice-dismiss'),
              tooltip: l.viewerDismiss,
              onPressed: acknowledge,
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
          ],
          ),
        ),
      ),
    );
  }
}
