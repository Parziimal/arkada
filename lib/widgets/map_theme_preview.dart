import 'package:material_ui/material_ui.dart';

import '../core/map_style/map_theme.dart';

/// `#RRGGBB` → [Color].
Color hexColor(String hex) => Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));

/// Bir harita temasının küçük önizlemesi (D87): aynı semt düzeni, temanın
/// gerçek renkleri (zemin, su, park, binalar, yollar). Görsel dosyası yok;
/// renkler stilin kullandığı paletten geliyor, temayla birlikte değişir.
class MapThemePreview extends StatelessWidget {
  const MapThemePreview(this.palette, {super.key});

  final MapPalette palette;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: CustomPaint(painter: _PreviewPainter(palette), size: Size.infinite),
      );
}

class _PreviewPainter extends CustomPainter {
  _PreviewPainter(this.p);

  final MapPalette p;

  @override
  void paint(Canvas canvas, Size s) {
    Paint fill(String hex) => Paint()..color = hexColor(hex);
    final w = s.width, h = s.height;
    canvas.drawRect(Offset.zero & s, fill(p.background));
    canvas.drawRect(Rect.fromLTWH(0, 0, w * 0.45, h * 0.42), fill(p.residential));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.06, h * 0.56, w * 0.32, h * 0.36), Radius.circular(w * 0.05)),
      fill(p.park),
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.62, h)
        ..quadraticBezierTo(w * 0.72, h * 0.62, w, h * 0.55)
        ..lineTo(w, h)
        ..close(),
      fill(p.water),
    );
    // Bina blokları.
    for (final r in [
      Rect.fromLTWH(w * 0.08, h * 0.08, w * 0.12, h * 0.12),
      Rect.fromLTWH(w * 0.25, h * 0.1, w * 0.14, h * 0.18),
      Rect.fromLTWH(w * 0.58, h * 0.08, w * 0.16, h * 0.14),
      Rect.fromLTWH(w * 0.78, h * 0.12, w * 0.14, h * 0.2),
    ]) {
      canvas.drawRect(r, fill(p.building));
      canvas.drawRect(
        r,
        fill(p.buildingOutline)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
    Paint line(String hex, double width) => fill(hex)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    // Ara yol, ana yol (kenarlı), otoyol.
    canvas.drawLine(Offset(w * 0.5, 0), Offset(w * 0.47, h), line(p.roadCasing, h * 0.07));
    canvas.drawLine(Offset(w * 0.5, 0), Offset(w * 0.47, h), line(p.roadMinor, h * 0.045));
    canvas.drawLine(Offset(0, h * 0.46), Offset(w, h * 0.38), line(p.roadCasing, h * 0.1));
    canvas.drawLine(Offset(0, h * 0.46), Offset(w, h * 0.38), line(p.roadPrimary, h * 0.075));
    canvas.drawLine(Offset(w * 0.1, h), Offset(w * 0.32, h * 0.46), line(p.roadMotorway, h * 0.06));
  }

  @override
  bool shouldRepaint(_PreviewPainter old) => old.p != p;
}
