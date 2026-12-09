import 'dart:async';

/// Oturum açmış kullanıcının minimum bilgisi.
class AuthUser {
  const AuthUser({
    required this.uid,
    this.email,
    this.phone,
    this.emailVerified = false,
  });

  final String uid;
  final String? email;
  final String? phone;

  /// E-posta Firebase Auth'ta doğrulanmış mı? Doğrulanmamış e-postayla
  /// arkadaşlar seni bulamaz (taklit önlemi, DECISIONS D37).
  final bool emailVerified;
}

/// Kayıtta istenen en kısa şifre. Firebase konsolundaki şifre politikası da
/// aynı ayarlanmalı (BLOCKERS §7); istemci kontrolü tek başına yetmez.
const minPasswordLength = 8;

/// Kayıt için şifre yeterince güçlü mü: en az [minPasswordLength] karakter,
/// en az bir harf ve bir rakam.
bool isStrongEnoughPassword(String p) =>
    p.length >= minPasswordLength &&
    RegExp(r'[0-9]').hasMatch(p) &&
    RegExp(r'\p{L}', unicode: true).hasMatch(p);

class AuthFailure implements Exception {
  AuthFailure(this.code, [this.message]);

  /// `invalid-credentials`, `email-in-use`, `weak-password`, `invalid-code`,
  /// `invalid-phone`, `requires-recent-login`, `unknown` ...
  final String code;
  final String? message;

  @override
  String toString() => 'AuthFailure($code, $message)';
}

/// Telefon doğrulama oturumu (kod gönderildikten sonra).
class PhoneVerification {
  PhoneVerification(this._confirm, {this.hint});

  final Future<AuthUser> Function(String code) _confirm;

  /// Demo/emulator modunda kullanıcıya gösterilecek ipucu (ör. "Kod: 123456").
  final String? hint;

  Future<AuthUser> confirm(String code) => _confirm(code);
}

/// Kimlik doğrulama soyutlaması: gerçek Firebase Auth (emulator dahil) veya
/// uygulama içi mock.
abstract class AuthService {
  Stream<AuthUser?> authStateChanges();

  AuthUser? get currentUser;

  Future<AuthUser> signInWithEmail(String email, String password);

  Future<AuthUser> registerWithEmail(String email, String password);

  /// SMS kodu gönderir. Android'de otomatik doğrulama olursa doğrudan
  /// [onAutoVerified] çağrılır.
  Future<PhoneVerification> startPhoneSignIn(
    String phone, {
    void Function(AuthUser user)? onAutoVerified,
  });

  Future<void> signOut();

  /// Şifre sıfırlama bağlantısı gönderir. Hesap yoksa da hata vermez:
  /// "bu e-posta kayıtlı mı" sorusu dışarıdan yanıtlanamasın.
  Future<void> sendPasswordReset(String email);

  /// Doğrulama e-postası gönderir (sadece e-postayla girişte anlamlı).
  Future<void> sendEmailVerification();

  /// Kullanıcıyı sunucudan tazeler (ör. e-posta doğrulandı mı) ve kimlik
  /// jetonunu yeniler; güvenlik kuralları jetondaki bilgiye bakar.
  Future<AuthUser?> reload();

  /// Hesap silinmeden önce yeniden giriş gerekir mi? Firebase hesabı silmek
  /// için son birkaç dakika içinde giriş yapılmış olmasını ister; veriler
  /// silinip hesap silinemezse yarım kalmasın diye en başta sorulur.
  bool get needsRecentLoginToDelete;

  /// Oturumdaki hesabı Firebase Auth'tan siler (veriler önceden silinmeli).
  /// Yeniden giriş gerekirse `AuthFailure('requires-recent-login')`.
  Future<void> deleteAccount();
}
