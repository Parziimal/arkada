// D120: yer kartında açılış saatleri (OSM opening_hours, Overpass).
import 'dart:convert';

import 'package:arkada/core/places/opening_hours.dart';
import 'package:arkada/core/places/opening_hours_service.dart';
import 'package:arkada/core/places/place_search_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// 14 Aralık 2026 Pazartesi.
DateTime mon(int h, [int m = 0]) => DateTime(2026, 12, 14, h, m);
DateTime day(int weekday, int h, [int m = 0]) => DateTime(2026, 12, 13 + weekday, h, m);

void main() {
  test('Pazartesi gerçekten 14 Aralık', () => expect(mon(0).weekday, DateTime.monday));

  test('her gün aynı saat; açıkken kapanış, kapalıyken açılış', () {
    final h = OpeningHours.parse('Mo-Su 08:00-23:00')!;
    expect(h.stateAt(mon(12)), (open: true, change: mon(23)));
    expect(h.stateAt(mon(7, 59)), (open: false, change: mon(8)));
    expect(h.stateAt(mon(23)), (open: false, change: mon(8).add(const Duration(days: 1))));
    // Gün yazılmamış kural her güne uyar; boşluklu yazım da olur.
    expect(OpeningHours.parse('08:00 - 23:00')!.stateAt(day(7, 22)),
        (open: true, change: day(7, 23)));
  });

  test('7/24 ve tam gün: değişim yok', () {
    expect(OpeningHours.parse('24/7')!.stateAt(mon(3)), (open: true, change: null));
    expect(OpeningHours.parse('Mo-Su 00:00-24:00')!.stateAt(day(7, 23, 59)),
        (open: true, change: null));
  });

  test('gece yarısını aşan saat ve Pazar gecesinden Pazartesiye taşma', () {
    final bar = OpeningHours.parse('Mo-Su 18:00-02:00')!;
    expect(bar.stateAt(mon(1)), (open: true, change: mon(2)), reason: 'Pazar gecesinden');
    expect(bar.stateAt(mon(20)), (open: true, change: mon(2).add(const Duration(days: 1))));
    expect(bar.stateAt(mon(3)), (open: false, change: mon(18)));
  });

  test('gün listeleri, öğle arası, kapalı gün, sonraki kural ezer', () {
    final h = OpeningHours.parse('Mo-Fr 09:00-12:00,13:00-18:00; Sa 10:00-14:00; Su off')!;
    expect(h.stateAt(mon(12, 30)), (open: false, change: mon(13)));
    expect(h.stateAt(day(5, 17)), (open: true, change: day(5, 18)));
    expect(h.stateAt(day(6, 15)), (open: false, change: day(8, 9)), reason: 'Pazar kapalı');
    final over = OpeningHours.parse('Mo-Su 08:00-22:00; Su 10:00-16:00')!;
    expect(over.stateAt(day(7, 9)), (open: false, change: day(7, 10)));
    // Virgülle eklenen kural ve tatil öğesi.
    final comma = OpeningHours.parse('Mo-Fr 08:00-20:00, Sa,Su,PH 10:00-18:00; PH off')!;
    expect(comma.stateAt(day(6, 9)), (open: false, change: day(6, 10)));
    // Hafta sonunu saran aralık.
    final wrap = OpeningHours.parse('Fr-Mo 10:00-20:00')!;
    expect(wrap.stateAt(day(3, 12)), (open: false, change: day(5, 10)));
    expect(wrap.stateAt(mon(11)), (open: true, change: mon(20)));
  });

  test('hiç açılmıyorsa değişim yok', () {
    expect(OpeningHours.parse('off')!.stateAt(mon(12)), (open: false, change: null));
  });

  test('desteklenmeyen biçimde null: yanlış "açık" yazmaktansa hiç', () {
    for (final raw in [
      null,
      '',
      'sunrise-sunset',
      'Mo-Fr',
      'Jan-Mar Mo-Fr 08:00-17:00',
      'Mo-Fr 08:00+',
      'Mo-Fr 25:00-26:00',
      'Xx 08:00-10:00',
      'Mo-Fr 08:00-17:00 "telefonla"',
      'by appointment',
    ]) {
      expect(OpeningHours.parse(raw), isNull, reason: '$raw');
    }
  });

  test('Overpass: yalnız OSM kimliği sorulur; yanıt ayrıştırılır, saklanır', () async {
    expect(OverpassOpeningHours.query('N2433367014'),
        '[out:json][timeout:5];node(2433367014);out tags;');
    expect(OverpassOpeningHours.query('W12'), '[out:json][timeout:5];way(12);out tags;');
    expect(OverpassOpeningHours.query('R7'), '[out:json][timeout:5];relation(7);out tags;');
    expect(OverpassOpeningHours.query('X1'), isNull);
    expect(OverpassOpeningHours.query('N1;out'), isNull);

    final asked = <Uri>[];
    var fail = false;
    final svc = OverpassOpeningHours(
      client: MockClient((req) async {
        asked.add(req.url);
        if (fail) return http.Response('busy', 429);
        return http.Response(
          jsonEncode({
            'elements': [
              {
                'type': 'node',
                'id': 1,
                'tags': {'name': 'Kafe', 'opening_hours': 'Mo-Su 08:00-23:00'},
              },
            ],
          }),
          200,
        );
      }),
    );
    expect(await svc.fetch('N1'), 'Mo-Su 08:00-23:00');
    expect(asked.single.queryParameters['data'], '[out:json][timeout:5];node(1);out tags;');
    expect(asked.single.queryParameters.keys, ['data'], reason: 'konum ya da arama gitmez');
    expect(await svc.fetch('N1'), 'Mo-Su 08:00-23:00');
    expect(asked, hasLength(1), reason: 'saklanan yanıt');
    fail = true;
    expect(await svc.fetch('N2'), isNull);
    fail = false;
    expect(await svc.fetch('N2'), 'Mo-Su 08:00-23:00', reason: 'hata saklanmaz');
    expect(OverpassOpeningHours.parse({'elements': [{'tags': {'name': 'x'}}]}), isNull);
    expect(await OverpassOpeningHours(client: MockClient((_) async => throw Exception('ağ yok')))
        .fetch('N3'), isNull);
  });

  test('Photon: yalnız dükkân/kafe gibi yerlerde OSM kimliği tutulur', () {
    Map<String, dynamic> f(String key, String type, int id) => {
          'geometry': {
            'coordinates': [29.0, 41.0],
          },
          'properties': {'name': 'x', 'osm_key': key, 'osm_value': 'v', 'osm_type': type, 'osm_id': id},
        };
    final places = PhotonPlaceSearch.parse({
      'features': [f('amenity', 'N', 5), f('shop', 'W', 6), f('place', 'R', 7), f('highway', 'W', 8)],
    });
    expect(places.map((p) => p.osmRef), ['N5', 'W6', null, null]);
  });
}
