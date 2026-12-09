import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/auth_service.dart';
import '../../core/config/app_config.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../state/providers.dart';
import '../../widgets/time_format.dart';
import '../settings/language_toggle.dart';

String authErrorText(AppLocalizations l, Object e) {
  if (e is AuthFailure) {
    return switch (e.code) {
      'invalid-credentials' => l.errorInvalidCredentials,
      'email-in-use' => l.errorEmailInUse,
      'weak-password' => l.errorWeakPassword,
      'invalid-code' => l.errorInvalidCode,
      'invalid-phone' => l.errorInvalidPhone,
      _ => l.errorUnknown(e.message ?? e.code),
    };
  }
  return l.errorUnknown(e.toString());
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 2, vsync: this);
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController(text: '+90');
  final _code = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String? _error;
  PhoneVerification? _verification;

  @override
  void dispose() {
    _tabs.dispose();
    _email.dispose();
    _password.dispose();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = authErrorText(context.l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitEmail() => _run(() async {
        final auth = ref.read(authServiceProvider);
        if (_register) {
          await auth.registerWithEmail(_email.text, _password.text);
        } else {
          await auth.signInWithEmail(_email.text, _password.text);
        }
      });

  Future<void> _resetPassword() async {
    final l = context.l10n;
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = l.enterEmailFirst);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    await _run(() async {
      await ref.read(authServiceProvider).sendPasswordReset(email);
      messenger.showSnackBar(SnackBar(content: Text(l.resetSent(email))));
    });
  }

  Future<void> _sendCode() => _run(() async {
        final v = await ref
            .read(authServiceProvider)
            .startPhoneSignIn(_phone.text.replaceAll(' ', ''));
        setState(() => _verification = v);
      });

  Future<void> _verify() => _run(() async {
        await _verification!.confirm(_code.text);
      });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final backend = ref.watch(backendProvider);
    final seed = backend.seed;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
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
            const SizedBox(height: 16),
            TabBar(
              controller: _tabs,
              tabs: [Tab(text: l.tabEmail), Tab(text: l.tabPhone)],
              onTap: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 16),
            AnimatedBuilder(
              animation: _tabs,
              builder: (context, _) =>
                  _tabs.index == 0 ? _emailForm(l) : _phoneForm(l),
            ),
            if (seed != null) ...[
              const SizedBox(height: 28),
              Text(l.demoAccounts, style: Theme.of(context).textTheme.titleSmall),
              Text(
                l.demoPassword(seed.password),
                style: Theme.of(context).textTheme.bodySmall,
              ),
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
                      onPressed: _busy
                          ? null
                          : () => _run(() => ref
                              .read(authServiceProvider)
                              .signInWithEmail(u.email, seed.password)
                              .then((_) {})),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Hata, klavye açıkken de görünsün diye ana düğmenin hemen üstünde.
  Widget _errorLine() => _error == null
      ? const SizedBox.shrink()
      : Padding(
          key: const Key('login-error'),
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        );

  Widget _emailForm(AppLocalizations l) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(
              labelText: l.email,
              prefixIcon: const Icon(Icons.mail_outline),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: InputDecoration(
              labelText: l.password,
              prefixIcon: const Icon(Icons.lock_outline),
            ),
            onSubmitted: (_) => _submitEmail(),
          ),
          const SizedBox(height: 16),
          _errorLine(),
          FilledButton(
            onPressed: _busy ? null : _submitEmail,
            child: Text(_register ? l.signUp : l.signIn),
          ),
          TextButton(
            onPressed: () => setState(() => _register = !_register),
            child: Text(_register ? l.haveAccount : l.noAccount),
          ),
          if (!_register)
            TextButton(
              key: const Key('forgot-password'),
              onPressed: _busy ? null : _resetPassword,
              child: Text(l.forgotPassword),
            ),
        ],
      );

  Widget _phoneForm(AppLocalizations l) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            enabled: _verification == null,
            decoration: InputDecoration(
              labelText: l.phone,
              prefixIcon: const Icon(Icons.phone_outlined),
            ),
          ),
          const SizedBox(height: 12),
          if (_verification != null) ...[
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: l.smsCode,
                helperText: _verification!.hint,
                prefixIcon: const Icon(Icons.sms_outlined),
              ),
            ),
            const SizedBox(height: 16),
            _errorLine(),
            FilledButton(
              onPressed: _busy ? null : _verify,
              child: Text(l.verify),
            ),
          ] else ...[
            _errorLine(),
            FilledButton(
              onPressed: _busy ? null : _sendCode,
              child: Text(l.sendCode),
            ),
          ],
        ],
      );
}
