import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import '../../widgets/time_format.dart';

/// Yasal metinler (uygulamaya gömülü, internet olmadan da açılır).
enum LegalDoc {
  /// Gizlilik politikası ve aydınlatma metni (D42).
  privacy,

  /// Kullanım koşulları (D68).
  terms,
}

/// Metin belge ve dil başına bir kez okunur. Önceden okuma `build` içinde
/// başlıyordu: her yeniden çizimde (dil, yazı boyutu) metin kaybolup yükleme
/// göstergesi dönüyordu (D57).
final legalTextProvider = FutureProvider.family<String, (LegalDoc, String)>(
  (ref, k) => rootBundle.loadString('assets/legal/${k.$1.name}_${k.$2}.md'),
);

/// Uygulamaya gömülü gizlilik politikası (assets/legal/privacy_{tr,en}.md).
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen()),
      );

  @override
  Widget build(BuildContext context) => const LegalTextScreen(doc: LegalDoc.privacy);
}

/// Uygulamaya gömülü kullanım koşulları (assets/legal/terms_{tr,en}.md).
class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const TermsScreen()),
      );

  @override
  Widget build(BuildContext context) => const LegalTextScreen(doc: LegalDoc.terms);
}

class LegalTextScreen extends ConsumerWidget {
  const LegalTextScreen({super.key, required this.doc});

  final LegalDoc doc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final code = Localizations.localeOf(context).languageCode == 'tr' ? 'tr' : 'en';
    final contact = ref.watch(configProvider).privacyContact.trim();
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (doc) {
          LegalDoc.privacy => l.privacyPolicy,
          LegalDoc.terms => l.termsOfUse,
        }),
      ),
      body: Builder(
        builder: (context) {
          final raw = ref.watch(legalTextProvider((doc, code))).value;
          if (raw == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final text = raw.replaceAll(
            '{{contact}}',
            contact.isEmpty ? l.privacyContactFallback : contact,
          );
          return SelectionArea(
            child: ListView(
              key: Key(switch (doc) {
                LegalDoc.privacy => 'privacy-policy-text',
                LegalDoc.terms => 'terms-text',
              }),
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
