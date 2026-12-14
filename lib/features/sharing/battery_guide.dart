import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/device/battery_optimization.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../state/providers.dart';
import '../../state/settings_controller.dart';
import '../../theme/motion.dart';

/// Ayarlar'da, arka planda paylaşımın altında (D131): Android Arkada'yı pil
/// için kısıtlıyorsa uyarı; dokununca adımlar. Sistem ayarından dönünce
/// durum yeniden okunur, kısıtlama kalktıysa satır kaybolur.
class BatteryWarningTile extends ConsumerStatefulWidget {
  const BatteryWarningTile({super.key});

  @override
  ConsumerState<BatteryWarningTile> createState() => _BatteryWarningTileState();
}

class _BatteryWarningTileState extends ConsumerState<BatteryWarningTile> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => ref.invalidate(batteryStatusProvider));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final status = ref.watch(batteryStatusProvider).value ?? BatteryStatus.none;
    if (!settings.backgroundSharing || settings.ghostMode || !status.limitsSharing) {
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      key: const Key('battery-warning'),
      leading: Icon(
        Icons.battery_alert_rounded,
        color: status.restricted ? scheme.error : null,
      ),
      title: Text(l.batteryOptTitle),
      subtitle: Text(status.restricted ? l.batteryOptRestricted : l.batteryOptDesc),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => BatteryGuideSheet.open(context, status),
    );
  }
}

/// Arka planda paylaşım kesilmesin diye adımlar: genel yol, telefonun
/// üreticisine özel yol ve "kaydırıp kapatma" notu.
class BatteryGuideSheet extends ConsumerWidget {
  const BatteryGuideSheet({super.key, required this.vendor});

  final PhoneVendor vendor;

  static Future<void> open(BuildContext context, BatteryStatus status) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        sheetAnimationStyle: sheetMotion(context),
        builder: (_) => BatteryGuideSheet(vendor: status.vendor),
      );

  static String? vendorStep(AppLocalizations l, PhoneVendor vendor) => switch (vendor) {
        PhoneVendor.xiaomi => l.batteryGuideXiaomi,
        PhoneVendor.samsung => l.batteryGuideSamsung,
        PhoneVendor.huawei => l.batteryGuideHuawei,
        PhoneVendor.oppo => l.batteryGuideOppo,
        PhoneVendor.vivo => l.batteryGuideVivo,
        PhoneVendor.other => null,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final steps = [l.batteryGuideStep, ?vendorStep(l, vendor), l.batteryGuideSwipe];
    return SafeArea(
      key: const Key('battery-guide'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text(l.batteryGuideTitle, style: text.titleLarge),
            ),
            const SizedBox(height: 8),
            Text(l.batteryGuideIntro),
            const SizedBox(height: 12),
            for (final (i, s) in steps.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(
                      child: SizedBox(
                        width: 28,
                        child: Text('${i + 1}.', style: text.titleSmall),
                      ),
                    ),
                    Expanded(child: Text(s)),
                  ],
                ),
              ),
            Text(l.batteryGuideMore, style: text.bodySmall),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('battery-open-settings'),
                icon: const Icon(Icons.settings_rounded),
                label: Text(l.batteryGuideOpen),
                onPressed: () async {
                  Navigator.of(context).pop();
                  await ref.read(batteryOptimizationProvider).openSettings();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
