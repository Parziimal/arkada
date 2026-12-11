import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/settings_controller.dart';

/// TR / EN anahtarı.
class LanguageToggle extends ConsumerWidget {
  const LanguageToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = ref.watch(settingsProvider.select((s) => s.localeCode));
    return SegmentedButton<String>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: 'tr', label: Text('TR')),
        ButtonSegment(value: 'en', label: Text('EN')),
      ],
      selected: {code},
      onSelectionChanged: (s) =>
          ref.read(settingsProvider.notifier).setLocale(s.first),
    );
  }
}
