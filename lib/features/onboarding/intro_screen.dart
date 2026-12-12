import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/app_user.dart';
import '../../state/settings_controller.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/time_format.dart';
import '../settings/language_toggle.dart';

/// İlk açılışta, girişten ÖNCE bir kez gösterilen kaydırmalı karşılama
/// (GELISTIRME_PLANI §4.9, DECISIONS D85): haritadaki arkadaşlar, kontrol
/// sende, buluşma, sonra onay ve izinlere geçiş. Her sayfa tek cümle, büyük
/// çizim, altta ilerleme noktaları. "Atla" ya da son sayfadaki "Başlayalım"
/// `introSeen` ayarını yazar; AuthGate kendiliğinden giriş ekranına geçer.
class IntroScreen extends ConsumerStatefulWidget {
  const IntroScreen({super.key, this.initialPage = 0});

  static const pageCount = 4;

  /// Testler ve ekran görüntüleri için (uygulama hep ilk sayfadan açar).
  final int initialPage;

  @override
  ConsumerState<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends ConsumerState<IntroScreen>
    with SingleTickerProviderStateMixin {
  late final _pages = PageController(initialPage: widget.initialPage);
  late int _page = widget.initialPage;
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
    value: 0.25,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // "Hareketi azalt" açıksa çizimler durağan kalır (erişilebilirlik, D64).
    if (MediaQuery.disableAnimationsOf(context)) {
      _anim.stop();
    } else if (!_anim.isAnimating) {
      _anim.repeat();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _finish() => ref.read(settingsProvider.notifier).setIntroSeen();

  void _next() {
    if (_page >= IntroScreen.pageCount - 1) return _finish();
    _pages.nextPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final last = _page == IntroScreen.pageCount - 1;
    final pages = [
      (l.intro1Title, l.intro1Body, _FriendsArt(_anim)),
      (l.intro2Title, l.intro2Body, _ControlArt(_anim)),
      (l.intro3Title, l.intro3Body, _MeetArt(_anim)),
      (l.intro4Title, l.intro4Body, const _ReadyArt()),
    ];
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
              child: Row(
                children: [
                  const LanguageToggle(),
                  const Spacer(),
                  // Son sayfada "Başlayalım" aynı işi yapar.
                  Visibility(
                    visible: !last,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: TextButton(
                      key: const Key('intro-skip'),
                      onPressed: last ? null : _finish,
                      child: Text(l.introSkip),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                key: const Key('intro-pages'),
                controller: _pages,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  for (final (title, body, art) in pages)
                    _IntroPage(title: title, body: body, art: art),
                ],
              ),
            ),
            _Dots(page: _page, count: IntroScreen.pageCount),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('intro-next'),
                    onPressed: _next,
                    child: Text(last ? l.introStart : l.introNext),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IntroPage extends StatelessWidget {
  const _IntroPage({required this.title, required this.body, required this.art});

  final String title;
  final String body;
  final Widget art;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        Text(body, textAlign: TextAlign.center, style: t.bodyLarge),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) {
        // Yatay ekranda çizim solda, yazı sağda (D70).
        final wide = box.maxWidth > box.maxHeight && box.maxWidth >= 560;
        final side = wide
            ? math.min(box.maxHeight * 0.85, box.maxWidth * 0.42)
            : math.min(box.maxHeight * 0.5, math.min(box.maxWidth - 48, 300.0));
        final picture = ExcludeSemantics(
          child: SizedBox.square(dimension: math.max(side, 120), child: art),
        );
        if (wide) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                picture,
                const SizedBox(width: 24),
                Expanded(
                  child: Center(child: SingleChildScrollView(child: text)),
                ),
              ],
            ),
          );
        }
        // Büyük yazıda (%200) yazı kayar; çizim küçülse de yerinde kalır.
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight - 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [picture, const SizedBox(height: 28), text],
            ),
          ),
        );
      },
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.page, required this.count});

  final int page;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      label: context.l10n.introPage(page + 1, count),
      child: ExcludeSemantics(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < count; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: i == page ? 22 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: i == page ? c.primary : c.outlineVariant,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- çizimler
// Görsel dosyası yok: hepsi widget/CustomPaint, koyu temada da okunur.
// Harita kartı, uygulamadaki harita gibi açık pastel kalır (D77).

const _sample = [
  AppUser(uid: 'intro-a', displayName: 'Ayşe', emoji: '🦊', colorValue: 0xFFFFB5A7),
  AppUser(uid: 'intro-b', displayName: 'Can', emoji: '🐼', colorValue: 0xFFA8DADC),
  AppUser(uid: 'intro-c', displayName: 'Deniz', emoji: '🐸', colorValue: 0xFFCDB4DB),
];

/// Avatar + beyaz halka + yumuşak gölge (haritadaki iğne gibi).
class _Pin extends StatelessWidget {
  const _Pin(this.user, {required this.radius, this.dim = false});

  final AppUser user;
  final double radius;
  final bool dim;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: dim ? 0.35 : 1,
        child: Container(
          padding: EdgeInsets.all(radius * 0.12),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
          child: UserAvatar(user: user, radius: radius),
        ),
      );
}

class _MapCard extends StatelessWidget {
  const _MapCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: CustomPaint(
          painter: _MapPainter(),
          child: Stack(fit: StackFit.expand, children: children),
        ),
      );
}

class _MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFF3EEE4));
    // Park ve su.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s.width * 0.06, s.height * 0.56, s.width * 0.36, s.height * 0.32),
        Radius.circular(s.width * 0.08),
      ),
      Paint()..color = const Color(0xFFCDEBDF),
    );
    final water = Path()
      ..moveTo(s.width * 0.62, s.height)
      ..quadraticBezierTo(s.width * 0.7, s.height * 0.7, s.width, s.height * 0.62)
      ..lineTo(s.width, s.height)
      ..close();
    canvas.drawPath(water, Paint()..color = const Color(0xFFBEE3F8));
    // Yollar.
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = s.width * 0.05
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(0, s.height * 0.38), Offset(s.width, s.height * 0.3), road);
    canvas.drawLine(Offset(s.width * 0.52, 0), Offset(s.width * 0.48, s.height), road);
    canvas.drawPath(
      Path()
        ..moveTo(0, s.height * 0.14)
        ..quadraticBezierTo(s.width * 0.3, s.height * 0.2, s.width * 0.5, s.height * 0.08),
      road..strokeWidth = s.width * 0.03,
    );
  }

  @override
  bool shouldRepaint(_MapPainter old) => false;
}

/// 1) Arkadaşların haritada: avatarlar hafifçe süzülür, ortada "sen" nabzı.
class _FriendsArt extends StatelessWidget {
  const _FriendsArt(this.anim);

  final Animation<double> anim;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final r = w * 0.09;
          const spots = [Offset(0.22, 0.2), Offset(0.7, 0.5), Offset(0.3, 0.68)];
          return _MapCard(
            children: [
              AnimatedBuilder(
                animation: anim,
                builder: (context, _) {
                  final a = anim.value * 2 * math.pi;
                  final pulse = (anim.value * 2) % 1;
                  return Stack(
                    children: [
                      // Sen: mavi nokta + yayılan halka.
                      Positioned(
                        left: w * 0.55 - r * (1 + pulse),
                        top: w * 0.22 - r * (1 + pulse),
                        child: Container(
                          width: 2 * r * (1 + pulse),
                          height: 2 * r * (1 + pulse),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF8DC9EE).withValues(alpha: 0.45 * (1 - pulse)),
                          ),
                        ),
                      ),
                      Positioned(
                        left: w * 0.55 - r * 0.4,
                        top: w * 0.22 - r * 0.4,
                        child: Container(
                          width: r * 0.8,
                          height: r * 0.8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF4A90D9),
                            border: Border.all(color: Colors.white, width: r * 0.14),
                          ),
                        ),
                      ),
                      for (var i = 0; i < _sample.length; i++)
                        Positioned(
                          left: w * spots[i].dx - r,
                          top: w * spots[i].dy - r + math.sin(a + i * 2.1) * r * 0.25,
                          child: _Pin(_sample[i], radius: r),
                        ),
                    ],
                  );
                },
              ),
            ],
          );
        },
      );
}

/// 2) Kontrol sende: süzülen hayalet, bir kişiden gizlenmiş (soluk) avatar.
class _ControlArt extends StatelessWidget {
  const _ControlArt(this.anim);

  final Animation<double> anim;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final c = Theme.of(context).colorScheme;
          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: w * 0.8,
                height: w * 0.8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.primaryContainer.withValues(alpha: 0.6),
                ),
              ),
              AnimatedBuilder(
                animation: anim,
                builder: (context, child) => Transform.translate(
                  offset: Offset(0, math.sin(anim.value * 2 * math.pi) * w * 0.03),
                  child: child,
                ),
                child: Padding(
                  padding: EdgeInsets.only(bottom: w * 0.2),
                  child: Text('👻', style: TextStyle(fontSize: w * 0.32)),
                ),
              ),
              Positioned(
                bottom: w * 0.12,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < _sample.length; i++)
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: w * 0.02),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            _Pin(_sample[i], radius: w * 0.075, dim: i == 1),
                            if (i == 1)
                              Positioned(
                                right: -w * 0.02,
                                bottom: -w * 0.02,
                                child: CircleAvatar(
                                  radius: w * 0.045,
                                  backgroundColor: c.surface,
                                  child: Icon(
                                    Icons.visibility_off,
                                    size: w * 0.055,
                                    color: c.onSurface,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      );
}

/// 3) Buluş: uzun basılan yerde halka yayılır, buluşma iğnesi zıplar,
/// arkadaşlar yaklaşır.
class _MeetArt extends StatelessWidget {
  const _MeetArt(this.anim);

  final Animation<double> anim;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final r = w * 0.075;
          const target = Offset(0.5, 0.46);
          const from = [Offset(0.14, 0.16), Offset(0.84, 0.8)];
          return _MapCard(
            children: [
              AnimatedBuilder(
                animation: anim,
                builder: (context, _) {
                  final v = anim.value;
                  final ring = (v * 1.6).clamp(0.0, 1.0);
                  final drop = math.sin(v * 2 * math.pi).abs();
                  // Arkadaşlar yarı yola kadar gelir, sonra baştan.
                  final walk = Curves.easeInOut.transform(v) * 0.55;
                  return Stack(
                    children: [
                      Positioned(
                        left: w * target.dx - w * 0.16 * ring,
                        top: w * (target.dy + 0.06) - w * 0.16 * ring,
                        child: Container(
                          width: w * 0.32 * ring,
                          height: w * 0.32 * ring,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFE0487A).withValues(alpha: 1 - ring),
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                      // İğnenin ucu halkanın ortasında; hafifçe zıplar.
                      Positioned(
                        left: w * target.dx - w * 0.09,
                        top: w * (target.dy + 0.06) - w * 0.17 - drop * w * 0.04,
                        child: Icon(
                          Icons.location_on,
                          size: w * 0.18,
                          color: const Color(0xFFE0487A),
                          shadows: const [
                            Shadow(color: Color(0x40000000), blurRadius: 6, offset: Offset(0, 2)),
                          ],
                        ),
                      ),
                      for (var i = 0; i < from.length; i++)
                        Positioned(
                          left: w * (from[i].dx + (target.dx - from[i].dx) * walk) - r,
                          top: w * (from[i].dy + (target.dy - from[i].dy) * walk) - r,
                          child: _Pin(_sample[i * 2], radius: r),
                        ),
                    ],
                  );
                },
              ),
            ],
          );
        },
      );
}

/// 4) Hazır mısın: el sıkışma, kilit (onay) ve konum (izin) rozetleri.
class _ReadyArt extends StatelessWidget {
  const _ReadyArt();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final c = Theme.of(context).colorScheme;
          Widget badge(IconData icon) => CircleAvatar(
                radius: w * 0.1,
                backgroundColor: c.secondaryContainer,
                child: Icon(icon, size: w * 0.1, color: c.onSecondaryContainer),
              );
          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: w * 0.8,
                height: w * 0.8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.primaryContainer.withValues(alpha: 0.6),
                ),
              ),
              Text('🤝', style: TextStyle(fontSize: w * 0.34)),
              Positioned(left: w * 0.08, top: w * 0.12, child: badge(Icons.verified_user_outlined)),
              Positioned(right: w * 0.08, bottom: w * 0.12, child: badge(Icons.place_outlined)),
            ],
          );
        },
      );
}
