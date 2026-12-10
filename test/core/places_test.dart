import 'dart:convert';

import 'package:arkada_takip/core/geo/geo.dart';
import 'package:arkada_takip/core/places/external_maps.dart';
import 'package:arkada_takip/core/places/place.dart';
import 'package:arkada_takip/core/places/place_search_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const kadikoy = GeoPoint(40.9905, 29.0290);

Map<String, dynamic> photonFeature(
  String? name,
  double lat,
  double lon, {
  String value = 'fast_food',
  String? street,
  String? house,
  String? district,
  String? city = 'İstanbul',
}) =>
    {
      'type': 'Feature',
      'geometry': {
        'type': 'Point',
        'coordinates': [lon, lat],
      },
      'properties': {
        'name': ?name,
        'osm_key': 'amenity',
        'osm_value': value,
        'street': ?street,
        'housenumber': ?house,
        'district': ?district,
        'city': ?city,
      },
    };

void main() {
  test('arama metni sadeleşir: McDonald\'s = mcdonalds = Mc Donalds', () {
    expect(normalizeSearch("McDonald's"), 'mcdonalds');
    expect(normalizeSearch('Mc Donalds'), 'mcdonalds');
    expect(normalizeSearch('Kadıköy İskelesi'), 'kadikoyiskelesi');
    expect(normalizeSearch('ŞİŞLİ'), 'sisli');
  });

  test('Photon yanıtı ayrıştırılır; adsız yerde adres başlık olur', () {
    final places = PhotonPlaceSearch.parse({
      'features': [
        photonFeature("McDonald's", 40.99, 29.03,
            street: 'Bahariye Cd.', house: '12', district: 'Kadıköy'),
        photonFeature(null, 40.98, 29.02,
            value: 'house', street: 'Moda Cd.', house: '5'),
        photonFeature(null, 40.97, 29.01, value: 'house', city: null),
      ],
    });
    expect(places, hasLength(2));
    expect(places[0].name, "McDonald's");
    expect(places[0].address, 'Bahariye Cd. 12, Kadıköy, İstanbul');
    expect(places[0].emoji, '🍔');
    expect(places[0].point.lat, 40.99);
    expect(places[1].name, 'Moda Cd. 5');
    expect(places[1].address, 'İstanbul');
  });

  test('Photon: önce çevrede (bbox) arar, az sonuçta sınırsız tekrar dener; '
      'sonuçlar yakından uzağa, tekrarlar atılır', () async {
    final calls = <Uri>[];
    final client = MockClient((req) async {
      calls.add(req.url);
      expect(req.headers['User-Agent'], startsWith('Arkada/'));
      final bounded = req.url.queryParameters.containsKey('bbox');
      final features = bounded
          ? [photonFeature("McDonald's", 40.9990, 29.0300)]
          : [
              photonFeature("McDonald's", 41.0500, 29.0100), // uzak
              photonFeature("McDonald's", 40.9990, 29.0300), // aynısı
              photonFeature("McDonald's", 40.9920, 29.0295), // en yakın
            ];
      return http.Response.bytes(
        utf8.encode(jsonEncode({'features': features})),
        200,
      );
    });
    final r = await PhotonPlaceSearch(client: client).search('mcdonalds', near: kadikoy);
    expect(calls, hasLength(2));
    expect(calls.first.queryParameters['lat'], '40.99050');
    expect(calls.first.queryParameters['q'], 'mcdonalds');
    expect(r, hasLength(3));
    expect(r.first.point.lat, 40.9920);
    expect(r.last.point.lat, 41.0500);
  });

  test('Photon hata verirse istisna; boş metinde istek yok', () async {
    var n = 0;
    final client = MockClient((_) async {
      n++;
      return http.Response('busy', 503);
    });
    final s = PhotonPlaceSearch(client: client);
    expect(await s.search('   '), isEmpty);
    expect(n, 0);
    await expectLater(s.search('kafe', near: kadikoy), throwsA(isA<PlaceSearchException>()));
  });

  test('ORS arama: 404 veren adresi atlar, çalışanı hatırlar, Pelias yanıtını ayrıştırır', () async {
    final hosts = <String>[];
    final client = MockClient((req) async {
      hosts.add('${req.url.host}${req.url.path}');
      expect(req.headers['Authorization'], 'KEY');
      if (req.url.path.startsWith('/pelias')) return http.Response('nope', 404);
      return http.Response.bytes(
        utf8.encode(jsonEncode({
          'features': [
            {
              'geometry': {
                'coordinates': [29.03, 40.99],
              },
              'properties': {
                'name': 'Starbucks',
                'label': 'Starbucks, Kadıköy, İstanbul, Türkiye',
                'layer': 'venue',
                'category': ['food', 'cafe'],
              },
            },
          ],
        })),
        200,
      );
    });
    final s = OrsPlaceSearch(apiKey: 'KEY', client: client);
    final r = await s.search('starbucks', near: kadikoy);
    expect(r.single.name, 'Starbucks');
    expect(r.single.address, 'Kadıköy, İstanbul, Türkiye');
    expect(r.single.category, 'food');
    expect(hosts, [
      'api.heigit.org/pelias/v1/search',
      'api.heigit.org/openrouteservice/geocode/search',
    ]);
    await s.search('starbucks', near: kadikoy);
    expect(hosts.last, 'api.heigit.org/openrouteservice/geocode/search');
    expect(hosts, hasLength(3), reason: 'çalışan adres doğrudan kullanılır');
  });

  test('yedekli arama: birincil hata/boş → yedek', () async {
    final failing = PhotonPlaceSearch(
      client: MockClient((_) async => http.Response('x', 500)),
    );
    final s = FallbackPlaceSearch(failing, const DemoPlaceSearch());
    final r = await s.search('starbucks', near: kadikoy);
    expect(r.single.name, 'Starbucks');
  });

  test('demo arama: yakındakiler önce, kategoriyle de bulur', () async {
    const s = DemoPlaceSearch();
    final mc = await s.search('mcdonalds', near: kadikoy);
    expect(mc, hasLength(3));
    final d = [for (final p in mc) haversineMeters(kadikoy, p.point)];
    expect(d, orderedEquals([...d]..sort()));
    expect(d.first, lessThan(500));
    expect((await s.search('park', near: kadikoy)).map((p) => p.name),
        containsAll(['Moda Parkı', 'Yoğurtçu Parkı']));
    expect(await s.search('', near: kadikoy), isEmpty);
  });

  test('Google Maps bağlantıları: toplu taşıma tarifi ve yer', () {
    final u = ExternalMaps.directions(
      origin: kadikoy,
      destination: const GeoPoint(41.0369, 28.985),
    );
    expect(u.host, 'www.google.com');
    expect(u.path, '/maps/dir/');
    expect(u.queryParameters['api'], '1');
    expect(u.queryParameters['travelmode'], 'transit');
    expect(u.queryParameters['origin'], '40.990500,29.029000');
    expect(u.queryParameters['destination'], '41.036900,28.985000');
    final p = ExternalMaps.place(kadikoy);
    expect(p.path, '/maps/search/');
    expect(p.queryParameters['query'], '40.990500,29.029000');
  });

  test('yer simgeleri', () {
    expect(placeEmoji('cafe'), '☕');
    expect(placeEmoji('park'), '🌳');
    expect(placeEmoji('station'), '🚇');
    expect(placeEmoji(null), '📍');
  });
}
