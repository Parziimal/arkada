import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import '../../widgets/time_format.dart';

/// Politika metni dil başına bir kez okunur. Önceden okuma `build` içinde
/// başlıyordu: her yeniden çizimde (dil, yazı boyutu) metin kaybolup yükleme
/// göstergesi dönüyordu (D57).
final privacyTextProvider = FutureProvider.family<String, String>(
  (ref, code) => rootBundle.loadString('assets/legal/privacy_$code.md'),
);

/// Uygulamaya gömülü gizlilik politikası (assets/legal/privacy_{tr,en}.md).
/// İnternet olmadan da açılır. DECISIONS D42.
class PrivacyPolicyScreen extends ConsumerWidget {
  const PrivacyPolicyScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen()),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final code = Localizations.localeOf(context).languageCode == 'tr' ? 'tr' : 'en';
    final contact = ref.watch(configProvider).privacyContact.trim();
    return Scaffold(
      appBar: AppBar(title: Text(l.privacyPolicy)),
      body: Builder(
        builder: (context) {
          final raw = ref.watch(privacyTextProvider(code)).value;
          if (raw == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final text = raw.replaceAll(
            '{{contact}}',
            contact.isEmpty ? l.privacyContactFallback : contact,
          );
          return SelectionArea(
            child: ListView(
              key: const Key('privacy-policy-text'),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: MarkdownLite.render(context, text),
            ),
          );
        },
      ),
    );
  }
}

/// Politika metni için çok küçük bir Markdown alt kümesi: `#`, `##`, `- `,
/// paragraf ve satır içi `**kalın**`. Paket bağımlılığı eklememek için.
class MarkdownLite {
  static List<Widget> render(BuildContext context, String source) {
    final t = Theme.of(context).textTheme;
    final out = <Widget>[];
    final para = <String>[];

    void flush() {
      if (para.isEmpty) return;
      out.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text.rich(_inline(para.join(' '), t.bodyMedium)),
      ));
      para.clear();
    }

    for (final raw in source.split('\n')) {
      final line = raw.trimRight();
      if (line.startsWith('# ')) {
        flush();
        out.add(Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(line.substring(2),
              style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        ));
      } else if (line.startsWith('## ')) {
        flush();
        out.add(Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 6),
          child: Text(line.substring(3),
              style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        ));
      } else if (line.startsWith('- ')) {
        flush();
        out.add(Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('•  ', style: t.bodyMedium),
              Expanded(child: Text.rich(_inline(line.substring(2), t.bodyMedium))),
            ],
          ),
        ));
      } else if (line.isEmpty) {
        flush();
      } else {
        para.add(line);
      }
    }
    flush();
    return out;
  }

  static TextSpan _inline(String s, TextStyle? base) {
    final parts = s.split('**');
    return TextSpan(
      style: base,
      children: [
        for (var i = 0; i < parts.length; i++)
          TextSpan(
            text: parts[i],
            style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null,
          ),
      ],
    );
  }
}
