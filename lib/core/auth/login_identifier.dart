/// Giriş ekranındaki tek alan: telefon numarası ya da e-posta (D47).
sealed class LoginIdentifier {
  const LoginIdentifier();

  /// Kullanıcının yazdığını çözer. Anlaşılmazsa null.
  ///
  /// Telefon: Türkiye için `05xx…`, `5xx…`, `90 5xx…`, `+90 5xx…` kabul edilir
  /// ve E.164'e (`+905xxxxxxxxx`) çevrilir. `+` ile başlayan başka ülke
  /// numaraları olduğu gibi (rakamlarıyla) kullanılır.
  static LoginIdentifier? parse(String input) {
    final s = input.trim();
    if (s.isEmpty) return null;
    if (s.contains('@')) {
      final email = s.toLowerCase();
      return _emailPattern.hasMatch(email) ? EmailIdentifier(email) : null;
    }
    final phone = normalizePhone(s);
    return phone == null ? null : PhoneIdentifier(phone);
  }

  static final _emailPattern =
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$', unicode: true);
}

class EmailIdentifier extends LoginIdentifier {
  const EmailIdentifier(this.email);
  final String email;
}

class PhoneIdentifier extends LoginIdentifier {
  const PhoneIdentifier(this.e164);

  /// `+905321234567` biçiminde.
  final String e164;
}

/// Telefonu E.164 biçimine çevirir; geçersizse null. Boşluk, tire, parantez
/// ve nokta yok sayılır. Ülke kodu yoksa Türkiye (+90) varsayılır.
String? normalizePhone(String input) {
  final s = input.trim();
  if (!RegExp(r'^[+0-9 ()\-.]+$').hasMatch(s)) return null;
  final plus = s.startsWith('+');
  var digits = s.replaceAll(RegExp(r'\D'), '');
  if (plus) {
    // Uluslararası: ülke kodu dahil 8–15 rakam (E.164).
    if (digits.length < 8 || digits.length > 15) return null;
    if (digits.startsWith('90')) return _turkey(digits.substring(2));
    return '+$digits';
  }
  if (digits.startsWith('0090')) digits = digits.substring(4);
  if (digits.length == 12 && digits.startsWith('90')) digits = digits.substring(2);
  if (digits.length == 11 && digits.startsWith('0')) digits = digits.substring(1);
  return _turkey(digits);
}

/// Türkiye: alan/operatör kodu dahil 10 rakam, 0 ile başlamaz.
String? _turkey(String national) {
  if (national.length != 10 || national.startsWith('0')) return null;
  return '+90$national';
}

/// Ekranda gösterim: `+90 532 123 45 67`.
String formatPhone(String e164) {
  final m = RegExp(r'^\+90(\d{3})(\d{3})(\d{2})(\d{2})$').firstMatch(e164);
  if (m == null) return e164;
  return '+90 ${m[1]} ${m[2]} ${m[3]} ${m[4]}';
}
