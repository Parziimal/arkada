import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/places/external_maps.dart';
import '../../state/location_tracker.dart';
import '../../state/providers.dart';
import '../../widgets/time_format.dart';

/// Mağaza sayfasını açan işlev (testte sahtesi verilir).
final storeLauncherProvider =
    Provider<Future<bool> Function(Uri)>((ref) => ExternalMaps.open);

/// Android'de güncelleme adresi (config/app.storeUrl verilmemişse).
const playStoreUrl = 'https://play.google.com/store/apps/details?id=com.arkadatakip.app';

/// Bu sürüm artık desteklenmiyor (D69): `config/app.minBuild`'in altında.
///
/// Konum gönderimi durdurulur. Eski sürümün, değişmiş kurallarla ya da veri
/// biçimiyle sessizce bozuk çalışmasındansa açıkça "güncelle" demek daha iyi.
class UpdateRequiredScreen extends ConsumerStatefulWidget {
  const UpdateRequiredScreen({super.key});

  @override
  ConsumerState<UpdateRequiredScreen> createState() => _UpdateRequiredScreenState();
}

class _UpdateRequiredScreenState extends ConsumerState<UpdateRequiredScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(locationTrackerProvider.notifier).stop();
    });
  }

  Uri? _storeUri() {
    final remote = ref.read(remoteAppConfigProvider).value?.storeUrl;
    if (remote != null) return Uri.parse(remote);
    if (!kIsWeb && Platform.isAndroid) return Uri.parse(playStoreUrl);
    // iOS'ta App Store kimliği yayından sonra belli olur: config/app.storeUrl.
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = Theme.of(context).textTheme;
    ref.watch(remoteAppConfigProvider);
    final uri = _storeUri();
    return Scaffold(
      key: const Key('update-required'),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('⬆️', style: TextStyle(fontSize: 64)),
                const SizedBox(height: 16),
                Text(
                  l.updateRequiredTitle,
                  textAlign: TextAlign.center,
                  style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                Text(l.updateRequiredBody, textAlign: TextAlign.center, style: t.bodyLarge),
                if (uri != null) ...[
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    key: const Key('update-open-store'),
                    onPressed: () => ref.read(storeLauncherProvider)(uri),
                    icon: const Icon(Icons.system_update_alt),
                    label: Text(l.updateOpenStore),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
