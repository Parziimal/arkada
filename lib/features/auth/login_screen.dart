import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/auth_service.dart';
import '../../core/auth/login_identifier.dart';
import '../../core/config/app_config.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../state/providers.dart';
import '../../widgets/time_format.dart';
import '../settings/language_toggle.dart';
import 'sign_in_flow.dart';

String authErrorText(AppLocalizations l, Object e) {
  if (e is AuthFailure) {
    return switch (e.code) {
      'invalid-credentials' => l.errorInvalidCredentials,
      'invalid-identifier' => l.errorInvalidIdentifier,
      'invalid-email' => l.errorInvalidEmail,
      'invalid-code' => l.errorInvalidCode,
      'code-expired' => l.errorCodeExpired,
      'invalid-phone' => l.errorInvalidPhone,
      'link-invalid' => l.errorLinkInvalid,
      'link-email-mismatch' => l.errorLinkEmailMismatch,
      'phone-unavailable' => l.errorPhoneUnavailable,
      'too-many-requests' => l.errorTooManyRequests,
      'clipboard-no-link' => l.clipboardNoLink,
      _ => l.errorUnknown(e.message ?? e.code),
    };
  }
  return l.errorUnknown(e.toString());
}

/// Şifresiz giriş (D47): telefon numarası ya da e-posta → SMS kodu ya da
/// e-postadaki giriş bağlantısı. Hesap yoksa ilk girişte oluşur.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _id = TextEditingController();
  final _code = TextEditingController();
  final _linkEmail = TextEditingController();
  Timer? _tick;
  bool _demoBusy = false;

  @override
  void initState() {
    super.initState();
    _id.text = ref.read(signInFlowProvider).target ?? '';
    // Tekrar gönderme sayacı için saniyede bir yeniden çiz.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && ref.read(signInFlowProvider).sentAt != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _id.dispose();
    _code.dispose();
    _linkEmail.dispose();
    super.dispose();
  }

  SignInFlow get _flow => ref.read(signInFlowProvider.notifier);

  Future<void> _pasteLink() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final ok = await _flow.handleLink(data?.text ?? '');
    if (!ok && mounted) _flow.showError(AuthFailure('clipboard-no-link'));
  }

  Future<void> _demoInbox() async {
    setState(() => _demoBusy = true);
    try {
      final code = await _flow.openDemoInbox();
      if (code != null && mounted) {
        _code.text = code;
        await _flow.confirmCode(code);
      }
    } finally {
      if (mounted) setState(() => _demoBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final backend = ref.watch(backendProvider);
    final seed = backend.seed;
    final s = ref.watch(signInFlowProvider);
    ref.listen(signInFlowProvider.select((x) => x.step), (prev, next) {
      if (next == SignInStep.smsCode) _code.clear();
    });
    return Scaffold(
      body: SafeArea(
        // Geniş ekranda (yatay telefon, tablet) form 560 pt'yi geçmez; kenar
        // boşluğu liste içinde kalır ki kaydırma her yerden çalışsın (D70).
        child: LayoutBuilder(
          builder: (context, box) => ListView(
          padding: EdgeInsets.symmetric(
            horizontal: math.max(24, (box.maxWidth - 560) / 2),
            vertical: 24,
          ),
          children: [
            const Align(alignment: Alignment.topRight, child: LanguageToggle()),
            const SizedBox(height: 8),
            const Center(child: Text('🗺️💕', style: TextStyle(fontSize: 56))),
            const SizedBox(height: 8),
            Center(
              child: Text(
                l.appTitle,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
            if (backend.mode != BackendMode.firebase)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Chip(label: Text(l.demoBanner(backend.mode.name))),
                ),
              ),
            const SizedBox(height: 24),
            switch (s.step) {
              SignInStep.enter => _enterStep(l, s),
              SignInStep.smsCode => _codeStep(l, s, backend.mode),
              SignInStep.checkEmail => _emailStep(l, s, backend.mode),
              SignInStep.emailForLink => _linkEmailStep(l, s),
            },
            if (seed != null && s.step == SignInStep.enter) ...[
              const SizedBox(height: 28),
              Text(l.demoAccounts, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final u in seed.users.take(5))
                    ActionChip(
                      key: Key('demo-${u.uid}'),
                      avatar: Text(u.emoji),
                      label: Text(u.name.split(' ').first),
                      onPressed: s.busy
                          ? null
                          : () => ref
                              .read(authServiceProvider)
                              .signInWithEmail(u.email, seed.password)
                              .then((_) {}, onError: _flow.showError),
                    ),
                ],
              ),
            ],
          ],
          ),
        ),
      ),
    );
  }

  /// Hata, klavye açıkken de görünsün diye ana düğmenin hemen üstünde.
  Widget _errorLine(SignInState s) => s.error == null
      ? const SizedBox.shrink()
      : Padding(
          key: const Key('login-error'),
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            authErrorText(context.l10n, s.error!),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        );

  Widget _busyOr(bool busy, String label) => busy
      ? const SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        )
      : Text(label);

  Widget _enterStep(AppLocalizations l, SignInState s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.signInIntro, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          TextField(
            key: const Key('login-id'),
            controller: _id,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            textInputAction: TextInputAction.go,
            autofillHints: const [AutofillHints.email, AutofillHints.telephoneNumber],
            decoration: InputDecoration(
              labelText: l.phoneOrEmail,
              hintText: l.phoneOrEmailHint,
              prefixIcon: const Icon(Icons.alternate_email),
            ),
            onSubmitted: (_) => _flow.submit(_id.text),
          ),
          const SizedBox(height: 16),
          _errorLine(s),
          FilledButton(
            key: const Key('login-continue'),
            onPressed: s.busy ? null : () => _flow.submit(_id.text),
            child: _busyOr(s.busy, l.continueAction),
          ),
          const SizedBox(height: 8),
          Text(
            l.newAccountNote,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      );

  Widget _resendRow(AppLocalizations l, SignInState s, {required bool phone}) {
    final wait = _flow.resendWait();
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        TextButton(
          key: const Key('resend'),
          onPressed: s.busy || wait > Duration.zero ? null : _flow.resend,
          child: Text(
            wait > Duration.zero
                ? l.resendIn(wait.inSeconds + 1)
                : (phone ? l.resendCode : l.resendLink),
          ),
        ),
        TextButton(
          key: const Key('change-target'),
          onPressed: s.busy ? null : _flow.back,
          child: Text(phone ? l.changeNumber : l.changeEmail),
        ),
      ],
    );
  }

  Widget _codeStep(AppLocalizations l, SignInState s, BackendMode mode) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.codeSentTo(formatPhone(s.target ?? '')), textAlign: TextAlign.center),
          const SizedBox(height: 16),
          TextField(
            key: const Key('sms-code'),
            controller: _code,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 6,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, letterSpacing: 8),
            decoration: InputDecoration(
              labelText: l.smsCode,
              helperText: s.verification?.hint,
              counterText: '',
            ),
            onChanged: (v) {
              if (v.length == 6) _flow.confirmCode(v);
            },
          ),
          const SizedBox(height: 16),
          _errorLine(s),
          FilledButton(
            key: const Key('verify-code'),
            onPressed: s.busy ? null : () => _flow.confirmCode(_code.text),
            child: _busyOr(s.busy, l.verify),
          ),
          _resendRow(l, s, phone: true),
          if (mode != BackendMode.firebase)
            TextButton.icon(
              key: const Key('demo-inbox'),
              onPressed: _demoBusy || s.busy ? null : _demoInbox,
              icon: const Icon(Icons.sms_outlined),
              label: Text(l.demoFillCode),
            ),
        ],
      );

  Widget _emailStep(AppLocalizations l, SignInState s, BackendMode mode) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: Text('📬', style: TextStyle(fontSize: 48))),
          const SizedBox(height: 8),
          Text(
            l.linkSentTo(s.target ?? ''),
            key: const Key('link-sent'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(l.linkInstructions, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          _errorLine(s),
          if (mode != BackendMode.firebase) ...[
            FilledButton.tonalIcon(
              key: const Key('demo-inbox'),
              onPressed: _demoBusy || s.busy ? null : _demoInbox,
              icon: const Icon(Icons.mark_email_read_outlined),
              label: Text(l.demoOpenLink),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            key: const Key('paste-link'),
            onPressed: s.busy ? null : _pasteLink,
            icon: const Icon(Icons.content_paste),
            label: Text(l.pasteLink),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              l.pasteLinkHelp,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          _resendRow(l, s, phone: false),
        ],
      );

  Widget _linkEmailStep(AppLocalizations l, SignInState s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.linkEmailQuestion, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          TextField(
            key: const Key('link-email'),
            controller: _linkEmail,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: l.email,
              prefixIcon: const Icon(Icons.mail_outline),
            ),
            onSubmitted: (_) => _flow.useEmailForLink(_linkEmail.text),
          ),
          const SizedBox(height: 16),
          _errorLine(s),
          FilledButton(
            key: const Key('link-email-continue'),
            onPressed: s.busy ? null : () => _flow.useEmailForLink(_linkEmail.text),
            child: _busyOr(s.busy, l.continueAction),
          ),
          TextButton(onPressed: _flow.reset, child: Text(l.changeEmail)),
        ],
      );
}
