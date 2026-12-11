import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/models/app_user.dart';
import '../../data/models/invite.dart';
import '../../data/repositories/friend_repository.dart';
import '../../state/providers.dart';
import '../../widgets/time_format.dart';

/// Davet bağlantım ve QR kodum (D63). E-posta ya da telefon paylaşmadan
/// arkadaş eklemenin yolu: bağlantıyı açan kişi bana istek gönderir.
class InviteSheet extends ConsumerStatefulWidget {
  const InviteSheet({super.key});

  @override
  ConsumerState<InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<InviteSheet> {
  Future<Invite>? _invite;

  @override
  void initState() {
    super.initState();
    _invite = _load();
  }

  Future<Invite> _load({bool fresh = false}) async {
    final me = await waitForMyProfile(ref);
    if (me == null) throw StateError('profil yüklenemedi');
    return ref.read(inviteRepoProvider).mine(me.uid, me.displayName, fresh: fresh);
  }

  String _validUntil(BuildContext context, DateTime t) {
    final m = MaterialLocalizations.of(context);
    return '${m.formatShortMonthDay(t)} ${TimeOfDay.fromDateTime(t).format(context)}';
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final host = ref.watch(inviteHostProvider);
    // Riverpod dinlenmeyen sağlayıcıyı duraklatır: [_load]'un beklediği profil
    // ancak burada dinlenirken gelir.
    ref.watch(myProfileProvider);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: FutureBuilder<Invite>(
          future: _invite,
          builder: (context, snap) {
            final children = <Widget>[
              Text(l.inviteTitle, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(l.inviteExplain),
              const SizedBox(height: 16),
            ];
            if (snap.hasError) {
              debugPrint('Davet bağlantısı oluşturulamadı: ${snap.error}');
              children.addAll([
                // Ham hata metni yerine ne yapılacağını söyleyen bir cümle (D66).
                Text(key: const Key('invite-error'), l.inviteLoadFailed),
                TextButton(
                  onPressed: () => setState(() {
                    _invite = _load();
                  }),
                  child: Text(l.retry),
                ),
              ]);
            } else if (!snap.hasData || snap.connectionState != ConnectionState.done) {
              // Yenilenirken eski bağlantı gösterilmez (kopyalanıp gönderilmesin).
              children.add(const Center(child: CircularProgressIndicator()));
            } else {
              final invite = snap.data!;
              final link = InviteLink.build(host, invite.code).toString();
              children.addAll([
                Center(
                  child: QrImageView(
                    key: const Key('invite-qr'),
                    data: link,
                    size: 220,
                    backgroundColor: Colors.white,
                    semanticsLabel: l.inviteQrLabel,
                  ),
                ),
                const SizedBox(height: 12),
                // Düz metin: seçilebilir metin 40 dp'lik bir uzun basma hedefi
                // oluyordu (en az 48 olmalı). Kopyalama ve paylaşma aşağıdaki
                // düğmelerle (D66).
                Text(
                  link,
                  key: const Key('invite-link-text'),
                  textAlign: TextAlign.center,
                ),
                Text(
                  l.inviteValidUntil(_validUntil(context, invite.expiresAt)),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      key: const Key('invite-copy'),
                      icon: const Icon(Icons.copy_rounded),
                      label: Text(l.inviteCopy),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: link));
                        if (!context.mounted) return;
                        ScaffoldMessenger.maybeOf(context)
                            ?.showSnackBar(SnackBar(content: Text(l.inviteCopied)));
                      },
                    ),
                    FilledButton.icon(
                      key: const Key('invite-share'),
                      icon: const Icon(Icons.share_rounded),
                      label: Text(l.inviteShare),
                      onPressed: () => SharePlus.instance.share(
                        ShareParams(text: l.inviteShareText(link)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextButton(
                  key: const Key('invite-renew'),
                  onPressed: () => setState(() {
                    _invite = _load(fresh: true);
                  }),
                  child: Text(l.inviteRenew),
                ),
                Text(
                  l.inviteRenewNote,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ]);
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            );
          },
        ),
      ),
    );
  }
}

/// Açılan davet bağlantısını işler: geçerliyse "istek gönderilsin mi?" diye
/// sorar ve onaylanırsa bağlantı sahibine arkadaşlık isteği gönderir. Bağlantı
/// kendiliğinden arkadaş yapmaz (D63).
Future<void> handleIncomingInvite(BuildContext context, WidgetRef ref, String code) async {
  final l = context.l10n;
  final messenger = ScaffoldMessenger.maybeOf(context);
  void say(String text) => messenger?.showSnackBar(SnackBar(content: Text(text)));

  final me = await waitForMyProfile(ref);
  if (me == null || !context.mounted) return;
  final invite = await ref.read(inviteRepoProvider).find(code);
  if (!context.mounted) return;
  if (invite == null) return say(l.inviteInvalid);
  if (invite.ownerUid == me.uid) return say(l.inviteOwn);
  final friends = ref.read(friendsProvider).value ?? const [];
  if (friends.any((f) => f.friendUid == invite.ownerUid)) return say(l.alreadyFriends);

  final name = invite.ownerName;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.inviteFromTitle(name)),
      content: Text(l.inviteFromBody(name)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
        FilledButton(
          key: const Key('invite-accept'),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(l.inviteSendRequest),
        ),
      ],
    ),
  );
  if (ok != true) return;
  try {
    final result = await ref.read(friendRepoProvider).sendRequest(
          from: me.uid,
          to: invite.ownerUid,
          fromName: me.displayName,
          toName: name,
        );
    say(switch (result) {
      FriendRequestResult.sent => l.requestSent,
      FriendRequestResult.accepted => l.requestAccepted,
      FriendRequestResult.alreadyFriends => l.alreadyFriends,
      FriendRequestResult.self => l.inviteOwn,
    });
  } on FirebaseException {
    // Ör. sahibi beni engellemiş: kurallar isteği reddeder (D43).
    say(l.inviteFailed);
  }
}

/// Profilim; oturum ya da profil henüz yüklenmediyse gelene kadar bekler.
/// Uygulama bir davet bağlantısıyla soğuk açıldığında ilk değer boş olabiliyor;
/// önceden davet sessizce yok sayılıyordu (D66). [timeout] dolarsa `null`.
Future<AppUser?> waitForMyProfile(
  WidgetRef ref, {
  Duration timeout = const Duration(seconds: 10),
}) {
  final now = ref.read(myProfileProvider).value;
  if (now != null) return Future.value(now);
  final done = Completer<AppUser?>();
  final sub = ref.listenManual(myProfileProvider, (_, next) {
    final me = next.value;
    if (me != null && !done.isCompleted) done.complete(me);
  }, fireImmediately: true);
  return done.future
      .timeout(timeout, onTimeout: () => null)
      .whenComplete(sub.close);
}
