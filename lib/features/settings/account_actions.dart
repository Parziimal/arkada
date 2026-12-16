import 'dart:async';

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/auth/auth_service.dart';
import '../../data/repositories/data_export_repository.dart';
import '../../state/frequent_places.dart';
import '../../state/location_tracker.dart';
import '../../state/circles.dart';
import '../../state/day_history.dart';
import '../../state/places.dart';
import '../../state/providers.dart';
import '../../state/viewer_watch.dart';
import '../../widgets/time_format.dart';
import 'reauth_screen.dart';

/// Çıkış: takibi durdurur, son konumumu ve durumumu siler (arkadaşlar beni
/// eski bir konumda "donmuş" görmesin, DECISIONS D38, D53) ve oturumu kapatır.
Future<void> signOutAndForgetLocation(WidgetRef ref) async {
  final uid = ref.read(currentUidProvider);
  await ref.read(locationTrackerProvider.notifier).stop();
  if (uid != null) {
    try {
      // Çevrimdışıyken silme sunucu onayını sonsuza dek bekleyebilir; çıkışı
      // bekletme (yazım kuyrukta kalır, aynı hesap tekrar girince gönderilir).
      await Future.wait([
        ref.read(locationRepoProvider).clear(uid),
        ref.read(locationRepoProvider).clearApprox(uid),
        ref.read(statusRepoProvider).clear(uid),
      ]).timeout(const Duration(seconds: 3));
    } catch (_) {}
  }
  await ref.read(authServiceProvider).signOut();
}

/// "Hesabımı sil" akışı (DECISIONS D38): onay → bütün veriler → Auth hesabı.
Future<void> confirmAndDeleteAccount(BuildContext context, WidgetRef ref) async {
  final l = context.l10n;
  final auth = ref.read(authServiceProvider);
  final user = auth.currentUser;
  if (user == null) return;
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final danger = Theme.of(context).colorScheme.error;

  // Firebase hesabı silmek için yakın zamanda giriş ister. Bunu EN BAŞTA
  // soruyoruz: veriler silinip hesap silinemezse yarım kalmasın. Kimlik
  // çıkış yapmadan aynı yerde doğrulanır (D135).
  if (auth.needsRecentLoginToDelete) {
    final verify = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('reauth-needed'),
        title: Text(l.deleteAccountReauthTitle),
        content: Text(l.deleteAccountReauthBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const Key('reauth-start'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.verify),
          ),
        ],
      ),
    );
    if (verify != true || !context.mounted) return;
    final verified = await navigator.push<bool>(
      MaterialPageRoute(builder: (_) => const ReauthScreen()),
    );
    if (verified != true || auth.needsRecentLoginToDelete) return;
  }

  if (!context.mounted) return;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: Icon(Icons.warning_amber_rounded, color: danger),
      title: Text(l.deleteAccountConfirmTitle),
      content: Text(l.deleteAccountConfirmBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const Key('confirm-delete-account'),
          style: FilledButton.styleFrom(backgroundColor: danger),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(l.deleteAccountConfirmBtn),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;

  unawaited(showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(width: 16),
            Expanded(child: Text(l.deletingAccount)),
          ],
        ),
      ),
    ),
  ));

  // Hesap silinince oturum kapanır; ekran o arada kapanırsa ref artık
  // kullanılamaz. Telefondaki kayıtları silmek için gerekeni baştan al.
  final prefs = ref.read(sharedPrefsProvider);
  final accounts = ref.read(accountRepoProvider);
  String? error;
  try {
    await ref.read(locationTrackerProvider.notifier).stop();
    // Bekleyen geçmiş noktası şimdi yazılsın ki aşağıda silinsin (D115).
    ref.read(dayHistoryProvider.notifier).flush();
    await accounts.deleteAllData(user).timeout(const Duration(seconds: 60));
    await auth.deleteAccount();
    // Cihazda kalan izleyici kayıtları (arkadaş kimlikleri, D71).
    await ViewerWatch.forget(prefs, user.uid);
    // Telefonda kalan yerler (ev, iş, okul; D111).
    await MyPlaces.forget(prefs, user.uid);
    // Telefonda kalan "Bugün" geçmişi (D115).
    await DayHistoryNotifier.forget(prefs, user.uid);
    // Sohbetlerde son görülen mesaj zamanları (D122).
    await ChatSeen.forget(prefs, user.uid);
    // Telefonda kalan çemberler (D124).
    await MyCircles.forget(prefs, user.uid);
    // En sık gidilen yerlerin sayacı (D148).
    await FrequentPlaces.forget(prefs, user.uid);
  } on AuthFailure catch (e) {
    error = e.code == 'requires-recent-login'
        ? l.deleteAccountReauthBody
        : l.deleteAccountFailed(e.message ?? e.code);
  } on TimeoutException {
    error = l.deleteAccountFailed(l.noConnection);
  } catch (e) {
    error = l.deleteAccountFailed('$e');
  }

  navigator.pop(); // ilerleme penceresi
  if (error != null) {
    messenger.showSnackBar(SnackBar(content: Text(error)));
    return;
  }
  navigator.popUntil((r) => r.isFirst);
  messenger.showSnackBar(SnackBar(content: Text(l.accountDeleted)));
}

/// E-posta doğrulanmamışsa ayarlarda görünen uyarı + işlemler (D37).
class EmailVerificationTile extends ConsumerStatefulWidget {
  const EmailVerificationTile({super.key, required this.email});

  final String email;

  @override
  ConsumerState<EmailVerificationTile> createState() =>
      _EmailVerificationTileState();
}

class _EmailVerificationTileState extends ConsumerState<EmailVerificationTile> {
  bool _busy = false;
  bool _verified = false;

  Future<void> _run(Future<String> Function() action) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    String msg;
    try {
      msg = await action();
    } on AuthFailure catch (e) {
      msg = l.errorUnknown(e.message ?? e.code);
    } catch (e) {
      msg = l.errorUnknown('$e');
    }
    if (!mounted) return;
    setState(() => _busy = false);
    messenger.showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (_verified) return const SizedBox.shrink();
    return ListTile(
      key: const Key('email-not-verified'),
      leading: Icon(
        Icons.mark_email_unread_outlined,
        color: Theme.of(context).colorScheme.error,
      ),
      title: Text(l.emailNotVerified),
      subtitle: Wrap(
        spacing: 8,
        children: [
          TextButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                      await ref.read(authServiceProvider).sendEmailVerification();
                      return l.verificationSent(widget.email);
                    }),
            child: Text(l.sendVerification),
          ),
          TextButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                      final u = await ref.read(authServiceProvider).reload();
                      if (u == null || !u.emailVerified) return l.stillNotVerified;
                      await ref.read(userRepoProvider).ensureLookups(u);
                      if (mounted) setState(() => _verified = true);
                      return l.emailVerifiedNow;
                    }),
            child: Text(l.iVerified),
          ),
        ],
      ),
    );
  }
}

/// "Verilerimi indir" (D104): sunucudaki bütün verim tek bir JSON dosyasında,
/// paylaşım menüsüyle (kaydet, e-postayla gönder…). Dosya yalnız telefonda
/// oluşur; hiçbir yere kendiliğinden gönderilmez.
///
/// Dışa aktarılan dosyayı paylaşım menüsüyle açar; testte değiştirilir.
typedef ShareJsonFile = Future<void> Function(String fileName, String json);

final shareJsonFileProvider = Provider<ShareJsonFile>((ref) => _shareJson);

Future<void> exportMyData(BuildContext context, WidgetRef ref) async {
  final l = context.l10n;
  final user = ref.read(authServiceProvider).currentUser;
  if (user == null) return;
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(SnackBar(
    key: const Key('export-progress'),
    content: Text(l.exportPreparing),
  ));
  try {
    final data = await ref
        .read(dataExportRepoProvider)
        .collect(user)
        .timeout(const Duration(seconds: 30));
    final json = DataExportRepository.encode(data);
    final day = DateTime.now().toIso8601String().substring(0, 10);
    final name = 'arkada-verilerim-$day.json';
    messenger.hideCurrentSnackBar();
    await ref.read(shareJsonFileProvider)(name, json);
  } catch (_) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      key: const Key('export-failed'),
      content: Text(l.exportFailed),
    ));
  }
}

Future<void> _shareJson(String fileName, String json) => SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(utf8.encode(json), mimeType: 'application/json')],
        fileNameOverrides: [fileName],
      ),
    );

