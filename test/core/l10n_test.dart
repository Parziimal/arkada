import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Eksik çeviri kontrolü (GELISTIRME_PLANI §6 "Dil"): yeni bir metin iki dile
/// de girmeli. gen-l10n eksik çeviride İngilizceye düşer ve derlemeyi
/// durdurmaz; bu test durdurur.
Map<String, String> _messages(String lang) {
  final raw = jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync()) as Map<String, dynamic>;
  return {
    for (final e in raw.entries)
      if (!e.key.startsWith('@')) e.key: e.value as String,
  };
}

Set<String> _placeholders(String text) =>
    {for (final m in RegExp(r'\{(\w+)\}').allMatches(text)) m.group(1)!};

void main() {
  final en = _messages('en');
  final tr = _messages('tr');

  test('TR ve EN aynı metinleri içeriyor', () {
    expect(tr.keys.toSet().difference(en.keys.toSet()), isEmpty, reason: 'yalnız TR’de');
    expect(en.keys.toSet().difference(tr.keys.toSet()), isEmpty, reason: 'yalnız EN’de');
  });

  test('boş metin yok', () {
    for (final (lang, m) in [('en', en), ('tr', tr)]) {
      for (final e in m.entries) {
        expect(e.value.trim(), isNotEmpty, reason: '$lang: ${e.key}');
      }
    }
  });

  test('yer tutucular iki dilde aynı', () {
    for (final key in en.keys) {
      // Çoğul/seçim kalıplarının iç dalları ({n} vb.) dile göre değişebilir;
      // yalnız düz metinler karşılaştırılır.
      if (en[key]!.contains(RegExp(r'\{\w+,\s*(plural|select)'))) continue;
      expect(_placeholders(tr[key]!), _placeholders(en[key]!), reason: key);
    }
  });
}
