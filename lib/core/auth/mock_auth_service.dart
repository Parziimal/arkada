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
    String password = 'demo1234',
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
    if (acc == null || acc.password != password) {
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
  Future<AuthUser> registerWithEmail(String email, String password) async {
    final key = email.trim().toLowerCase();
    if (!key.contains('@')) throw AuthFailure('invalid-credentials');
    if (_accounts.containsKey(key)) throw AuthFailure('email-in-use');
    if (!isStrongEnoughPassword(password)) throw AuthFailure('weak-password');
    final uid = 'local-${_nextId++}';
    addAccount(uid: uid, email: key, password: password);
    final u = _user(_accounts[key]!);
    _set(u);
    return u;
  }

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

  /// Demo: e-posta gönderilmez; biçim yanlışsa hata.
  @override
  Future<void> sendPasswordReset(String email) async {
    if (!email.contains('@')) throw AuthFailure('invalid-credentials');
  }

  @override
  Future<void> sendEmailVerification() async {}

  @override
  Future<AuthUser?> reload() async => _current;

  @override
  bool get needsRecentLoginToDelete => false;

  @override
  Future<void> deleteAccount() async {
    final uid = _current?.uid;
    if (uid == null) return;
    _accounts.removeWhere((_, a) => a.uid == uid);
    _set(null);
  }
}

class _Account {
  _Account({required this.uid, this.email, this.phone, required this.password});

  final String uid;
  final String? email;
  final String? phone;
  final String password;
}
