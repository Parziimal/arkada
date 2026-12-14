import 'dart:convert';

import 'package:arkada/core/config/app_config.dart';
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/routing/fallback_route_service.dart';
import 'package:arkada/core/routing/ors_route_service.dart';
import 'package:arkada/core/routing/osrm_route_service.dart';
import 'package:arkada/core/routing/route_service.dart';
import 'package:arkada/core/routing/straight_line_route_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const a = GeoPoint(40.9876, 29.0287);
const b = GeoPoint(40.9900, 29.0300);

final orsBody = {
  'type': 'FeatureCollection',
  'features': [
    {
      'type': 'Feature',
      'geometry': {
        'type': 'LineString',
        'coordinates': [
          [29.0287, 40.9876],
          [29.0290, 40.9890],
          [29.0300, 40.9900],
        ],
      },
      'properties': {
        'summary': {'distance': 320.5, 'duration': 230.0},
        'segments': [
          {
            'steps': [
              {'instruction': 'Kuzeye ilerle', 'distance': 150, 'type': 11, 'way_points': [0, 1]},
              {'instruction': 'Sağa dön', 'distance': 170, 'type': 1, 'way_points': [1, 2]},
            ],
          },
        ],
      },
    },
  ],
};

AppConfig cfg({String ors = '', String provider = 'ors', String osrm = ''}) => AppConfig(
      backend: BackendMode.mock,
      emulatorHost: '',
      orsApiKey: ors,
      osrmBaseUrl: osrm,
      routingProvider: provider,
      tileSource: '',
      firebaseApiKey: '',
      firebaseProjectId: '',
      firebaseMessagingSenderId: '',
      firebaseAndroidAppId: '',
      firebaseIosAppId: '',
      firebaseIosBundleId: '',
      firebaseAuthDomain: '',
    );

void main() {
  test('ORS yanıtı ayrıştırılır', () {
    final r = OrsRouteService.parse(orsBody);
    expect(r.points.length, 3);
    expect(r.points.first, a);
    expect(r.distanceM, 320.5);
    expect(r.durationS, 230);
    expect(r.steps.map((s) => s.instruction), ['Kuzeye ilerle', 'Sağa dön']);
    expect(r.steps.map((s) => s.maneuver), [Maneuver.depart, Maneuver.right]);
    expect(r.approximate, isFalse);
  });

  test('adım okları (D119): ORS türü ve OSRM manevrası', () {
    expect([for (var t = 0; t <= 13; t++) Maneuver.fromOrs(t)], [
      Maneuver.left, Maneuver.right, Maneuver.sharpLeft, Maneuver.sharpRight,
      Maneuver.slightLeft, Maneuver.slightRight, Maneuver.straight,
      Maneuver.roundabout, Maneuver.roundabout, Maneuver.uTurn, Maneuver.arrive,
      Maneuver.depart, Maneuver.keepLeft, Maneuver.keepRight,
    ]);
    expect(Maneuver.fromOrs(null), Maneuver.unknown);
    expect(Maneuver.fromOrs(42), Maneuver.unknown);
    expect(Maneuver.fromOsrm('turn', 'left'), Maneuver.left);
    expect(Maneuver.fromOsrm('end of road', 'sharp right'), Maneuver.sharpRight);
    expect(Maneuver.fromOsrm('fork', 'slight left'), Maneuver.keepLeft);
    expect(Maneuver.fromOsrm('off ramp', 'right'), Maneuver.keepRight);
    expect(Maneuver.fromOsrm('continue', 'uturn'), Maneuver.uTurn);
    expect(Maneuver.fromOsrm('new name', 'straight'), Maneuver.straight);
    expect(Maneuver.fromOsrm('rotary', 'right'), Maneuver.roundabout);
    expect(Maneuver.fromOsrm('arrive', null), Maneuver.arrive);
    expect(Maneuver.fromOsrm('notification', null), Maneuver.unknown);
  });

  test('ORS isteği anahtar ve profil ile gönderilir', () async {
    late http.Request captured;
    final client = MockClient((req) async {
      captured = req;
      return http.Response.bytes(utf8.encode(jsonEncode(orsBody)), 200);
    });
    final svc = OrsRouteService(apiKey: 'KEY', client: client);
    final r = await svc.route(a, b, TravelMode.walking);
    expect(captured.url.host, 'api.heigit.org');
    expect(captured.url.path, '/openrouteservice/v2/directions/foot-walking/geojson');
    expect(captured.headers['Authorization'], 'KEY');
    final body = jsonDecode(captured.body) as Map<String, dynamic>;
    expect(body['coordinates'], [
      [a.lng, a.lat],
      [b.lng, b.lat],
    ]);
    expect(r.provider, 'ors');
  });

  test('ORS adresi sondaki / ile verilse de yol doğru kurulur', () async {
    late Uri url;
    final client = MockClient((req) async {
      url = req.url;
      return http.Response.bytes(utf8.encode(jsonEncode(orsBody)), 200);
    });
    final svc = OrsRouteService(
      apiKey: 'K',
      client: client,
      baseUrl: 'https://ors.example.com/ors/',
    );
    await svc.route(a, b, TravelMode.driving);
    expect(url.toString(), 'https://ors.example.com/ors/v2/directions/driving-car/geojson');
  });

  test('ORS hata verirse fallback düz çizgiye düşer', () async {
    final client = MockClient((_) async => http.Response('quota', 403));
    final svc = FallbackRouteService(OrsRouteService(apiKey: 'K', client: client));
    final r = await svc.route(a, b, TravelMode.driving);
    expect(r.provider, 'straight');
    expect(r.approximate, isTrue);
    expect(r.points, [a, b]);
  });

  test('düz çizgi: mesafe * sapma katsayısı, süre = mesafe / hız', () async {
    final r = await const StraightLineRouteService().route(a, b, TravelMode.walking);
    final d = haversineMeters(a, b) * StraightLineRouteService.detourFactor;
    expect(r.distanceM, closeTo(d, 0.001));
    expect(r.durationS, closeTo(d / TravelMode.walking.averageSpeedMps, 0.001));
  });

  test('OSRM yanıtı ayrıştırılır', () {
    final r = OsrmRouteService.parse({
      'code': 'Ok',
      'routes': [
        {
          'distance': 400,
          'duration': 300,
          'geometry': {
            'coordinates': [
              [29.0287, 40.9876],
              [29.0300, 40.9900],
            ],
          },
          'legs': [
            {
              'steps': [
                {
                  'distance': 400,
                  'name': 'Moda Cd.',
                  'maneuver': {'type': 'depart', 'location': [29.0287, 40.9876]},
                },
              ],
            },
          ],
        },
      ],
    });
    expect(r.distanceM, 400);
    expect(r.steps.single.instruction, 'depart Moda Cd.');
    expect(r.steps.single.maneuver, Maneuver.depart);
  });

  test('yapılandırmaya göre servis seçimi', () {
    expect(createRouteService(cfg()), isA<StraightLineRouteService>());
    expect(createRouteService(cfg(ors: 'k')), isA<FallbackRouteService>());
    expect(
      (createRouteService(cfg(provider: 'osrm', osrm: 'https://x')) as FallbackRouteService)
          .primary,
      isA<OsrmRouteService>(),
    );
    expect(createRouteService(cfg(ors: 'k', provider: 'straight')),
        isA<StraightLineRouteService>());
  });

  test('remainingFrom rota üzerindeki ilerlemeyi hesaplar', () {
    final r = OrsRouteService.parse(orsBody);
    final atStart = r.remainingFrom(a);
    final atMiddle = r.remainingFrom(r.points[1]);
    expect(atMiddle.distanceM, lessThan(atStart.distanceM));
    expect(r.remainingFrom(b).distanceM, closeTo(0, 1));
  });

  test('ORS alternatif rotalar: hepsi ayrıştırılır, istek alternative_routes içerir', () async {
    final first = (orsBody['features']! as List<dynamic>)[0];
    final second = jsonDecode(jsonEncode(first)) as Map<String, dynamic>;
    (second['properties'] as Map<String, dynamic>)['summary'] = {
      'distance': 400.0,
      'duration': 300.0,
    };
    late Map<String, dynamic> sent;
    final client = MockClient((req) async {
      sent = jsonDecode(req.body) as Map<String, dynamic>;
      return http.Response.bytes(
        utf8.encode(jsonEncode({
          'type': 'FeatureCollection',
          'features': [first, second],
        })),
        200,
      );
    });
    final svc = OrsRouteService(apiKey: 'K', client: client);
    final all = await svc.routes(a, b, TravelMode.walking);
    expect(all, hasLength(2));
    expect(all[0].distanceM, 320.5);
    expect(all[1].distanceM, 400.0);
    expect(sent['alternative_routes'], {
      'target_count': 3,
      'weight_factor': 1.6,
      'share_factor': 0.6,
    });
  });

  test('ORS alternatif isteğini reddederse tek rota istenir', () async {
    final bodies = <Map<String, dynamic>>[];
    final client = MockClient((req) async {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      bodies.add(body);
      if (body.containsKey('alternative_routes')) {
        return http.Response('{"error":{"code":2004}}', 400);
      }
      return http.Response.bytes(utf8.encode(jsonEncode(orsBody)), 200);
    });
    final all = await OrsRouteService(apiKey: 'K', client: client)
        .routes(a, b, TravelMode.driving);
    expect(all, hasLength(1));
    expect(bodies, hasLength(2));
    expect(bodies.last.containsKey('alternative_routes'), isFalse);
  });

  test('yedekli servis: alternatifler de düz çizgiye düşer; destek yoksa tek rota', () async {
    final failing = FallbackRouteService(
      OrsRouteService(
        apiKey: 'K',
        client: MockClient((_) async => http.Response('quota', 403)),
      ),
    );
    final r = await failing.routes(a, b, TravelMode.walking);
    expect(r.single.provider, 'straight');
    final single = await routeOptions(
      const StraightLineRouteService(),
      a,
      b,
      TravelMode.walking,
    );
    expect(single, hasLength(1));
  });
}
