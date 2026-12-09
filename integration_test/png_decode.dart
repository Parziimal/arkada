// Küçük bir PNG çözücü (8 bit RGBA/RGB, taramasız). Cihazda üretilen avatar
// görselini GPU'ya hiç dokunmadan piksel piksel incelemek için: GPU'daki bir
// hata hem çizimi hem geri okumayı bozabileceğinden çözme saf Dart'ta yapılır.

import 'dart:io' show ZLibDecoder;
import 'dart:typed_data';

class RgbaImage {
  RgbaImage(this.width, this.height, this.data);

  final int width;
  final int height;

  /// Satır satır RGBA (ön çarpımsız).
  final Uint8List data;

  /// [x, y] pikseli: [r, g, b, a].
  List<int> at(num x, num y) {
    final xi = x.round().clamp(0, width - 1);
    final yi = y.round().clamp(0, height - 1);
    final i = (yi * width + xi) * 4;
    return [data[i], data[i + 1], data[i + 2], data[i + 3]];
  }
}

RgbaImage decodePng(Uint8List bytes) {
  final bd = ByteData.sublistView(bytes);
  var off = 8; // imza
  var w = 0, h = 0, depth = 0, colorType = 0, interlace = 0;
  final idat = BytesBuilder(copy: false);
  while (off + 8 <= bytes.length) {
    final len = bd.getUint32(off);
    final type = String.fromCharCodes(bytes.sublist(off + 4, off + 8));
    final body = Uint8List.sublistView(bytes, off + 8, off + 8 + len);
    if (type == 'IHDR') {
      final d = ByteData.sublistView(body);
      w = d.getUint32(0);
      h = d.getUint32(4);
      depth = body[8];
      colorType = body[9];
      interlace = body[12];
    } else if (type == 'IDAT') {
      idat.add(body);
    } else if (type == 'IEND') {
      break;
    }
    off += 12 + len;
  }
  if (depth != 8 || interlace != 0 || (colorType != 6 && colorType != 2)) {
    throw UnsupportedError(
      'PNG: depth=$depth colorType=$colorType interlace=$interlace',
    );
  }
  final bpp = colorType == 6 ? 4 : 3;
  final raw = ZLibDecoder().convert(idat.takeBytes());
  final stride = w * bpp;
  final out = Uint8List(w * h * 4);
  var prev = Uint8List(stride);
  var p = 0;
  for (var y = 0; y < h; y++) {
    final filter = raw[p++];
    final line = Uint8List.fromList(raw.sublist(p, p + stride));
    p += stride;
    for (var i = 0; i < stride; i++) {
      final a = i >= bpp ? line[i - bpp] : 0;
      final b = prev[i];
      final c = i >= bpp ? prev[i - bpp] : 0;
      var v = line[i];
      switch (filter) {
        case 1:
          v += a;
        case 2:
          v += b;
        case 3:
          v += (a + b) >> 1;
        case 4:
          final pa = (b - c).abs(),
              pb = (a - c).abs(),
              pc = (a + b - 2 * c).abs();
          v += (pa <= pb && pa <= pc) ? a : (pb <= pc ? b : c);
      }
      line[i] = v & 0xFF;
    }
    for (var x = 0; x < w; x++) {
      final o = (y * w + x) * 4;
      out[o] = line[x * bpp];
      out[o + 1] = line[x * bpp + 1];
      out[o + 2] = line[x * bpp + 2];
      out[o + 3] = bpp == 4 ? line[x * bpp + 3] : 255;
    }
    prev = line;
  }
  return RgbaImage(w, h, out);
}
