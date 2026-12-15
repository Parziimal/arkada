import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/map_style/map_theme.dart';
import '../../state/app_lifecycle.dart';
import '../../state/map_theme_provider.dart';
import '../../state/settings_controller.dart';

/// Kış temasında haritanın üstünde hafif kar (D139). Yalnız ayar açıkken,
/// harita gerçekten Kış'tayken (mevsimsel tema dahil), uygulama öndeyken ve
/// "animasyonları kaldır" kapalıyken çizilir. Dokunuşları geçirir.
class SnowfallOverlay extends ConsumerWidget {
  const SnowfallOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(settingsProvider.select((s) => s.snowfall)) &&
        ref.watch(effectiveMapThemeProvider) == MapThemeId.winter &&
        ref.watch(appForegroundProvider) &&
        !MediaQuery.disableAnimationsOf(context);
    if (!on) return const SizedBox.shrink();
    return const IgnorePointer(
      child: RepaintBoundary(child: Snowfall(key: Key('snowfall'))),
    );
  }
}

/// Düşen kar taneleri. Saniyede [fps] kare: harita kendi karesini ayrı
/// çizdiği için kar katmanı 60 yerine 24 karede yeterince akıcı, pil dostu.
class Snowfall extends StatefulWidget {
  const Snowfall({super.key, this.flakes = 48, this.fps = 24, this.seed = 7});

  final int flakes;
  final int fps;

  /// Aynı tohum aynı kar: ekran görüntüleri ve testler belirlenimci.
  final int seed;

  @override
  State<Snowfall> createState() => _SnowfallState();
}

class _SnowfallState extends State<Snowfall> {
  final _tick = ValueNotifier<int>(0);
  final _clock = Stopwatch()..start();
  late final List<SnowFlake> _flakes;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final rnd = math.Random(widget.seed);
    _flakes = [
      for (var i = 0; i < widget.flakes; i++)
        SnowFlake(
          x: rnd.nextDouble(),
          y: rnd.nextDouble(),
          radius: 1.5 + rnd.nextDouble() * 2,
          // Ekran yüksekliğinin saniyede %4–10'u: yavaş, sakin.
          speed: 0.04 + rnd.nextDouble() * 0.06,
          drift: 0.008 + rnd.nextDouble() * 0.02,
          phase: rnd.nextDouble() * math.pi * 2,
        ),
    ];
    _timer = Timer.periodic(
      Duration(microseconds: 1000000 ~/ widget.fps),
      (_) => _tick.value++,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.infinite,
        painter: SnowPainter(
          _flakes,
          () => _clock.elapsedMicroseconds / 1e6,
          repaint: _tick,
        ),
      );
}

class SnowFlake {
  const SnowFlake({
    required this.x,
    required this.y,
    required this.radius,
    required this.speed,
    required this.drift,
    required this.phase,
  });

  /// Başlangıç yeri, ekranın oranı olarak (0–1).
  final double x;
  final double y;
  final double radius;

  /// Saniyede düşülen yükseklik oranı.
  final double speed;

  /// Yana salınım genliği (genişlik oranı).
  final double drift;
  final double phase;

  /// [t] saniyedeki yeri (0–1, aşağı inip yukarıdan yeniden başlar).
  Offset at(double t) {
    final y = (this.y + speed * t) % 1.0;
    final x = (this.x + math.sin(t * 0.8 + phase) * drift) % 1.0;
    return Offset(x, y);
  }
}

class SnowPainter extends CustomPainter {
  SnowPainter(this.flakes, this.seconds, {super.repaint});

  final List<SnowFlake> flakes;
  final double Function() seconds;

  // Kış haritasının zemini çok açık: beyaz tane ince mavi-gri kenarla seçilir.
  static final _fill = Paint()..color = const Color(0xE6FFFFFF);
  static final _edge = Paint()
    ..color = const Color(0x667F9DB8)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.8;

  @override
  void paint(Canvas canvas, Size size) {
    final t = seconds();
    for (final f in flakes) {
      final p = f.at(t);
      // Taneler ekranın biraz dışından girip çıkar (kenarda belirip kaybolmasın).
      final c = Offset(p.dx * size.width, p.dy * (size.height + 20) - 10);
      canvas.drawCircle(c, f.radius, _fill);
      canvas.drawCircle(c, f.radius, _edge);
    }
  }

  @override
  bool shouldRepaint(SnowPainter old) => !identical(old.flakes, flakes);
}
