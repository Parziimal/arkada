import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/geo/geo.dart';
import '../../core/location/day_history.dart';
import '../../state/day_history.dart';
import '../../state/places.dart';
import '../../state/settings_controller.dart';
import '../../widgets/time_format.dart';

/// Ayarlar → Bugün (GELISTIRME_PLANI §5.10, D115): günün rotası ve durakları,
/// yalnız bu telefonda, 7 gün. Harita karosu yüklenmez: rota çevrimdışı da
/// çizilir ve görüntülemek için bile ağa bir şey gitmez.
class DayHistoryScreen extends ConsumerStatefulWidget {
  const DayHistoryScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const DayHistoryScreen()),
      );

  @override
  ConsumerState<DayHistoryScreen> createState() => _DayHistoryScreenState();
}

class _DayHistoryScreenState extends ConsumerState<DayHistoryScreen> {
  String? _day;

  String _dayLabel(BuildContext context, String key, String today) {
    final l = context.l10n;
    if (key == today) return l.historyToday;
    final d = DayHistory.parseDay(key);
    if (d == null) return key;
    final t = DayHistory.parseDay(today)!;
    if (t.difference(d).inDays == 1) return l.historyYesterday;
    return MaterialLocalizations.of(context).formatMediumDate(d);
  }

  Future<bool> _confirm(String title, String body, String action) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.cancel)),
          FilledButton(
            key: const Key('history-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _toggle(bool on) async {
    final l = context.l10n;
    final notifier = ref.read(dayHistoryProvider.notifier);
    if (!on && ref.read(dayHistoryProvider).days.isNotEmpty) {
      if (!await _confirm(l.historyOffTitle, l.historyOffBody, l.historyOff)) return;
    }
    HapticFeedback.selectionClick();
    notifier.setEnabled(on);
  }

  Future<void> _clear() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    if (!await _confirm(l.historyClearTitle, l.historyClearBody, l.historyClear)) return;
    ref.read(dayHistoryProvider.notifier).clear();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l.historyDeleted)));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final history = ref.watch(dayHistoryProvider);
    final ghost = ref.watch(settingsProvider.select((s) => s.ghostMode));
    final places = ref.watch(myPlacesProvider);
    final today = DayHistory.dayKey(DateTime.now());
    final days = {today, ...history.dayKeys}.toList()..sort((a, b) => b.compareTo(a));
    final day = days.contains(_day) ? _day! : today;
    final points = history.days[day] ?? const <TrackPoint>[];
    final summary = DayHistory.summarize(points, places);
    final summaryText = l.historySummary(
      formatDistance(summary.distanceM, locale: context.lang),
      summary.stops.length,
    );
    final scheme = Theme.of(context).colorScheme;
    final showDays = history.enabled || history.days.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: Text(l.historyTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(l.historyInfo),
          ),
          Card(
            child: SwitchListTile(
              key: const Key('history-switch'),
              secondary: const Icon(Icons.timeline_rounded),
              title: Text(l.historyKeep),
              subtitle: Text(
                history.enabled && ghost ? l.historyPausedGhost : l.historyKeepDesc,
              ),
              value: history.enabled,
              onChanged: _toggle,
            ),
          ),
          if (showDays) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final k in days)
                  ChoiceChip(
                    key: Key('history-day-$k'),
                    label: Text(_dayLabel(context, k, today)),
                    selected: k == day,
                    onSelected: (_) => setState(() => _day = k),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (points.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(l.historyEmpty, key: const Key('history-empty')),
                ),
              )
            else ...[
              Card(
                clipBehavior: Clip.antiAlias,
                child: Semantics(
                  image: true,
                  label: l.historyRouteLabel(summaryText),
                  child: SizedBox(
                    height: 200,
                    child: CustomPaint(
                      key: const Key('history-sketch'),
                      painter: RouteSketchPainter(
                        points: points,
                        stops: summary.stops,
                        line: scheme.primary,
                        stop: scheme.tertiaryContainer,
                        outline: scheme.onSurface,
                        background: scheme.surfaceContainerHighest,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
                child: Text(
                  summaryText,
                  key: const Key('history-summary'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              for (final (i, stop) in summary.stops.indexed)
                ListTile(
                  key: Key('history-stop-$i'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: ExcludeSemantics(
                    child: Text(stop.place?.emoji ?? '📍', style: const TextStyle(fontSize: 24)),
                  ),
                  title: Text(stop.place == null ? l.historyStop : l.placeName(stop.place!.name)),
                  subtitle: Text(l.historyStopTime(
                    clockTime(context, stop.start),
                    clockTime(context, stop.end),
                    formatDuration(stop.duration.inSeconds.toDouble(), locale: context.lang),
                  )),
                ),
            ],
            if (history.days.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  key: const Key('history-clear'),
                  onPressed: _clear,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: Text(l.historyClear),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Rotanın harita karosu olmadan çizimi: kuzey yukarıda, en-boy oranı
/// korunur. Duraklar daire, başlangıç halka, son nokta dolu nokta.
class RouteSketchPainter extends CustomPainter {
  RouteSketchPainter({
    required this.points,
    required this.stops,
    required this.line,
    required this.stop,
    required this.outline,
    required this.background,
  });

  final List<TrackPoint> points;
  final List<DayStop> stops;
  final Color line;
  final Color stop;
  final Color outline;
  final Color background;

  /// Noktaların ekrandaki yerleri (test için de kullanılır).
  static List<Offset> project(List<GeoPoint> geo, Size size, {double pad = 24}) {
    if (geo.isEmpty) return const [];
    final midLat = geo.map((p) => p.lat).reduce((a, b) => a + b) / geo.length;
    final k = math.max(0.1, math.cos(midLat * math.pi / 180));
    final xs = [for (final p in geo) p.lng * k];
    final ys = [for (final p in geo) p.lat];
    final minX = xs.reduce(math.min), maxX = xs.reduce(math.max);
    final minY = ys.reduce(math.min), maxY = ys.reduce(math.max);
    final w = math.max(1.0, size.width - 2 * pad);
    final h = math.max(1.0, size.height - 2 * pad);
    final spanX = maxX - minX, spanY = maxY - minY;
    final scale = (spanX == 0 && spanY == 0)
        ? 0.0
        : math.min(spanX == 0 ? double.infinity : w / spanX, spanY == 0 ? double.infinity : h / spanY);
    final cx = (minX + maxX) / 2, cy = (minY + maxY) / 2;
    return [
      for (var i = 0; i < geo.length; i++)
        Offset(size.width / 2 + (xs[i] - cx) * scale, size.height / 2 - (ys[i] - cy) * scale),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    if (points.isEmpty) return;
    final all = project([...points.map((p) => p.point), ...stops.map((s) => s.center)], size);
    final xy = all.sublist(0, points.length);
    final path = Path()..moveTo(xy.first.dx, xy.first.dy);
    for (var i = 1; i < xy.length; i++) {
      final d = haversineMeters(points[i - 1].point, points[i].point);
      final secs = points[i].time.difference(points[i - 1].time).inMilliseconds / 1000;
      // GPS sıçraması ya da uçak: çizgi kopar.
      if (secs > 0 && d / secs > DayHistory.maxSpeedMps) {
        path.moveTo(xy[i].dx, xy[i].dy);
      } else {
        path.lineTo(xy[i].dx, xy[i].dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final ring = Paint()
      ..color = outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final c in all.sublist(points.length)) {
      canvas.drawCircle(c, 9, Paint()..color = stop);
      canvas.drawCircle(c, 9, ring);
    }
    canvas.drawCircle(xy.first, 5, Paint()..color = background);
    canvas.drawCircle(xy.first, 5, ring);
    canvas.drawCircle(xy.last, 7, Paint()..color = line);
    canvas.drawCircle(xy.last, 7, ring);
  }

  @override
  bool shouldRepaint(RouteSketchPainter old) =>
      !identical(old.points, points) ||
      old.line != line ||
      old.stop != stop ||
      old.outline != outline ||
      old.background != background;
}
