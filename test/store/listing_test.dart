import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// D62: Play mağaza metinleri (fastlane/metadata/android) Play'in sınırlarına
/// uyuyor mu, iki dilde de var mı, ilkelere aykırı ifade içermiyor mu.
void main() {
  const locales = ['tr-TR', 'en-US'];
  const limits = {'title.txt': 30, 'short_description.txt': 80, 'full_description.txt': 4000};

  String read(String locale, String file) =>
      File('fastlane/metadata/android/$locale/$file').readAsStringSync().trimRight();

  for (final locale in locales) {
    for (final MapEntry(key: file, value: max) in limits.entries) {
      test('$locale/$file: boş değil, en çok $max karakter', () {
        final text = read(locale, file);
        expect(text, isNotEmpty);
        expect(text.runes.length, lessThanOrEqualTo(max));
      });
    }

    test('$locale: Play ilkelerine aykırı ifade yok', () {
      final all = limits.keys.map((f) => read(locale, f)).join('\n').toLowerCase();
      // Başka markaların adı, sıralama/ödül iddiası, fiyat ve "ücretsiz" vurgusu
      // başlık ve açıklamada yasak ya da riskli. (Harita atıfındaki
      // "OpenFreeMap" bir ad: kelime sınırıyla aranır.)
      final banned = [
        r'zenly', r'snapchat', r'snap map', r'find my', r'#1', r'en iyi', r'\bbest\b',
        r'\btop\b', r'\bfree\b', r'ücretsiz', r'indirim', r'\bsale\b',
      ];
      for (final pattern in banned) {
        expect(RegExp(pattern).hasMatch(all), isFalse, reason: pattern);
      }
    });

    test('$locale: harita atıfı ve yaş sınırı açıklamada', () {
      final full = read(locale, 'full_description.txt');
      expect(full, contains('OpenStreetMap'));
      expect(full, contains('13'));
    });
  }
}
