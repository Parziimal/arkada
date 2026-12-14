import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/auth_service.dart';
import '../../core/auth/login_identifier.dart';
import '../../data/models/invite.dart';
import '../../state/providers.dart';
import 'reauth_flow.dart';

/// Şifresiz giriş akışı (D47): tek alan → telefona SMS kodu ya da e-postaya
/// giriş bağlantısı.
enum SignInStep {
  /// Telefon/e-posta yazılıyor.
  enter,

  /// SMS kodu bekleniyor.
  smsCode,

  /// E-postadaki bağlantıya dokunulması bekleniyor.
  checkEmail,

  /// Bağlantı geldi ama hangi adrese gönderildiği bu cihazda bilinmiyor
  /// (ör. başka telefonda istendi): e-posta sorulur.
  emailForLink,
}

class SignInState {
  const SignInState({
    this.step = SignInStep.enter,
    this.target,
    this.verification,
    this.busy = false,
    this.error,
    this.sentAt,
    this.pendingLink,
  });

  final SignInStep step;

  /// Kodun/bağlantının gönderildiği yer: E.164 telefon ya da e-posta.
  final String? target;
  final PhoneVerification? verification;
  final bool busy;
  final Object? error;

  /// Son gönderim zamanı (tekrar gönderme bekleme süresi için).
  final DateTime? sentAt;

  /// E-postası sorulan giriş bağlantısı ([SignInStep.emailForLink]).
  final String? pendingLink;

  SignInState copyWith({
    SignInStep? step,
    String? target,
    PhoneVerification? verification,
    bool? busy,
    Object? error,
    bool clearError = false,
    DateTime? sentAt,
    String? pendingLink,
  }) =>
      SignInState(
        step: step ?? this.step,
        target: target ?? this.target,
        verification: verification ?? this.verification,
        busy: busy ?? this.busy,
        error: clearError ? null : (error ?? this.error),
        sentAt: sentAt ?? this.sentAt,
        pendingLink: pendingLink ?? this.pendingLink,
      );
}

/// Aynı adrese/numaraya yeniden gönderim için bekleme (SMS maliyeti ve kötüye
/// kullanım; Firebase'in kendi sınırları da var).
const resendCooldown = Duration(seconds: 60);

/// Bağlantı istendiği cihazda e-postayı hatırlarız: bağlantıya dokununca
/// uygulama kapalıyken açılsa da adres yeniden sorulmaz. Girişten sonra silinir.
const _kPendingEmail = 'signInEmail';

class SignInFlow extends Notifier<SignInState> {
  @override
  SignInState build() => const SignInState();

  AuthService get _auth => ref.read(authServiceProvider);

  /// Testler ve "Devam" düğmesi için: [now] sabitlenebilir.
  DateTime Function() clock = DateTime.now;

  Duration resendWait() {
    final sent = state.sentAt;
    if (sent == null) return Duration.zero;
    final left = resendCooldown - clock().difference(sent);
    return left.isNegative ? Duration.zero : left;
  }

  Future<void> submit(String input) async {
    if (state.busy) return;
    final id = LoginIdentifier.parse(input);
    if (id == null) {
      state = state.copyWith(error: AuthFailure('invalid-identifier'));
      return;
    }
    await _send(id);
  }

  Future<void> _send(LoginIdentifier id) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      switch (id) {
        case PhoneIdentifier(:final e164):
          final v = await _auth.startPhoneSignIn(
            e164,
            onAutoVerified: (_) => reset(),
          );
          state = SignInState(
            step: SignInStep.smsCode,
            target: e164,
            verification: v,
            sentAt: clock(),
          );
        case EmailIdentifier(:final email):
          await _auth.sendSignInLink(email);
          await ref.read(sharedPrefsProvider).setString(_kPendingEmail, email);
          state = SignInState(
            step: SignInStep.checkEmail,
            target: email,
            sentAt: clock(),
          );
      }
    } catch (e) {
      state = state.copyWith(busy: false, error: e);
    }
  }

  Future<void> resend() async {
    final t = state.target;
    if (t == null || state.busy || resendWait() > Duration.zero) return;
    final id = LoginIdentifier.parse(t);
    if (id != null) await _send(id);
  }

  Future<void> confirmCode(String code) async {
    final v = state.verification;
    if (v == null || state.busy) return;
    state = state.copyWith(busy: true, clearError: true);
    try {
      await v.confirm(code.trim());
      reset();
    } catch (e) {
      state = state.copyWith(busy: false, error: e);
    }
  }

  /// Numarayı/e-postayı değiştir: başa dön (yazılan değer ekranda kalır).
  void back() => state = SignInState(target: state.target);

  void reset() => state = const SignInState();

  /// Ekranın kendi yakaladığı hatayı göster (demo çipi, pano).
  void showError(Object e) => state = state.copyWith(busy: false, error: e);

  /// Uygulamaya gelen bir bağlantı (e-postadaki bağlantıya dokunuldu ya da
  /// kullanıcı kopyalayıp yapıştırdı). Giriş bağlantısı değilse false.
  Future<bool> handleLink(String raw) async {
    final link = signInLinkIn(_auth, raw);
    if (link == null) return false;
    if (_auth.currentUser != null) {
      // Zaten girilmiş. Hesap silmeden önce yeniden doğrulama bekleniyorsa
      // bağlantı onun içindir (D135); değilse yok sayılır.
      await ref.read(reauthFlowProvider.notifier).handleLink(link);
      return true;
    }
    final prefs = ref.read(sharedPrefsProvider);
    final email = prefs.getString(_kPendingEmail) ??
        (state.step == SignInStep.checkEmail ? state.target : null);
    if (email == null) {
      state = SignInState(step: SignInStep.emailForLink, pendingLink: link);
      return true;
    }
    await _completeLink(email, link);
    return true;
  }

  /// [SignInStep.emailForLink]: kullanıcı adresi yazdı.
  Future<void> useEmailForLink(String input) async {
    final link = state.pendingLink;
    if (link == null) return;
    final id = LoginIdentifier.parse(input);
    if (id is! EmailIdentifier) {
      state = state.copyWith(error: AuthFailure('invalid-email'));
      return;
    }
    await _completeLink(id.email, link);
  }

  Future<void> _completeLink(String email, String link) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      await _auth.signInWithLink(email, link);
      await ref.read(sharedPrefsProvider).remove(_kPendingEmail);
      reset();
    } catch (e) {
      state = state.copyWith(busy: false, error: e);
    }
  }

  /// Demo/emulator "gelen kutusu": e-postada bağlantıyı açar; telefonda
  /// kodu döndürür (ekran alana yazıp doğrular).
  Future<String?> openDemoInbox() async {
    final t = state.target;
    if (t == null) return null;
    final v = await _auth.demoInbox(t);
    if (v == null) return null;
    if (t.contains('@')) {
      await handleLink(v);
      return null;
    }
    return v;
  }

}

/// Bağlantı ya da içine sarılmış hali (`…/__/auth/links?link=<asıl>`).
/// Giriş bağlantısı değilse null.
String? signInLinkIn(AuthService auth, String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;
  if (auth.isSignInLink(s)) return s;
  final uri = Uri.tryParse(s);
  if (uri == null) return null;
  for (final k in const ['link', 'deep_link_id']) {
    final inner = uri.queryParameters[k];
    if (inner != null && auth.isSignInLink(inner)) return inner;
  }
  return null;
}

final signInFlowProvider =
    NotifierProvider<SignInFlow, SignInState>(SignInFlow.new);

/// Uygulamayı açan/uygulamaya gelen bağlantılar (testlerde sahtesi).
abstract class LinkSource {
  Future<Uri?> initial();
  Stream<Uri> get links;
}

class AppLinksSource implements LinkSource {
  final _links = AppLinks();

  @override
  Future<Uri?> initial() async {
    try {
      return await _links.getInitialLink();
    } catch (_) {
      return null;
    }
  }

  @override
  Stream<Uri> get links => _links.uriLinkStream.handleError((Object _) {});
}

final linkSourceProvider = Provider<LinkSource>((ref) => AppLinksSource());

/// Gelen bağlantıları giriş akışına iletir. AuthGate dinler (uygulama
/// açıkken bir kez kurulur).
final incomingLinkHandlerProvider = Provider<void>((ref) {
  final source = ref.watch(linkSourceProvider);
  void handle(Uri u) {
    // Arkadaşlık daveti (D63): ana ekran giriş/rıza bitince işler.
    final invite = InviteLink.codeFrom(u);
    if (invite != null) {
      ref.read(pendingInviteProvider.notifier).open(invite);
      return;
    }
    unawaited(ref.read(signInFlowProvider.notifier).handleLink(u.toString()));
  }
  final sub = source.links.listen(handle);
  ref.onDispose(sub.cancel);
  unawaited(source.initial().then((u) {
    if (u != null) handle(u);
  }));
});
