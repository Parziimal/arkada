// D117: sesli yönlendirmede ne zaman ne söylenir.
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/navigation/navigation_session.dart';
import 'package:arkada/core/navigation/voice_guide.dart';
import 'package:arkada/core/routing/route_service.dart';
import 'package:flutter_test/flutter_test.dart';

const _start = GeoPoint(40.9876, 29.0287);

NavigationSnapshot _at(GeoPoint me, RouteStep? step, {bool arrived = false}) =>
    NavigationSnapshot(me: me, nextStep: step, arrived: arrived);

void main() {
  final turn = RouteStep(
    instruction: 'Turn right onto Moda Caddesi',
    distanceM: 200,
    location: offsetMeters(_start, 0, 350),
  );
  final left = RouteStep(
    instruction: 'Turn left',
    distanceM: 100,
    location: offsetMeters(_start, 200, 350),
  );

  test('yürürken: sıraya girince uzaklıkla, 30 m kala yalnız talimat; '
      'her biri bir kez', () {
    final g = VoiceGuide(driving: false);
    final first = g.update(_at(_start, turn))!;
    expect(first.instruction, turn.instruction);
    expect(first.inMeters, closeTo(350, 1));
    expect(g.update(_at(offsetMeters(_start, 0, 100), turn)), isNull);
    final now = g.update(_at(offsetMeters(_start, 0, 325), turn))!;
    expect(now.inMeters, isNull);
    expect(g.update(_at(offsetMeters(_start, 0, 330), turn)), isNull);
    // Sonraki adım: yine önce uzaklıkla.
    final next = g.update(_at(offsetMeters(_start, 20, 350), left))!;
    expect(next.instruction, 'Turn left');
    expect(next.inMeters, closeTo(180, 1));
    // Adım çok yakınken sıraya girerse doğrudan "şimdi".
    final g2 = VoiceGuide(driving: false);
    expect(g2.update(_at(offsetMeters(_start, 0, 340), turn))!.inMeters, isNull);
  });

  test('araçta "şimdi" 150 m kala', () {
    final g = VoiceGuide(driving: true);
    expect(g.update(_at(_start, turn))!.inMeters, isNotNull);
    expect(g.update(_at(offsetMeters(_start, 0, 190), turn)), isNull);
    expect(g.update(_at(offsetMeters(_start, 0, 210), turn))!.inMeters, isNull);
  });

  test('varış bir kez; adım yoksa ya da talimat boşsa sessiz; reset yeniden söyletir', () {
    final g = VoiceGuide(driving: false);
    expect(g.update(_at(_start, null)), isNull);
    expect(
      g.update(_at(_start, RouteStep(instruction: ' ', distanceM: 0, location: offsetMeters(_start, 0, 99)))),
      isNull,
    );
    expect(g.update(_at(_start, turn, arrived: true))!.arrived, isTrue);
    expect(g.update(_at(_start, turn, arrived: true)), isNull);
    expect(g.update(_at(_start, turn))!.instruction, turn.instruction);
    expect(g.update(_at(_start, turn)), isNull);
    g.reset();
    expect(g.update(_at(_start, turn)), isNotNull, reason: 'ses yeniden açılınca');
  });

  test('söylenen uzaklık yuvarlanır', () {
    expect(VoiceGuide.spokenDistance(7), (meters: 10, km: null));
    expect(VoiceGuide.spokenDistance(35), (meters: 40, km: null));
    expect(VoiceGuide.spokenDistance(349), (meters: 350, km: null));
    expect(VoiceGuide.spokenDistance(990), (meters: null, km: 1.0));
    expect(VoiceGuide.spokenDistance(1234), (meters: null, km: 1.2));
    expect(VoiceGuide.spokenDistance(12340), (meters: null, km: 12.3));
  });
}
