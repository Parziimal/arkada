import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../state/providers.dart';
import '../../widgets/time_format.dart';
import '../auth/login_screen.dart' show authErrorText;
import '../auth/reauth_flow.dart';

/// Hesap silmeden önce çıkış yapmadan kimlik doğrulama (D135). Oturumdaki
/// hesabın e-postasına bağlantı ya da telefonuna SMS kodu gider; doğrulanınca
/// ekran `true` ile kapanır ve silme onayı sürer.
class ReauthScreen extends ConsumerStatefulWidget {
  const ReauthScreen({super.key});

  @override
  ConsumerState<ReauthScreen> createState() => _ReauthScreenState();
}

class _ReauthScreenState extends ConsumerState<ReauthScreen> {
  final _code = TextEditingController();
  Timer? _tick;
  bool _demoBusy = false;
  late final ReauthFlow _flow;

  @override
  void initState() {
    super.initState();
    _flow = ref.read(reauthFlowProvider.notifier);
    // Sağlayıcı build sırasında değiştirilemez: ilk kareden sonra başlat.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _flow.begin();
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && ref.read(reauthFlowProvider).sentAt != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _code.dispose();
    // Ekran kapanınca bekleyen bağlantı yok sayılır. Ağaç kurulurken
    // sağlayıcı değiştirilemez: hemen sonraya bırak.
    final flow = _flow;
    Future.microtask(flow.cancel);
    super.dispose();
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

  Future<void> _pasteLink() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    await _flow.pasteLink(data?.text);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = ref.watch(reauthFlowProvider);
    final demo = ref.watch(backendProvider).mode != BackendMode.firebase;
    ref.listen(reauthFlowProvider.select((x) => x.step), (prev, next) {
      if (next == ReauthStep.done) Navigator.of(context).pop(true);
    });
    final theme = Theme.of(context);
    return Scaffold(
      key: const Key('reauth-screen'),
      appBar: AppBar(title: Text(l.reauthTitle)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => ListView(
            padding: EdgeInsets.symmetric(
              horizontal: math.max(24, (box.maxWidth - 560) / 2),
              vertical: 24,
            ),
            children: [
              const Center(
                child: ExcludeSemantics(child: Text('🔐', style: TextStyle(fontSize: 48))),
              ),
              const SizedBox(height: 16),
              ...switch (s.step) {
                ReauthStep.idle || ReauthStep.done => const [
                    Center(child: CircularProgressIndicator()),
                  ],
                ReauthStep.start => _startStep(l, s, theme),
                ReauthStep.checkEmail => _emailStep(l, s, theme, demo),
                ReauthStep.smsCode => _codeStep(l, s, demo),
              },
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorLine(ReauthState s) => s.error == null
      ? const SizedBox.shrink()
      : Padding(
          key: const Key('reauth-error'),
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

  List<Widget> _startStep(AppLocalizations l, ReauthState s, ThemeData theme) {
    final t = s.target;
    if (t == null) {
      return [Text(l.reauthNoTarget, key: const Key('reauth-no-target'), textAlign: TextAlign.center)];
    }
    return [
      Text(
        s.isEmail ? l.reauthIntroEmail(t) : l.reauthIntroPhone(t),
        textAlign: TextAlign.center,
        style: theme.textTheme.titleMedium,
      ),
      const SizedBox(height: 24),
      _errorLine(s),
      FilledButton(
        key: const Key('reauth-send'),
        onPressed: s.busy ? null : _flow.send,
        child: _busyOr(s.busy, s.isEmail ? l.reauthSendLink : l.reauthSendCode),
      ),
    ];
  }

  Widget _resend(AppLocalizations l, ReauthState s) {
    final wait = _flow.resendWait();
    return Center(
      child: TextButton(
        key: const Key('reauth-resend'),
        onPressed: s.busy || wait > Duration.zero ? null : _flow.send,
        child: Text(
          wait > Duration.zero
              ? l.resendIn(wait.inSeconds + 1)
              : (s.isEmail ? l.resendLink : l.resendCode),
        ),
      ),
    );
  }

  List<Widget> _emailStep(AppLocalizations l, ReauthState s, ThemeData theme, bool demo) => [
        Text(
          l.reauthLinkSent(s.target ?? ''),
          key: const Key('reauth-link-sent'),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(l.reauthLinkHelp, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        _errorLine(s),
        if (s.busy) ...[
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 16),
        ],
        if (demo) ...[
          FilledButton.tonalIcon(
            key: const Key('reauth-demo-inbox'),
            onPressed: _demoBusy || s.busy ? null : _demoInbox,
            icon: const Icon(Icons.mark_email_read_outlined),
            label: Text(l.demoOpenLink),
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          key: const Key('reauth-paste-link'),
          onPressed: s.busy ? null : _pasteLink,
          icon: const Icon(Icons.content_paste),
          label: Text(l.pasteLink),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            l.pasteLinkHelp,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ),
        _resend(l, s),
      ];

  List<Widget> _codeStep(AppLocalizations l, ReauthState s, bool demo) => [
        TextField(
          key: const Key('reauth-code'),
          controller: _code,
          autofocus: true,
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
          key: const Key('reauth-confirm'),
          onPressed: s.busy ? null : () => _flow.confirmCode(_code.text),
          child: _busyOr(s.busy, l.verify),
        ),
        _resend(l, s),
        if (demo)
          TextButton.icon(
            key: const Key('reauth-demo-inbox'),
            onPressed: _demoBusy || s.busy ? null : _demoInbox,
            icon: const Icon(Icons.sms_outlined),
            label: Text(l.demoFillCode),
          ),
      ];
}
