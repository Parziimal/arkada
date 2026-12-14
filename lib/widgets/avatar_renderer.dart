import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../data/models/app_user.dart';

/// Profil fotoğrafının çözülmüş baytları (base64 → bayt), son [_max] fotoğraf.
/// Aynı fotoğraf için hep aynı dizi döner: `MemoryImage` baytları kimlikle
/// karşılaştırdığı için Flutter'ın resim önbelleği ancak böyle bulur; yoksa
/// her yeniden çizimde (dakika sayacı, liste kaydırma) resim yeniden çözülür
/// (§7.4). Bozuk base64'te null.
Uint8List? photoBytes(String? base64) {
  if (base64 == null || base64.isEmpty) return null;
  final hit = _photoCache.remove(base64);
  if (hit != null) {
    _photoCache[base64] = hit; // en yeni sona
    return hit;
  }
  final Uint8List bytes;
  try {
    bytes = base64Decode(base64);
  } catch (_) {
    return null;
  }
  _photoCache[base64] = bytes;
  if (_photoCache.length > _max) _photoCache.remove(_photoCache.keys.first);
  return bytes;
}

const _max = 64;
final _photoCache = <String, Uint8List>{};

@visibleForTesting
int get photoCacheSize => _photoCache.length;

/// Uid'den deterministik pastel renk.
Color pastelColorFor(String seed) {
  const colors = [
    Color(0xFFFFB5A7),
    Color(0xFFF9C6D3),
    Color(0xFFA8DADC),
    Color(0xFFCDB4DB),
    Color(0xFFFFE5A0),
    Color(0xFFB9FBC0),
    Color(0xFFBDE0FE),
    Color(0xFF90DBF4),
  ];
  var h = 0;
  for (final c in seed.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return colors[h % colors.length];
}

Color avatarColor(AppUser u) =>
    u.colorValue != null ? Color(u.colorValue!) : pastelColorFor(u.uid);

/// Haritada kullanılacak yuvarlak avatar PNG'si üretir:
/// beyaz kenarlık + yumuşak gölge + fotoğraf / emoji / baş harfler.
///
/// Android'de PNG, yerel tarafta CPU ile çizilir (MainActivity → AvatarPainter):
/// Flutter'ın GPU'daki ekran dışı çizimi (Picture.toImage) bazı GPU'larda yarı
/// saydam boyaları bozuyordu (emülatörde avatar beyaz daire + siyah halka
/// çıktı). Yerel kanal yoksa (testler, iOS) aynı görünüm Dart'ta çizilir.
class AvatarRenderer {
  static const double size = 128;
  static const _native = MethodChannel('arkada/avatar');

  /// Testlerde yerel çizimi kapatmak için.
  @visibleForTesting
  static bool useNative = true;

  static bool get _nativeAvailable => useNative && !kIsWeb && Platform.isAndroid;

  /// Kendi avatarımın varsayılan halkası (pembe vurgu rengi).
  static const defaultHighlight = Color(0xFFFF8FAB);

  /// [badge]: sağ üstte beyaz daire içinde küçük emoji (durum, D53).
  /// [highlightColor]: [highlight] açıkken halkanın rengi (vurgu rengi, D106).
  /// [more]: kümede bu avatarın arkasında kalan kişi sayısı; sol altta koyu
  /// dairede "+2" (D123). 0: yok.
  static Future<Uint8List> render(
    AppUser user, {
    bool faded = false,
    bool highlight = false,
    Color highlightColor = defaultHighlight,
    String? badge,
    int more = 0,
    Color? baseRing,
  }) async {
    final b = (badge?.isNotEmpty ?? false) ? badge : null;
    if (_nativeAvailable) {
      try {
        final photo = photoBytes(user.photoBase64);
        final hasEmoji = user.emoji?.isNotEmpty ?? false;
        final png = await _native.invokeMethod<Uint8List>('avatar', {
          'size': size.toInt(),
          'color': avatarColor(user).toARGB32(),
          'text': hasEmoji ? user.emoji! : user.initials,
          'emoji': hasEmoji,
          'photo': photo,
          'highlight': highlight,
          'ring': highlightColor.toARGB32(),
          'faded': faded,
          'badge': b,
          'more': more,
          if (baseRing != null) 'baseRing': baseRing.toARGB32(),
        });
        if (png != null && png.isNotEmpty) return png;
      } catch (_) {
        // Yerel çizim yoksa Dart'a düş.
      }
    }
    return renderInDart(
      user,
      faded: faded,
      highlight: highlight,
      highlightColor: highlightColor,
      badge: b,
      more: more,
      baseRing: baseRing,
    );
  }

  /// Küme sayacının yazısı: "+2", en çok "+99".
  static String moreText(int more) => '+${more > 99 ? 99 : more}';

  /// Küme sayacı (D123): sol altta, beyaz çerçeveli koyu daire, beyaz yazı
  /// (12:1). Yerel çizim aynı ölçüleri kullanır.
  static const moreCenter = Offset(28, 96);
  static const moreRadius = 24.0;
  static const moreColor = Color(0xFF5B4B63);

  /// Rozet dairesinin merkezi, yarıçapı ve emoji boyu (128'lik tuval).
  /// Yerel çizim (AvatarPainter.kt) aynı ölçüleri kullanır. Haritada avatar
  /// 0,75 ölçekle (~37 dp) çizildiği için rozet bilerek iri: ilk sürümdeki
  /// 21/24'lük rozetin emojisi ~7 dp kalıyor, okunmuyordu (CI #36 görüntüsü).
  static const badgeCenter = Offset(100, 27);
  static const badgeRadius = 27.0;
  static const badgeFontSize = 34.0;

  /// Dart (Flutter Canvas) ile çizim: iOS, testler ve yedek yol.
  static Future<Uint8List> renderInDart(
    AppUser user, {
    bool faded = false,
    bool highlight = false,
    Color highlightColor = defaultHighlight,
    String? badge,
    int more = 0,
    Color? baseRing,
  }) async {
    final ring = highlight ? highlightColor : (baseRing ?? Colors.white);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const s = size;
    const center = Offset(s / 2, s / 2 - 4);
    const radius = s / 2 - 14;

    // Gölge
    canvas.drawCircle(
      center.translate(0, 4),
      radius + 6,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    // Kenarlık
    canvas.drawCircle(
      center,
      radius + 6,
      Paint()..color = ring,
    );
    // Küçük işaretçi üçgeni (altta)
    final tri = Path()
      ..moveTo(s / 2 - 10, s / 2 + radius - 2)
      ..lineTo(s / 2 + 10, s / 2 + radius - 2)
      ..lineTo(s / 2, s / 2 + radius + 12)
      ..close();
    canvas.drawPath(
      tri,
      Paint()..color = ring,
    );

    final bg = avatarColor(user);
    canvas.drawCircle(center, radius, Paint()..color = bg);

    ui.Image? photo;
    if (photoBytes(user.photoBase64) case final bytes?) {
      try {
        final codec = await ui.instantiateImageCodec(bytes);
        photo = (await codec.getNextFrame()).image;
      } catch (_) {
        photo = null;
      }
    }

    if (photo != null) {
      canvas.save();
      canvas.clipPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
      );
      final src = Rect.fromLTWH(
        0,
        0,
        photo.width.toDouble(),
        photo.height.toDouble(),
      );
      final side = src.shortestSide;
      final crop = Rect.fromCenter(
        center: src.center,
        width: side,
        height: side,
      );
      canvas.drawImageRect(
        photo,
        crop,
        Rect.fromCircle(center: center, radius: radius),
        Paint()..filterQuality = FilterQuality.medium,
      );
      canvas.restore();
    } else {
      final text = (user.emoji?.isNotEmpty ?? false) ? user.emoji! : user.initials;
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: user.emoji != null ? 46 : 38,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF5B4B63),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
    }

    if (faded) {
      canvas.drawCircle(
        center,
        radius + 6,
        Paint()..color = Colors.white.withValues(alpha: 0.45),
      );
    }

    if (badge != null && badge.isNotEmpty) {
      canvas.drawCircle(
        badgeCenter.translate(0, 2),
        badgeRadius,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.18)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawCircle(badgeCenter, badgeRadius, Paint()..color = Colors.white);
      final tp = TextPainter(
        // Renk açıkça verilmeli: dart:ui'da varsayılan metin rengi beyaz;
        // emoji yazı tipi olmayan bir cihazda yedek glif beyaz dairede
        // kaybolurdu (yerel Paint'te varsayılan zaten siyah).
        text: TextSpan(
          text: badge,
          style: const TextStyle(fontSize: badgeFontSize, color: Color(0xFF3D2C3A)),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: badgeRadius * 2);
      tp.paint(canvas, badgeCenter - Offset(tp.width / 2, tp.height / 2));
    }

    if (more > 0) {
      canvas.drawCircle(moreCenter, moreRadius + 4, Paint()..color = Colors.white);
      canvas.drawCircle(moreCenter, moreRadius, Paint()..color = moreColor);
      final text = moreText(more);
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: text.length > 2 ? 20 : 26,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      tp.paint(canvas, moreCenter - Offset(tp.width / 2, tp.height / 2));
    }

    final picture = recorder.endRecording();
    final img = await picture.toImage(s.toInt(), s.toInt());
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }

  /// Buluşma iğnesi: koyu çerçeveli pembe damla + beyaz daire + emoji.
  static Future<Uint8List> renderMeetupPin() async {
    if (_nativeAvailable) {
      try {
        final png = await _native.invokeMethod<Uint8List>('pin', {'size': size.toInt()});
        if (png != null && png.isNotEmpty) return png;
      } catch (_) {}
    }
    return renderMeetupPinInDart();
  }

  /// Yön oku tuvali (D126): kendi konumumun üstünde, gidilen yöne bakar.
  static const arrowSize = 64.0;

  /// Kendi avatarımın yön oku (D126): beyaz çerçeveli, vurgu renginde ok;
  /// kuzeye bakar, harita döndürür.
  static Future<Uint8List> renderHeadingArrow(Color color) async {
    if (_nativeAvailable) {
      try {
        final png = await _native.invokeMethod<Uint8List>(
          'arrow',
          {'size': arrowSize.toInt(), 'color': color.toARGB32()},
        );
        if (png != null && png.isNotEmpty) return png;
      } catch (_) {}
    }
    return renderHeadingArrowInDart(color);
  }

  /// Okun yolu (64'lük tuval): ucu yukarıda, kuyruğunda çentik.
  static Path headingArrowPath() => Path()
    ..moveTo(32, 6)
    ..lineTo(54, 56)
    ..lineTo(32, 44)
    ..lineTo(10, 56)
    ..close();

  static Future<Uint8List> renderHeadingArrowInDart(Color color) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final path = headingArrowPath();
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(path, Paint()..color = color);
    final picture = recorder.endRecording();
    final img = await picture.toImage(arrowSize.toInt(), arrowSize.toInt());
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }

  /// Yer iğnesi (D125): koyu mor çerçeveli açık lavanta yuvarlak kare +
  /// kategori simgesi (☕ 🍔 🌳…). Buluşma iğnesi damla ve pembe; ikisi renk
  /// görmeden de şekilden ayrılır (§4.6, renk körlüğü).
  static Future<Uint8List> renderPlacePin(String emoji) async {
    if (_nativeAvailable) {
      try {
        final png = await _native.invokeMethod<Uint8List>(
          'placePin',
          {'size': size.toInt(), 'emoji': emoji},
        );
        if (png != null && png.isNotEmpty) return png;
      } catch (_) {}
    }
    return renderPlacePinInDart(emoji);
  }

  /// Yer iğnesinin gövdesi ve çerçevesi (krem zeminde çerçeve ~8:1).
  static const placePinBody = Color(0xFFF3EEFF);
  static const placePinOutline = Color(0xFF4E3F8F);

  /// Yer iğnesinin karesi (128'lik tuval); yerel çizim aynı ölçüleri kullanır.
  static const placePinRect = Rect.fromLTWH(28, 10, 72, 72);

  static Future<Uint8List> renderPlacePinInDart(String emoji) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const s = size;
    // Kare ve sivri uç aynı yönde (saat yönü), buluşma iğnesindeki gibi.
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(placePinRect, const Radius.circular(16)))
      ..moveTo(s / 2 + 14, placePinRect.bottom - 2)
      ..lineTo(s / 2, 112)
      ..lineTo(s / 2 - 14, placePinRect.bottom - 2)
      ..close();
    canvas.drawShadow(path, Colors.black, 4, false);
    canvas.drawPath(
      path,
      Paint()
        ..color = placePinOutline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(path, Paint()..color = placePinBody);
    final tp = TextPainter(
      text: TextSpan(
        text: emoji,
        style: const TextStyle(fontSize: 38, color: Color(0xFF3D2C3A)),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: placePinRect.width);
    tp.paint(canvas, placePinRect.center - Offset(tp.width / 2, tp.height / 2));
    final picture = recorder.endRecording();
    final img = await picture.toImage(s.toInt(), s.toInt());
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }

  /// Buluşma iğnesinin gövdesi (CI piksel kontrolü bu rengi arar).
  static const meetupPinBody = Color(0xFFFF8FAB);

  /// İğnenin koyu çerçevesi: krem zeminde 5,5:1 (pembe gövde tek başına 2,0:1).
  static const meetupPinOutline = Color(0xFFC2185B);

  static Future<Uint8List> renderMeetupPinInDart() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const s = size;
    // Üçgen, daireyle AYNI yönde (saat yönü) çizilir: ters yönde olunca
    // nonZero doldurmada kesişim boşluk kalıyordu (dairenin altında gri hilal).
    final path = Path()
      ..addOval(Rect.fromCircle(center: const Offset(s / 2, s / 2 - 12), radius: 38))
      ..moveTo(s / 2 + 22, s / 2 + 14)
      ..lineTo(s / 2, s - 6)
      ..lineTo(s / 2 - 22, s / 2 + 14)
      ..close();
    canvas.drawShadow(path, Colors.black, 4, false);
    // Koyu çerçeve (D91): önce kalın çizgi, üstüne pembe gövde; dışarıda
    // 3 px kalır. Pembe gövde ve alanı değişmez (CI piksel kontrolü).
    canvas.drawPath(
      path,
      Paint()
        ..color = meetupPinOutline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(path, Paint()..color = meetupPinBody);
    canvas.drawCircle(
      const Offset(s / 2, s / 2 - 12),
      30,
      Paint()..color = Colors.white,
    );
    final tp = TextPainter(
      text: const TextSpan(text: '📍', style: TextStyle(fontSize: 32)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(s / 2 - tp.width / 2, s / 2 - 12 - tp.height / 2));
    final img = await recorder.endRecording().toImage(s.toInt(), s.toInt());
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }
}

/// Flutter arayüzü için avatar widget'ı.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.user, this.radius = 22});

  final AppUser? user;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final u = user;
    if (u == null) {
      return CircleAvatar(radius: radius, child: const Icon(Icons.person));
    }
    final bytes = photoBytes(u.photoBase64);
    final ImageProvider? image = bytes == null ? null : MemoryImage(bytes);
    return CircleAvatar(
      radius: radius,
      backgroundColor: avatarColor(u),
      backgroundImage: image,
      child: image == null
          ? Text(
              u.emoji ?? u.initials,
              style: TextStyle(
                fontSize: radius * (u.emoji != null ? 0.95 : 0.8),
                fontWeight: FontWeight.w700,
                color: const Color(0xFF5B4B63),
              ),
            )
          : null,
    );
  }
}
