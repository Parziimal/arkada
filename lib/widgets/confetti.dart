import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Kısa bir konfeti yağmuru (GELISTIRME_PLANI §4.7, D112): yarışta herkes
/// varınca. Dokunuşları engellemez, ekran okuyucuya görünmez. Sistemde
/// "animasyonları kaldır" açıksa hiç çizilmez.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({super.key, this.onDone});

  /// Bitince (ya da animasyonlar kapalıysa hemen) çağrılır.
  final VoidCallback? onDone;

  static const duration = Duration(milliseconds: 1800);

  /// Pastel tema renkleri.
  static const colors = [
    Color(0xFFFF8FAB),
    Color(0xFFB79CED),
    Color(0xFF5FD3A0),
    Color(0xFFFFA987),
    Color(0xFF6EC1FF),
    Color(0xFFF7D35C),
  ];

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _Piece {
  _Piece(math.Random r)
      : x = r.nextDouble(),
        delay = r.nextDouble() * 0.25,
        fall = 0.75 + r.nextDouble() * 0.5,
        drift = (r.nextDouble() - 0.5) * 0.25,
        spin = (r.nextDouble() - 0.5) * 12,
        size = 6 + r.nextDouble() * 6,
        color = ConfettiBurst.colors[r.nextInt(ConfettiBurst.colors.length)];

  final double x, delay, fall, drift, spin, size;
  final Color color;
}

class _ConfettiBurstState extends State<ConfettiBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: ConfettiBurst.duration);
  late final List<_Piece> _pieces;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    // Sabit tohum: her seferinde aynı desen (testte de).
    final r = math.Random(7);
    _pieces = List.generate(60, (_) => _Piece(r), growable: false);
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone?.call();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onDone?.call());
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            key: const Key('confetti'),
            painter: _ConfettiPainter(_c, _pieces),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t, this.pieces) : super(repaint: t);

  final Animation<double> t;
  final List<_Piece> pieces;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in pieces) {
      final local = ((t.value - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (local <= 0 || local >= 1) continue;
      final y = -0.05 * size.height + local * p.fall * size.height * 1.1;
      final x = (p.x + p.drift * local) * size.width;
      // Son çeyrekte solarak kaybolur.
      final fade = local > 0.75 ? (1 - local) / 0.25 : 1.0;
      paint.color = p.color.withValues(alpha: fade);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(p.spin * local)
        ..drawRect(Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.5), paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}
