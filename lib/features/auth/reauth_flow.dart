import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/auth_service.dart';
import '../../state/providers.dart';
import 'sign_in_flow.dart';

/// Hesap silmeden önce çıkış yapmadan yeniden doğrulama (D135).
enum ReauthStep {
  /// Kapalı: gelen giriş bağlantıları yok sayılır.
  idle,

  /// Ekran açık, kod/bağlantı henüz gönderilmedi.
  start,

  /// E-postadaki bağlantı bekleniyor.
  checkEmail,

  /// SMS kodu bekleniyor.
  smsCode,

  /// Kimlik tazelendi; silmeye devam edilebilir.
  done,
}

class ReauthState {
  const ReauthState({
    this.step = ReauthStep.idle,
    this.target,
    this.verification,
    this.sentAt,
    this.busy = false,
    this.error,
  });

  final ReauthStep step;

  /// Oturumdaki hesabın e-postası ya da telefonu (kullanıcı değiştiremez).
  final String? target;
  final PhoneVerification? verification;
  final DateTime? sentAt;
  final bool busy;
  final Object? error;

  bool get isEmail => target?.contains('@') ?? false;

  ReauthState copyWith({
    ReauthStep? step,
    PhoneVerification? verification,
    DateTime? sentAt,
    bool? busy,
    Object? error,
    bool clearError = false,
  }) =>
      ReauthState(
        step: step ?? this.step,
        target: target,
        verification: verification ?? this.verification,
        sentAt: sentAt ?? this.sentAt,
        busy: busy ?? this.busy,
        error: clearError ? null : (error ?? this.error),
      );
}

class ReauthFlow extends Notifier<ReauthState> {
  @override
  ReauthState build() => const ReauthState();

  AuthService get _auth => ref.read(authServiceProvider);

  /// Testler için sabitlenebilir saat.
  DateTime Function() clock = DateTime.now;

  /// Ekran açılınca: hedef oturumdaki hesaptan alınır (e-posta öncelikli;
  /// Spark planında SMS gönderilemez, D47).
  void begin() {
    final u = _auth.currentUser;
    final target = (u?.email?.isNotEmpty ?? false) ? u!.email : u?.phone;
    state = ReauthState(step: ReauthStep.start, target: target);
  }

  /// Ekran kapanınca: bekleyen bağlantı artık yok sayılır.
  void cancel() {
    // Ekran, uygulama kapanırken (sağlayıcı kapsamı da giderken) kapanabilir.
    if (ref.mounted) state = const ReauthState();
  }

  Duration resendWait() {
    final sent = state.sentAt;
    if (sent == null) return Duration.zero;
    final left = resendCooldown - clock().difference(sent);
    return left.isNegative ? Duration.zero : left;
  }

  Future<void> send() async {
    final t = state.target;
    if (t == null || state.busy || resendWait() > Duration.zero) return;
    if (state.step == ReauthStep.idle || state.step == ReauthStep.done) return;
    state = state.copyWith(busy: true, clearError: true);
    try {
      if (state.isEmail) {
        await _auth.sendSignInLink(t);
        if (!ref.mounted) return;
        state = state.copyWith(
          step: ReauthStep.checkEmail,
          sentAt: clock(),
          busy: false,
        );
      } else {
        final v = await _auth.startPhoneReauth(t, onAutoVerified: _finish);
        if (!ref.mounted) return;
        if (state.step == ReauthStep.done || state.step == ReauthStep.idle) return;
        state = state.copyWith(
          step: ReauthStep.smsCode,
          verification: v,
          sentAt: clock(),
          busy: false,
        );
      }
    } catch (e) {
      if (ref.mounted) state = state.copyWith(busy: false, error: e);
    }
  }

  void _finish() {
    if (!ref.mounted || state.step == ReauthStep.idle) return;
    state = ReauthState(step: ReauthStep.done, target: state.target);
  }

  Future<void> confirmCode(String code) async {
    final v = state.verification;
    if (v == null || state.busy || state.step != ReauthStep.smsCode) return;
    state = state.copyWith(busy: true, clearError: true);
    try {
      await v.confirm(code.trim());
      _finish();
    } catch (e) {
      if (ref.mounted) state = state.copyWith(busy: false, error: e);
    }
  }

  /// Uygulamaya gelen giriş bağlantısı (oturum açıkken). Yeniden doğrulama
  /// beklenmiyorsa false: bağlantı yok sayılır, oturum değişmez.
  Future<bool> handleLink(String link) async {
    final t = state.target;
    if (state.step != ReauthStep.checkEmail || t == null || state.busy) return false;
    state = state.copyWith(busy: true, clearError: true);
    try {
      await _auth.reauthenticateWithLink(t, link);
      _finish();
    } catch (e) {
      if (ref.mounted) state = state.copyWith(busy: false, error: e);
    }
    return true;
  }

  /// Panodaki bağlantı (e-postayı başka cihazda açanlar için).
  Future<void> pasteLink(String? raw) async {
    final link = signInLinkIn(_auth, raw ?? '');
    if (link == null) {
      state = state.copyWith(error: AuthFailure('clipboard-no-link'));
      return;
    }
    await handleLink(link);
  }

  /// Demo/emulator "gelen kutusu": e-postada bağlantıyı açar; telefonda
  /// kodu döndürür (ekran alana yazıp doğrular).
  Future<String?> openDemoInbox() async {
    final t = state.target;
    if (t == null) return null;
    final v = await _auth.demoInbox(t);
    if (v == null || !ref.mounted) return null;
    if (state.isEmail) {
      await handleLink(v);
      return null;
    }
    return v;
  }
}

final reauthFlowProvider =
    NotifierProvider<ReauthFlow, ReauthState>(ReauthFlow.new);
