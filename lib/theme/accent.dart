import 'package:flutter/painting.dart';

/// Vurgu rengi (GELISTIRME_PLANI §4.4, D106): düğmeler, seçili denetimler ve
/// haritada kendi avatarımın halkası. Arkadaşların avatarları kendi
/// seçtikleri rengi korur; buluşma iğnesi her zaman pembe (haritada tanınsın).
enum AccentColor {
  pink(Color(0xFFFF8FAB)),
  lavender(Color(0xFFB79CED)),
  mint(Color(0xFF5FD3A0)),
  peach(Color(0xFFFFA987)),
  sky(Color(0xFF6EC1FF)),
  lemon(Color(0xFFF7D35C));

  const AccentColor(this.color);

  /// Pastel ton: koyu temada düğme rengi, haritada avatar halkası.
  final Color color;

  /// Koyu temada pastel düğmenin üstündeki yazı: aynı tonun çok koyusu.
  Color get onColor {
    final hsl = HSLColor.fromColor(color);
    return hsl.withLightness(0.14).withSaturation((hsl.saturation * 0.7).clamp(0, 1)).toColor();
  }

  static AccentColor parse(String? name) =>
      values.firstWhere((a) => a.name == name, orElse: () => AccentColor.pink);
}
