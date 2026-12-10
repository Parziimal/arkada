import 'package:arkada_takip/core/auth/login_identifier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('telefon', () {
    for (final input in [
      '05321234567',
      '0532 123 45 67',
      '532 123 45 67',
      '5321234567',
      '+90 532 123 45 67',
      '+905321234567',
      '90 532 123 4567',
      '0090 532 123 45 67',
      '(0532) 123-45-67',
    ]) {
      test('"$input" → +905321234567', () {
        final id = LoginIdentifier.parse(input);
        expect(id, isA<PhoneIdentifier>());
        expect((id! as PhoneIdentifier).e164, '+905321234567');
      });
    }

    test('başka ülke numarası olduğu gibi kalır', () {
      final id = LoginIdentifier.parse('+49 151 2345 6789');
      expect((id! as PhoneIdentifier).e164, '+4915123456789');
    });

    for (final bad in ['123', '0532 123', '+90 532 123', '+1', 'abc', '05321234567890', '+90 0532 123 45 67']) {
      test('geçersiz: "$bad"', () => expect(LoginIdentifier.parse(bad), isNull));
    }

    test('gösterim biçimi', () {
      expect(formatPhone('+905321234567'), '+90 532 123 45 67');
      expect(formatPhone('+4915123456789'), '+4915123456789');
    });
  });

  group('e-posta', () {
    test('küçük harfe çevrilir, boşluk kırpılır', () {
      final id = LoginIdentifier.parse('  Ayse@Ornek.COM ');
      expect((id! as EmailIdentifier).email, 'ayse@ornek.com');
    });
    for (final bad in ['a@b', '@x.com', 'a b@x.com', 'a@@x.com', 'ayse@ornek.c']) {
      test('geçersiz: "$bad"', () => expect(LoginIdentifier.parse(bad), isNull));
    }
    test('boş', () => expect(LoginIdentifier.parse('  '), isNull));
  });
}
