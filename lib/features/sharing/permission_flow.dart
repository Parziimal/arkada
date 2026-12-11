import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/location/location_source.dart';
import '../../state/location_tracker.dart';
import '../../state/providers.dart';
import '../../state/settings_controller.dart';
import '../../widgets/time_format.dart';

/// Konum izinlerini platform kurallarına uygun şekilde, her adımda NEDENİNİ
/// açıklayarak ister:
/// 1) Açıklama → "Uygulama kullanılırken" izni.
/// 2) (Kullanıcı arka plan paylaşımını istiyorsa) ayrı açıklama → "Her zaman".
///    Android 11+ bunu sistem ayarları sayfasında yaptırır.
Future<void> runPermissionFlow(BuildContext context, WidgetRef ref) async {
  final source = ref.read(locationSourceProvider);
  final settings = ref.read(settingsProvider);
  var access = await source.checkAccess();
  if (!context.mounted) return;

  if (access == LocationAccess.denied) {
    final ok = await _explain(
      context,
      icon: '📍',
      title: context.l10n.permTitle,
      body: context.l10n.permBody,
    );
    if (!ok || !context.mounted) return;
    access = await source.requestAccess();
  }

  if (access == LocationAccess.whileInUse &&
      settings.backgroundSharing &&
      !settings.ghostMode &&
      !settings.onboardingDone &&
      context.mounted) {
    final ok = await _explain(
      context,
      icon: '🌙',
      title: context.l10n.permBackgroundTitle,
      body: context.l10n.permBackgroundBody,
    );
    if (ok) {
      access = await source.requestAccess(background: true);
    } else {
      ref.read(settingsProvider.notifier).setBackgroundSharing(false);
    }
  }
  // Android 13+: arka planda paylaşırken çıkan kalıcı bildirim görünsün diye
  // (açıklaması yukarıdaki "Her zaman" diyaloğunda). Sadece ilk kurulumda.
  final now = ref.read(settingsProvider);
  if (!now.onboardingDone &&
      now.backgroundSharing &&
      !now.ghostMode &&
      (access == LocationAccess.whileInUse || access == LocationAccess.always)) {
    await ref.read(notificationPermissionProvider)();
  }
  ref.read(settingsProvider.notifier).setOnboardingDone();
  await ref.read(locationTrackerProvider.notifier).refreshAccess();

  if ((access == LocationAccess.deniedForever ||
          access == LocationAccess.serviceDisabled) &&
      context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
        access == LocationAccess.serviceDisabled
            ? context.l10n.permServiceOff
            : context.l10n.permNeeded,
      ),
      action: SnackBarAction(
        // Kısa etiket: %200 yazıda "Ayarları aç" bildirime sığmıyordu (D64).
        label: context.l10n.settingsAction,
        onPressed: access == LocationAccess.serviceDisabled
            ? source.openLocationSettings
            : source.openSettings,
      ),
    ));
  }
}

Future<bool> _explain(
  BuildContext context, {
  required String icon,
  required String title,
  required String body,
}) async {
  final l = context.l10n;
  final r = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      icon: Text(icon, style: const TextStyle(fontSize: 40)),
      title: Text(title, textAlign: TextAlign.center),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l.notNow),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(l.allow),
        ),
      ],
    ),
  );
  return r ?? false;
}

String accessLabel(BuildContext context, LocationAccess? a) {
  final l = context.l10n;
  return switch (a) {
    LocationAccess.always => l.permAlways,
    LocationAccess.whileInUse => l.permWhileInUse,
    LocationAccess.serviceDisabled => l.permServiceOff,
    _ => l.permDenied,
  };
}
