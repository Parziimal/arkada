import 'dart:convert';

import 'package:arkada_takip/core/config/app_config.dart';
import 'package:arkada_takip/core/geo/geo.dart';
import 'package:arkada_takip/core/routing/fallback_route_service.dart';
import 'package:arkada_takip/core/routing/ors_route_service.dart';
import 'package:arkada_takip/core/routing/osrm_route_service.dart';
import 'package:arkada_takip/core/routing/route_service.dart';
import 'package:arkada_takip/core/routing/straight_line_route_service.dart';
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
              {'instruction': 'Kuzeye ilerle', 'distance': 150, 'way_points': [0, 1]},
              {'instruction': 'Sağa dön', 'distance': 170, 'way_points': [1, 2]},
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
    expect(r.approximate, isFalse);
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
}
