import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/geo/geo.dart';
import '../../data/models/app_user.dart';
import '../../data/models/friendship.dart';
import '../../data/repositories/friend_repository.dart';
import '../../state/circles.dart';
import '../../state/location_tracker.dart';
import '../../state/providers.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/time_format.dart';
import '../safety/safety_actions.dart';
import '../status/status_sheet.dart';
import 'circles_screen.dart';
import 'friend_sheet.dart';
import 'invite_sheet.dart';
import '../../theme/arkada_theme.dart';
import '../../theme/motion.dart';
import '../../widgets/background_write.dart';

/// Arkadaşlar yakından uzağa; konumu görünmeyenler sonda, ada göre. Liste,
/// ekran okuyucu kullananlar için haritanın yerini de tutar (D58). Haritadaki
/// "en yakın" şeridi de bunu kullanır (D92).
List<FriendView> sortByDistance(List<FriendView> friends, GeoPoint? me) {
  double? dist(FriendView f) =>
      (me == null || f.location == null) ? null : haversineMeters(me, f.location!.point);
  String name(FriendView f) => (f.user?.displayName ?? '').toLowerCase();
  return [...friends]..sort((a, b) {
      final da = dist(a), db = dist(b);
      if (da != null && db != null) return da.compareTo(db);
      if (da != null) return -1;
      if (db != null) return 1;
      return name(a).compareTo(name(b));
    });
}

class FriendsScreen extends ConsumerWidget {
  const FriendsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final me = ref.watch(locationTrackerProvider.select((s) => s.point));
    final all = sortByDistance(ref.watch(friendViewsProvider), me);
    // Seçili çember listeyi de süzer (D124).
    final circle = ref.watch(activeCircleProvider);
    final hasCircles = ref.watch(myCirclesProvider).isNotEmpty;
    final friends = circle == null ? all : [for (final f in all) if (circle.members.contains(f.uid)) f];
    final incoming = ref.watch(incomingRequestsProvider).value ?? const [];
    final outgoing = ref.watch(outgoingRequestsProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: Text(l.friends)),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add-friend'),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          sheetAnimationStyle: sheetMotion(context),
          isScrollControlled: true,
          builder: (_) => const AddFriendSheet(),
        ),
        icon: const Icon(Icons.person_add_alt_1),
        label: Text(l.addFriend),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (incoming.isNotEmpty) ...[
            _Header(l.incomingRequests),
            for (final r in incoming) _IncomingTile(request: r),
            const SizedBox(height: 12),
          ],
          if (outgoing.isNotEmpty) ...[
            _Header(l.outgoingRequests),
            for (final r in outgoing)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.hourglass_top_rounded),
                  title: Text(r.toName ?? r.to),
                  trailing: TextButton(
                    onPressed: () => writeInBackground(
                        context, ref.read(friendRepoProvider).deleteRequest(r)),
                    child: Text(l.cancel),
                  ),
                ),
              ),
            const SizedBox(height: 12),
          ],
          _Header(l.friends),
          if (hasCircles && all.isNotEmpty) const CircleChips(),
          if (all.isEmpty) const _NoFriends(),
          if (all.isNotEmpty && friends.isEmpty)
            Padding(
              key: const Key('circle-empty'),
              padding: const EdgeInsets.all(24),
              child: Text(l.circleMembers(0), textAlign: TextAlign.center),
            ),
          for (final f in friends)
            Card(
              child: ListTile(
                leading: UserAvatar(user: f.user),
                title: Text(f.user?.displayName ?? '…'),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (f.status != null)
                      StatusLine(status: f.status!, showUntil: false),
                    // Okunmamış birebir mesaj (D130).
                    if (ref.watch(directUnreadProvider(f.uid)))
                      Text(
                        key: Key('friend-unread-${f.uid}'),
                        l.chatNewMessage,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    Text(
                      key: Key('friend-where-${f.uid}'),
                      f.location == null
                          ? l.locationHidden
                          : [
                              if (f.location!.approximate) l.approxShown,
                              if (f.location!.place case final place?) l.atPlace(place.name),
                              // Listede yalnız azalmışsa (D116).
                              if (f.location!.lowBattery)
                                l.batteryLevel('no', '${f.location!.battery!.level}'),
                              if (me != null)
                                l.distanceDirection(
                                  formatDistance(
                                    haversineMeters(me, f.location!.point),
                                    locale: context.lang,
                                  ),
                                  l.compassDir(
                                    compassPoint(bearingDegrees(me, f.location!.point)),
                                  ),
                                ),
                              l.updatedAgo(timeAgo(context, f.location!.updatedAt)),
                            ].join(' · '),
                    ),
                  ],
                ),
                onTap: () => showModalBottomSheet<void>(
                  context: context,
                  sheetAnimationStyle: sheetMotion(context),
                  builder: (_) => FriendSheet(uid: f.uid),
                ),
                trailing: PopupMenuButton<String>(
                  key: Key('friend-menu-${f.uid}'),
                  onSelected: (v) async {
                    final name = f.user?.displayName ?? '';
                    if (v == 'block' || v == 'report') {
                      await runSafetyAction(
                        context,
                        ref,
                        v == 'block' ? SafetyAction.block : SafetyAction.report,
                        uid: f.uid,
                        name: name,
                      );
                      return;
                    }
                    if (v != 'remove') return;
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        content: Text(
                          l.removeFriendConfirm(f.user?.displayName ?? ''),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: Text(l.cancel),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: Text(l.removeFriend),
                          ),
                        ],
                      ),
                    );
                    final me = ref.read(currentUidProvider);
                    if (ok == true && me != null && context.mounted) {
                      writeInBackground(
                          context, ref.read(friendRepoProvider).removeFriend(me, f.uid));
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'remove', child: Text(l.removeFriend)),
                    PopupMenuItem(
                      key: const Key('menu-report'),
                      value: 'report',
                      child: Text(l.report),
                    ),
                    PopupMenuItem(
                      key: const Key('menu-block'),
                      value: 'block',
                      child: Text(l.block),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
        child: Text(
          text,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      );
}

class _IncomingTile extends ConsumerWidget {
  const _IncomingTile({required this.request});

  final FriendRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final user = ref.watch(userProfileProvider(request.from)).value;
    return Card(
      color: ArkadaColors.of(context).roseTint,
      child: ListTile(
        leading: UserAvatar(user: user),
        title: Text(user?.displayName ?? request.fromName),
        // Wrap: dar telefonlarda (≈ 360-430 dp) iki düğme yan yana sığmazsa
        // alt satıra geçer (Row taşıyordu).
        subtitle: Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton(
              key: Key('accept-${request.from}'),
              onPressed: () {
                // Dokunsal geri bildirim: istek kabul (§4.7, D90).
                HapticFeedback.lightImpact();
                writeInBackground(context, ref.read(friendRepoProvider).accept(request));
              },
              child: Text(l.accept),
            ),
            TextButton(
              onPressed: () => writeInBackground(
                  context, ref.read(friendRepoProvider).deleteRequest(request)),
              child: Text(l.decline),
            ),
          ],
        ),
        // Tanımadığım biri istek atıyorsa: şikâyet et / engelle (D43).
        trailing: PopupMenuButton<SafetyAction>(
          key: Key('request-menu-${request.from}'),
          onSelected: (a) => runSafetyAction(
            context,
            ref,
            a,
            uid: request.from,
            name: user?.displayName ?? request.fromName,
          ),
          itemBuilder: (_) => [
            PopupMenuItem(value: SafetyAction.report, child: Text(l.report)),
            PopupMenuItem(value: SafetyAction.block, child: Text(l.block)),
          ],
        ),
      ),
    );
  }
}

/// E-posta veya telefonla kullanıcı arayıp istek gönderme.
class AddFriendSheet extends ConsumerStatefulWidget {
  const AddFriendSheet({super.key});

  @override
  ConsumerState<AddFriendSheet> createState() => _AddFriendSheetState();
}

class _AddFriendSheetState extends ConsumerState<AddFriendSheet> {
  final _query = TextEditingController();
  List<AppUser>? _results;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final r = await ref.read(userRepoProvider).search(_query.text);
      // Arama sürerken ekrandan çıkılmış olabilir.
      if (!mounted) return;
      setState(() {
        _results = r;
        if (r.isEmpty) _message = context.l10n.noResults;
      });
    } catch (e) {
      if (mounted) setState(() => _message = context.l10n.errorUnknown('$e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send(AppUser target) async {
    final l = context.l10n;
    final me = ref.read(myProfileProvider).value;
    if (me == null) return;
    final result = await ref.read(friendRepoProvider).sendRequest(
          from: me.uid,
          to: target.uid,
          fromName: me.displayName,
          toName: target.displayName,
        );
    if (!mounted) return;
    setState(() {
      _message = switch (result) {
        FriendRequestResult.sent => l.requestSent,
        FriendRequestResult.accepted => l.requestAccepted,
        FriendRequestResult.alreadyFriends => l.alreadyFriends,
        FriendRequestResult.self => l.cannotAddSelf,
      };
      _results = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final blocked = ref.watch(blockedUidsProvider).value ?? const <String>{};
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.addFriend, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          TextField(
            key: const Key('friend-search'),
            controller: _query,
            autofocus: true,
            decoration: InputDecoration(
              hintText: l.searchHint,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                tooltip: l.search,
                icon: const Icon(Icons.arrow_forward),
                onPressed: _busy ? null : _search,
              ),
            ),
            onSubmitted: (_) => _search(),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 4),
            child: Text(
              l.searchPrivacyNote,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 8),
          // E-posta/telefon paylaşmadan: bağlantı ya da QR (D63).
          OutlinedButton.icon(
            key: const Key('invite-open'),
            icon: const Icon(Icons.qr_code_2_rounded),
            label: Text(l.inviteByLink),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              sheetAnimationStyle: sheetMotion(context),
              isScrollControlled: true,
              builder: (_) => const InviteSheet(),
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_message!),
            ),
          for (final u in _results ?? const <AppUser>[])
            ListTile(
              leading: UserAvatar(user: u),
              title: Text(u.displayName),
              subtitle: Text(_query.text.trim()),
              trailing: blocked.contains(u.uid)
                  ? Text(l.blockedLabel)
                  : FilledButton(
                      key: Key('send-${u.uid}'),
                      onPressed: () => _send(u),
                      child: Text(l.sendRequest),
                    ),
            ),
        ],
      ),
    );
  }
}

/// Boş liste: ne yapılacağını söyler ve iki yolu da tek dokunuşa koyar (D64).
class _NoFriends extends StatelessWidget {
  const _NoFriends();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    void open(Widget sheet) => showModalBottomSheet<void>(
          context: context,
          sheetAnimationStyle: sheetMotion(context),
          isScrollControlled: true,
          builder: (_) => sheet,
        );
    return Padding(
      key: const Key('friends-empty'),
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Column(
        children: [
          const Text('👋', style: TextStyle(fontSize: 40)),
          const SizedBox(height: 8),
          Text(
            l.noFriendsTitle,
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(l.noFriendsBody, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('friends-empty-invite'),
            onPressed: () => open(const InviteSheet()),
            icon: const Icon(Icons.qr_code_2_rounded),
            label: Text(l.inviteByLink),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            key: const Key('friends-empty-search'),
            onPressed: () => open(const AddFriendSheet()),
            icon: const Icon(Icons.search_rounded),
            label: Text(l.addByEmailOrPhone),
          ),
        ],
      ),
    );
  }
}
