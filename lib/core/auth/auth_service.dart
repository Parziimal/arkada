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

class AuthFailure implements Exception {
  AuthFailure(this.code, [this.message]);

  /// `invalid-credentials`, `invalid-code`, `code-expired`, `invalid-phone`,
  /// `invalid-email`, `link-invalid`, `link-email-mismatch`,
  /// `phone-unavailable`, `too-many-requests`, `requires-recent-login`,
  /// `unknown` ...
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

  /// Şifreyle giriş: YALNIZ demo/emulator tohum hesapları için ("Demo"
  /// çipleri). Gerçek kullanıcıların şifresi yok; telefon kodu ya da e-posta
  /// bağlantısıyla girerler (D47).
  Future<AuthUser> signInWithEmail(String email, String password);

  /// SMS kodu gönderir. Android'de otomatik doğrulama olursa doğrudan
  /// [onAutoVerified] çağrılır. [phone] E.164 biçiminde (`+905…`).
  Future<PhoneVerification> startPhoneSignIn(
    String phone, {
    void Function(AuthUser user)? onAutoVerified,
  });

  /// E-postaya tek kullanımlık giriş bağlantısı gönderir (şifresiz giriş).
  /// Hesap yoksa bağlantıyla girildiğinde oluşur; "bu e-posta kayıtlı mı"
  /// bilgisi dışarı sızmaz.
  Future<void> sendSignInLink(String email);

  /// [link] bir e-posta giriş bağlantısı mı?
  bool isSignInLink(String link);

  /// E-postadaki bağlantıyla giriş. [email], bağlantının gönderildiği adres
  /// olmalı (başkasının bağlantıyı yakalayıp kullanmasına karşı).
  Future<AuthUser> signInWithLink(String email, String link);

  /// Demo ve emulator modunda "gelen kutusu": son gönderilen giriş
  /// bağlantısı (e-posta) ya da SMS kodu (telefon). Gerçek Firebase'de null.
  Future<String?> demoInbox(String emailOrPhone);

  Future<void> signOut();

  /// Doğrulama e-postası gönderir (sadece e-postayla girişte anlamlı).
  Future<void> sendEmailVerification();

  /// Kullanıcıyı sunucudan tazeler (ör. e-posta doğrulandı mı) ve kimlik
  /// jetonunu yeniler; güvenlik kuralları jetondaki bilgiye bakar.
  Future<AuthUser?> reload();

  /// Hesap silinmeden önce yeniden giriş gerekir mi? Firebase hesabı silmek
  /// için son birkaç dakika içinde giriş yapılmış olmasını ister; veriler
  /// silinip hesap silinemezse yarım kalmasın diye en başta sorulur.
  bool get needsRecentLoginToDelete;

  /// Çıkış yapmadan yeniden doğrulama (D135): oturumdaki e-posta hesabına
  /// [sendSignInLink] ile giden bağlantıyla kimliği tazeler. [email]
  /// oturumdaki hesabın adresi olmalı; başka hesabın bağlantısı
  /// `link-email-mismatch` verir ve oturum değişmez.
  Future<void> reauthenticateWithLink(String email, String link);

  /// Çıkış yapmadan yeniden doğrulama (D135): oturumdaki telefona SMS kodu
  /// gönderir; kod doğrulanınca kimlik tazelenir (oturum değişmez).
  /// Android kodu kendiliğinden okursa [onAutoVerified] çağrılır.
  Future<PhoneVerification> startPhoneReauth(
    String phone, {
    void Function()? onAutoVerified,
  });

  /// Oturumdaki hesabı Firebase Auth'tan siler (veriler önceden silinmeli).
  /// Yeniden giriş gerekirse `AuthFailure('requires-recent-login')`.
  Future<void> deleteAccount();
}
