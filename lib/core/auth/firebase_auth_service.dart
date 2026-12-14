import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'auth_service.dart';

class FirebaseAuthService implements AuthService {
  FirebaseAuthService(
    this._auth, {
    this.isEmulator = false,
    this.emulatorHost = '',
    this.projectId = '',
    this.authDomain = '',
    this.androidPackageName = 'app.arkada',
    this.iosBundleId = '',
    http.Client? client,
  }) : _http = client ?? http.Client();

  final FirebaseAuth _auth;
  final bool isEmulator;

  /// Emulator modunda Auth emülatörünün adresi ("gelen kutusu" için).
  final String emulatorHost;
  final String projectId;

  /// Giriş bağlantısının döneceği alan adı. Boşsa projenin varsayılan
  /// Hosting alanı (`<proje>.firebaseapp.com`): Firebase'in yetkili alan
  /// listesinde hazır bulunur, uygulama da bu alanın bağlantılarını açar
  /// (AndroidManifest, D47).
  final String authDomain;
  final String androidPackageName;
  final String iosBundleId;
  final http.Client _http;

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
          hint: isEmulator ? 'Emulator: Emulator UI > Authentication > kodlar' : null,
        ));
      },
      codeAutoRetrievalTimeout: (_) {},
    );
    return completer.future;
  }

  @override
  Future<void> signOut() => _auth.signOut();

  /// Bağlantı açılınca dönülecek adres (Firebase'in yetkili alanlarında olmalı).
  String get continueUrl {
    final host = authDomain.isNotEmpty ? authDomain : '$projectId.firebaseapp.com';
    return 'https://$host/giris';
  }

  @override
  Future<void> sendSignInLink(String email) async {
    try {
      await _auth.sendSignInLinkToEmail(
        email: email.trim(),
        actionCodeSettings: ActionCodeSettings(
          url: continueUrl,
          handleCodeInApp: true,
          androidPackageName: androidPackageName,
          iOSBundleId: iosBundleId.isEmpty ? null : iosBundleId,
        ),
      );
    } on FirebaseAuthException catch (e) {
      throw _convert(e);
    }
  }

  @override
  bool isSignInLink(String link) => _auth.isSignInWithEmailLink(link);

  @override
  Future<AuthUser> signInWithLink(String email, String link) async {
    try {
      final c = await _auth.signInWithEmailLink(email: email.trim(), emailLink: link);
      return _map(c.user)!;
    } on FirebaseAuthException catch (e) {
      // Bağlantı başka bir adrese gönderilmişse Firebase "invalid-email" der.
      if (e.code == 'invalid-email') throw AuthFailure('link-email-mismatch', e.message);
      throw _convert(e);
    }
  }

  /// Emulator: Auth emülatörü e-posta/SMS göndermez, son bağlantıyı ve kodu
  /// kendi REST ucunda tutar. Gerçek Firebase'de gelen kutusu yok (null).
  @override
  Future<String?> demoInbox(String emailOrPhone) async {
    if (!isEmulator || emulatorHost.isEmpty || projectId.isEmpty) return null;
    final isEmail = emailOrPhone.contains('@');
    final what = isEmail ? 'oobCodes' : 'verificationCodes';
    try {
      final r = await _http
          .get(Uri.parse('http://$emulatorHost:9099/emulator/v1/projects/$projectId/$what'))
          .timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return null;
      final list = (jsonDecode(r.body) as Map<String, dynamic>)[what] as List? ?? const [];
      for (final x in list.reversed.whereType<Map<String, dynamic>>()) {
        if (isEmail) {
          if (x['requestType'] == 'EMAIL_SIGNIN' &&
              '${x['email']}'.toLowerCase() == emailOrPhone.toLowerCase()) {
            return x['oobLink'] as String?;
          }
        } else if (x['phoneNumber'] == emailOrPhone) {
          return x['code'] as String?;
        }
      }
    } catch (_) {}
    return null;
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

  /// Son yeniden doğrulama (D135). `metadata.lastSignInTime` yeniden
  /// doğrulamadan sonra hemen tazelenmeyebilir; bu yüzden ayrıca tutulur.
  DateTime? _reauthAt;
  String? _reauthUid;

  /// Firebase "yakın zamanda giriş" için ~5 dk tanır; 4 dk güvenli sınır.
  @override
  bool get needsRecentLoginToDelete {
    final user = _auth.currentUser;
    if (isEmulator) return false; // Emulator bu kontrolü yapmaz.
    var last = user?.metadata.lastSignInTime;
    final re = _reauthAt;
    if (re != null && _reauthUid == user?.uid && (last == null || re.isAfter(last))) {
      last = re;
    }
    return last == null ||
        DateTime.now().difference(last) > const Duration(minutes: 4);
  }

  @override
  Future<void> reauthenticateWithLink(String email, String link) async {
    final user = _auth.currentUser;
    if (user == null) throw AuthFailure('unknown', 'no user');
    if (user.email == null ||
        user.email!.toLowerCase() != email.trim().toLowerCase()) {
      throw AuthFailure('link-email-mismatch');
    }
    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credentialWithLink(email: email.trim(), emailLink: link),
      );
      _markReauth(user.uid);
    } on FirebaseAuthException catch (e) {
      // Bağlantı başka bir adrese gönderilmişse Firebase "invalid-email",
      // başka bir hesaba aitse "user-mismatch" der.
      if (e.code == 'invalid-email' || e.code == 'user-mismatch') {
        throw AuthFailure('link-email-mismatch', e.message);
      }
      throw _convert(e);
    }
  }

  @override
  Future<PhoneVerification> startPhoneReauth(
    String phone, {
    void Function()? onAutoVerified,
  }) {
    final user = _auth.currentUser;
    if (user == null) return Future.error(AuthFailure('unknown', 'no user'));
    final completer = Completer<PhoneVerification>();
    Future<AuthUser> reauth(PhoneAuthCredential credential) async {
      try {
        await user.reauthenticateWithCredential(credential);
        _markReauth(user.uid);
        return _map(_auth.currentUser)!;
      } on FirebaseAuthException catch (e) {
        if (e.code == 'user-mismatch') throw AuthFailure('invalid-code', e.message);
        throw _convert(e);
      }
    }

    _auth.verifyPhoneNumber(
      phoneNumber: phone,
      verificationCompleted: (credential) async {
        // Android otomatik doğrulama: kod alanı beklenmeden tazelenir.
        try {
          await reauth(credential);
          onAutoVerified?.call();
        } catch (_) {}
      },
      verificationFailed: (e) {
        if (!completer.isCompleted) completer.completeError(_convert(e));
      },
      codeSent: (verificationId, _) {
        if (completer.isCompleted) return;
        completer.complete(PhoneVerification(
          (code) => reauth(PhoneAuthProvider.credential(
            verificationId: verificationId,
            smsCode: code.trim(),
          )),
          hint: isEmulator ? 'Emulator: Emulator UI > Authentication > kodlar' : null,
        ));
      },
      codeAutoRetrievalTimeout: (_) {},
    );
    return completer.future;
  }

  void _markReauth(String uid) {
    _reauthAt = DateTime.now();
    _reauthUid = uid;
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
          'invalid-credential' =>
            'invalid-credentials',
          'invalid-email' => 'invalid-email',
          'invalid-verification-code' => 'invalid-code',
          'session-expired' || 'code-expired' => 'code-expired',
          'invalid-phone-number' => 'invalid-phone',
          'invalid-action-code' || 'expired-action-code' => 'link-invalid',
          // Spark planında SMS gönderilemez (Blaze gerekir) ya da sağlayıcı
          // kapalı: e-postayla girişe yönlendir.
          'billing-not-enabled' ||
          'operation-not-allowed' ||
          'quota-exceeded' =>
            'phone-unavailable',
          'too-many-requests' => 'too-many-requests',
          'requires-recent-login' => 'requires-recent-login',
          _ => 'unknown',
        },
        e.message,
      );
}
