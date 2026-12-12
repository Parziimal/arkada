// Buluşma iğnesinin görseli (D91): koyu çerçeve, pembe gövde, boşluksuz damla.
import 'dart:math' as math;

import 'package:arkada/widgets/avatar_renderer.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/png_decode.dart';

int _diff(List<int> px, int argb) =>
    (px[0] - ((argb >> 16) & 0xFF)).abs() +
    (px[1] - ((argb >> 8) & 0xFF)).abs() +
    (px[2] - (argb & 0xFF)).abs();

void main() {
  late RgbaImage img;

  setUpAll(() async {
    img = decodePng(await AvatarRenderer.renderMeetupPinInDart());
  });

  test('gövde pembe, ortası beyaz (CI piksel kontrolünün aradığı renk)', () {
    final pink = img.at(64 - 34, 52);
    expect(pink[3], greaterThan(235));
    expect(_diff(pink, AvatarRenderer.meetupPinBody.toARGB32()), lessThan(30));
    expect(img.at(64 - 24, 52), [255, 255, 255, 255]);
  });

  test('dairenin dışında koyu çerçeve var (krem zeminde okunur)', () {
    for (final p in [(64, 12), (24, 52), (104, 52)]) {
      final px = img.at(p.$1, p.$2);
      expect(px[3], greaterThan(200), reason: 'çerçeve saydam: $p');
      expect(
        _diff(px, AvatarRenderer.meetupPinOutline.toARGB32()),
        lessThan(60),
        reason: 'çerçeve rengi değil: $p → $px',
      );
    }
  });

  test('daire ile üçgenin birleştiği yerde boşluk yok', () {
    // Eskiden üçgen ters yönde çizildiği için burası boş kalıyordu
    // (dairenin altında gri hilal).
    for (final x in [56, 64, 72]) {
      final px = img.at(x, 86);
      expect(px[3], 255, reason: 'boşluk: ($x, 86)');
      expect(
        _diff(px, AvatarRenderer.meetupPinBody.toARGB32()),
        lessThan(30),
        reason: 'pembe değil: ($x, 86) → $px',
      );
    }
  });

  test('çerçeve rengi krem zeminde en az 4,5:1, gövde rengi aynı', () {
    double lum(int argb) {
      double ch(int v) {
        final c = v / 255;
        return c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
      }

      return 0.2126 * ch((argb >> 16) & 0xFF) +
          0.7152 * ch((argb >> 8) & 0xFF) +
          0.0722 * ch(argb & 0xFF);
    }

    final cream = lum(0xFFFBF6EF);
    final outline = lum(AvatarRenderer.meetupPinOutline.toARGB32());
    expect((cream + 0.05) / (outline + 0.05), greaterThanOrEqualTo(4.5));
    expect(AvatarRenderer.meetupPinBody.toARGB32(), 0xFFFF8FAB);
  });
}
