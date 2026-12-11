import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/location_tracker.dart';
import '../../state/providers.dart';
import '../../state/settings_controller.dart';
import '../../widgets/time_format.dart';
import '../settings/account_actions.dart';
import 'privacy_policy_screen.dart';

/// Girişten sonra, profil ve konum izninden ÖNCE gösterilen açık rıza ekranı
/// (KVKK md. 5 ve 9, GDPR md. 7). Ne paylaşıldığını, kimin gördüğünü ve
/// verinin yurt dışında saklandığını anlatır; 13+ beyanı ve açık rıza ister.
/// Onay `users/{uid}/private/consent` belgesine yazılır. DECISIONS D42.
class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key});

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  bool _age = false;
  bool _accept = false;
  bool _terms = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Metin değiştiği için yeniden onay istenen eski bir kullanıcıysa, onay
    // gelene kadar konum gönderme.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(locationTrackerProvider.notifier).stop();
    });
  }

  Future<void> _continue() async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(consentRepoProvider).accept(
            uid,
            locale: ref.read(settingsProvider).localeCode,
          );
      // AuthGate rıza akışını dinliyor; kendiliğinden sonraki ekrana geçer.
    } catch (e) {
      if (mounted) setState(() => _error = context.l10n.errorUnknown('$e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = Theme.of(context).textTheme;
    Widget point(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 14),
              Expanded(child: Text(text, style: t.bodyMedium)),
            ],
          ),
        );

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Center(
                        child: Text('🤝', style: TextStyle(fontSize: 48)),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l.consentTitle,
                        style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Text(l.consentIntro, style: t.bodyLarge),
                      const SizedBox(height: 20),
                      point(Icons.place_outlined, l.consentLocation),
                      point(Icons.people_outline, l.consentWho),
                      point(Icons.cloud_outlined, l.consentAbroad),
                      point(Icons.delete_outline, l.consentDelete),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: const Key('consent-policy'),
                          onPressed: () => PrivacyPolicyScreen.open(context),
                          icon: const Icon(Icons.description_outlined),
                          label: Text(l.readPrivacyPolicy),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: const Key('consent-terms-link'),
                          onPressed: () => TermsScreen.open(context),
                          icon: const Icon(Icons.gavel_outlined),
                          label: Text(l.readTerms),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Material(
                elevation: 6,
                color: Theme.of(context).colorScheme.surface,
                // Büyük yazıda (%200) panel ekrana sığmıyordu: en çok ekranın
                // %60'ı, gerekirse kendi içinde kayar (D57).
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: box.maxHeight * 0.6),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CheckboxListTile(
                          key: const Key('consent-age'),
                          value: _age,
                          onChanged: _busy ? null : (v) => setState(() => _age = v ?? false),
                          controlAffinity: ListTileControlAffinity.leading,
                          dense: true,
                          title: Text(l.consentAge),
                        ),
                        CheckboxListTile(
                          key: const Key('consent-accept'),
                          value: _accept,
                          onChanged:
                              _busy ? null : (v) => setState(() => _accept = v ?? false),
                          controlAffinity: ListTileControlAffinity.leading,
                          dense: true,
                          title: Text(l.consentAccept),
                        ),
                        // Kullanım koşulları ayrı bir kutu: açık rıza (KVKK)
                        // sözleşme kabulüyle tek kutuda birleştirilmez (D68).
                        CheckboxListTile(
                          key: const Key('consent-terms'),
                          value: _terms,
                          onChanged:
                              _busy ? null : (v) => setState(() => _terms = v ?? false),
                          controlAffinity: ListTileControlAffinity.leading,
                          dense: true,
                          title: Text(l.consentTerms),
                        ),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            child: Text(
                              _error!,
                              style: TextStyle(color: Theme.of(context).colorScheme.error),
                            ),
                          ),
                        const SizedBox(height: 4),
                        FilledButton(
                          key: const Key('consent-continue'),
                          onPressed: _age && _accept && _terms && !_busy ? _continue : null,
                          child: Text(l.consentContinue),
                        ),
                        TextButton(
                          key: const Key('consent-decline'),
                          onPressed: _busy ? null : () => signOutAndForgetLocation(ref),
                          child: Text(l.consentDecline),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
