import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import 'auth_service.dart';

class FirebaseAuthService implements AuthService {
  FirebaseAuthService(this._auth, {this.isEmulator = false});

  final FirebaseAuth _auth;
  final bool isEmulator;

  AuthUser? _map(User? u) => u == null
      ? null
      : AuthUser(
          uid: u.uid,
          email: u.email,
          phone: u.phoneNumber,
          emailVerified: u.emailVerified,
        );

  /// `userChanges`: giriş/çıkışa ek olarak jeton yenilenince de yayınlar.
  /// Böylece "Doğruladım" sonrası (jeton zorla yenilenir) e-postanın
  /// doğrulandığı uygulamanın her yerine yansır (D37).
  @override
  Stream<AuthUser?> authStateChanges() => _auth.userChanges().map(_map);

  @override
  AuthUser? get currentUser => _map(_auth.currentUser);

  @override
  Future<AuthUser> signInWithEmail(String email, String password) async {
    try {
      final c = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return _map(c.user)!;
    } on FirebaseAuthException catch (e) {
      throw _convert(e);
    }
  }

  @override
  Future<AuthUser> registerWithEmail(String email, String password) async {
    if (!isStrongEnoughPassword(password)) throw AuthFailure('weak-password');
    try {
      final c = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      // Doğrulanana kadar arkadaşlar bu e-postayla bulamaz (D37).
      unawaited(c.user?.sendEmailVerification().catchError((Object _) {}));
      return _map(c.user)!;
    } on FirebaseAuthException catch (e) {
      throw _convert(e);
    }
  }

  @override
  Future<PhoneVerification> startPhoneSignIn(
    String phone, {
    void Function(AuthUser user)? onAutoVerified,
  }) {
    final completer = Completer<PhoneVerification>();
    _auth.verifyPhoneNumber(
      phoneNumber: phone,
      verificationCompleted: (credential) async {
        final c = await _auth.signInWithCredential(credential);
        final u = _map(c.user);
        if (u != null) onAutoVerified?.call(u);
      },
      verificationFailed: (e) {
        if (!completer.isCompleted) completer.completeError(_convert(e));
      },
      codeSent: (verificationId, _) {
        if (completer.isCompleted) return;
        completer.complete(PhoneVerification(
          (code) async {
            try {
              final c = await _auth.signInWithCredential(
                PhoneAuthProvider.credential(
                  verificationId: verificationId,
                  smsCode: code.trim(),
                ),
              );
              return _map(c.user)!;
            } on FirebaseAuthException catch (e) {
              throw _convert(e);
            }
          },
          hint: isEmulator
              ? 'Emulator: kod Emulator UI > Authentication sayfasında / terminal logunda'
              : null,
        ));
      },
      codeAutoRetrievalTimeout: (_) {},
    );
    return completer.future;
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      // Hesap yok bilgisini sızdırma (e-posta numaralandırma koruması).
      if (e.code == 'user-not-found') return;
      throw _convert(e);
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    try {
      await _auth.currentUser?.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw _convert(e);
    }
  }

  @override
  Future<AuthUser?> reload() async {
    final u = _auth.currentUser;
    if (u == null) return null;
    await u.reload();
    // Kurallar jetondaki email_verified'a bakar: jetonu zorla yenile.
    await _auth.currentUser?.getIdToken(true);
    return _map(_auth.currentUser);
  }

  /// Firebase "yakın zamanda giriş" için ~5 dk tanır; 4 dk güvenli sınır.
  @override
  bool get needsRecentLoginToDelete {
    final last = _auth.currentUser?.metadata.lastSignInTime;
    if (isEmulator) return false; // Emulator bu kontrolü yapmaz.
    return last == null ||
        DateTime.now().difference(last) > const Duration(minutes: 4);
  }

  @override
  Future<void> deleteAccount() async {
    try {
      await _auth.currentUser?.delete();
    } on FirebaseAuthException catch (e) {
      throw _convert(e);
    }
  }

  AuthFailure _convert(FirebaseAuthException e) => AuthFailure(
        switch (e.code) {
          'wrong-password' ||
          'user-not-found' ||
          'invalid-credential' ||
          'invalid-email' =>
            'invalid-credentials',
          'email-already-in-use' => 'email-in-use',
          'weak-password' => 'weak-password',
          'invalid-verification-code' => 'invalid-code',
          'invalid-phone-number' => 'invalid-phone',
          'requires-recent-login' => 'requires-recent-login',
          _ => 'unknown',
        },
        e.message,
      );
}
