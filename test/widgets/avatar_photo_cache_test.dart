import 'dart:convert';
import 'dart:typed_data';

import 'package:arkada/data/models/app_user.dart';
import 'package:arkada/widgets/avatar_renderer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Profil fotoğrafı her yeniden çizimde yeniden çözülmesin (§7.4).
void main() {
  // 1×1 şeffaf PNG.
  final png = base64Encode(Uint8List.fromList(const [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
    0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
    0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
    0x42, 0x60, 0x82,
  ]));

  test('aynı fotoğraf için aynı bayt dizisi; bozuk ve boş fotoğrafta null', () {
    final a = photoBytes(png);
    expect(a, isNotNull);
    expect(identical(photoBytes(png), a), isTrue);
    // Aynı içerik, başka bir String nesnesi de önbellekten gelir.
    expect(identical(photoBytes(String.fromCharCodes(png.codeUnits)), a), isTrue);
    expect(photoBytes(null), isNull);
    expect(photoBytes(''), isNull);
    expect(photoBytes('bu base64 değil!'), isNull);
  });

  test('önbellek sınırlı: en eskisi düşer', () {
    for (var i = 0; i < 100; i++) {
      photoBytes(base64Encode([i, i + 1, i + 2]));
    }
    expect(photoCacheSize, 64);
  });

  testWidgets('UserAvatar yeniden çizilince aynı resim sağlayıcısını kullanır', (tester) async {
    final user = AppUser(uid: 'u1', displayName: 'Ayşe', photoBase64: png);
    MemoryImage image() => tester
        .widget<CircleAvatar>(find.byType(CircleAvatar))
        .backgroundImage! as MemoryImage;

    await tester.pumpWidget(MaterialApp(home: UserAvatar(user: user)));
    final first = image();
    await tester.pumpWidget(MaterialApp(home: UserAvatar(user: user, radius: 23)));
    // MemoryImage eşitliği bayt kimliğine bakar: eşitse önbellekten gelir.
    expect(image(), first);
    expect(identical(image().bytes, first.bytes), isTrue);
  });
}
