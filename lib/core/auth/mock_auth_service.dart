import 'dart:async';

import 'auth_service.dart';

/// Uygulama içi demo kimlik doğrulaması. Hesaplar bellekte tutulur.
/// Telefon girişinde SMS kodu her zaman [demoSmsCode].
class MockAuthService implements AuthService {
  MockAuthService();

  static const demoSmsCode = '123456';

  final _accounts = <String, _Account>{}; // anahtar: email veya telefon
  final _controller = StreamController<AuthUser?>.broadcast();
  AuthUser? _current;
  var _nextId = 1;

  /// Seed kullanıcılarını ekler.
  void addAccount({
    required String uid,
    String? email,
    String? phone,
    String? password,
  }) {
    final acc = _Account(uid: uid, email: email, phone: phone, password: password);
    if (email != null) _accounts[email.toLowerCase()] = acc;
    if (phone != null) _accounts[phone] = acc;
  }

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield _current;
    yield* _controller.stream;
  }

  @override
  AuthUser? get currentUser => _current;

  void _set(AuthUser? u) {
    _current = u;
    _controller.add(u);
  }

  @override
  Future<AuthUser> signInWithEmail(String email, String password) async {
    final acc = _accounts[email.trim().toLowerCase()];
    if (acc == null || acc.password == null || acc.password != password) {
      throw AuthFailure('invalid-credentials');
    }
    final u = _user(acc);
    _set(u);
    return u;
  }

  /// Demo hesaplarında e-posta doğrulanmış sayılır.
  AuthUser _user(_Account acc, {String? phone}) => AuthUser(
        uid: acc.uid,
        email: acc.email,
        phone: phone ?? acc.phone,
        emailVerified: acc.email != null,
      );

  @override
  Future<PhoneVerification> startPhoneSignIn(
    String phone, {
    void Function(AuthUser user)? onAutoVerified,
  }) async {
    if (phone.replaceAll(RegExp(r'\D'), '').length < 10) {
      throw AuthFailure('invalid-phone');
    }
    return PhoneVerification(
      (code) async {
        if (code.trim() != demoSmsCode) throw AuthFailure('invalid-code');
        var acc = _accounts[phone];
        if (acc == null) {
          addAccount(uid: 'local-${_nextId++}', phone: phone);
          acc = _accounts[phone]!;
        }
        final u = _user(acc, phone: phone);
        _set(u);
        return u;
      },
      hint: 'Demo: kod $demoSmsCode',
    );
  }

  @override
  Future<void> signOut() async => _set(null);

  /// Demo: e-posta gönderilmez; bağlantı bellekte durur ve [demoInbox] ile
  /// "açılır". Her bağlantı tek kullanımlık.
  final _links = <String, String>{}; // bağlantı → e-posta
  static const linkPrefix = 'https://arkada.demo/giris';

  @override
  Future<void> sendSignInLink(String email) async {
    final key = email.trim().toLowerCase();
    if (!key.contains('@')) throw AuthFailure('invalid-email');
    final link = '$linkPrefix?mode=signIn&oobCode=demo${_nextLink++}';
    _links[link] = key;
  }

  var _nextLink = 1;

  @override
  bool isSignInLink(String link) => _links.containsKey(link) || link.startsWith(linkPrefix);

  @override
  Future<AuthUser> signInWithLink(String email, String link) async {
    final sentTo = _links[link];
    if (sentTo == null) throw AuthFailure('link-invalid');
    if (sentTo != email.trim().toLowerCase()) throw AuthFailure('link-email-mismatch');
    _links.remove(link);
    var acc = _accounts[sentTo];
    if (acc == null) {
      addAccount(uid: 'local-${_nextId++}', email: sentTo);
      acc = _accounts[sentTo]!;
    }
    final u = _user(acc);
    _set(u);
    return u;
  }

  @override
  Future<String?> demoInbox(String emailOrPhone) async {
    if (!emailOrPhone.contains('@')) return demoSmsCode;
    final key = emailOrPhone.trim().toLowerCase();
    String? last;
    _links.forEach((link, to) {
      if (to == key) last = link;
    });
    return last;
  }

  @override
  Future<void> sendEmailVerification() async {}

  @override
  Future<AuthUser?> reload() async => _current;

  /// Demo hesabı yakın zamanda giriş istemez; testler yeniden doğrulama
  /// akışını (D135) denemek için açar.
  bool requireRecentLogin = false;

  @override
  bool get needsRecentLoginToDelete => requireRecentLogin;

  @override
  Future<void> reauthenticateWithLink(String email, String link) async {
    final me = _current;
    if (me == null) throw AuthFailure('unknown', 'no user');
    final sentTo = _links[link];
    if (sentTo == null) throw AuthFailure('link-invalid');
    if (sentTo != email.trim().toLowerCase() ||
        me.email?.toLowerCase() != sentTo) {
      throw AuthFailure('link-email-mismatch');
    }
    _links.remove(link);
    requireRecentLogin = false;
  }

  @override
  Future<PhoneVerification> startPhoneReauth(
    String phone, {
    void Function()? onAutoVerified,
  }) async {
    final me = _current;
    if (me == null || me.phone != phone) throw AuthFailure('invalid-phone');
    return PhoneVerification(
      (code) async {
        if (code.trim() != demoSmsCode) throw AuthFailure('invalid-code');
        requireRecentLogin = false;
        return me;
      },
      hint: 'Demo: kod $demoSmsCode',
    );
  }

  @override
  Future<void> deleteAccount() async {
    final uid = _current?.uid;
    if (uid == null) return;
    _accounts.removeWhere((_, a) => a.uid == uid);
    _set(null);
  }
}

class _Account {
  _Account({required this.uid, this.email, this.phone, this.password});

  final String uid;
  final String? email;
  final String? phone;
  /// Yalnız tohum (demo) hesaplarında; gerçek kullanıcıların şifresi yok.
  final String? password;
}
