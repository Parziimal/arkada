import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import 'auth_service.dart';

class FirebaseAuthService implements AuthService {
  FirebaseAuthService(this._auth, {this.isEmulator = false});

  final FirebaseAuth _auth;
  final bool isEmulator;

  AuthUser? _map(User? u) =>
      u == null ? null : AuthUser(uid: u.uid, email: u.email, phone: u.phoneNumber);

  @override
  Stream<AuthUser?> authStateChanges() => _auth.authStateChanges().map(_map);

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
    try {
      final c = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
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
          _ => 'unknown',
        },
        e.message,
      );
}
