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
    // Servise tam konum değil, ~1 km'ye yuvarlanmış nokta gider (D56).
    expect(calls.first.queryParameters['lat'], '40.99');
    expect(calls.first.queryParameters['lon'], '29.03');
    expect(calls.first.queryParameters['bbox'], '28.68,40.74,29.38,41.24');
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

  test('kategori (Photon): yazmadan include filtresiyle, önce ~1,5 km; az sonuçta '
      '~5 km; adsızlar atlanır, yakından uzağa', () async {
    final calls = <Uri>[];
    final client = MockClient((req) async {
      calls.add(req.url);
      final wide = calls.length > 1;
      final features = [
        photonFeature('Espressolab', 40.9930, 29.0300, value: 'cafe'),
        photonFeature(null, 40.9910, 29.0291, value: 'cafe', street: 'Moda Cd.'),
        if (wide) photonFeature('Uzak Kahve', 41.0200, 29.0500, value: 'cafe'),
        photonFeature('Fahriye', 40.9912, 29.0292, value: 'cafe'),
      ];
      return http.Response.bytes(utf8.encode(jsonEncode({'features': features})), 200);
    });
    final r = await PhotonPlaceSearch(client: client)
        .nearby(PlaceCategory.cafe, near: kadikoy);
    expect(calls, hasLength(2), reason: 'ilk bölgede 2 adlı kafe (< 3) → genişler');
    final q = calls.first.queryParameters;
    expect(q.containsKey('q'), isFalse);
    expect(q['include'], 'osm.amenity.cafe');
    expect(q['lat'], '40.99');
    expect(q['lon'], '29.03');
    final b = q['bbox']!.split(',').map(double.parse).toList();
    expect(b[0], lessThan(29.03));
    expect(b[2], greaterThan(29.03));
    expect((b[3] - b[1]) * 111000, inInclusiveRange(2900, 3300));
    final wide = calls.last.queryParameters['bbox']!.split(',').map(double.parse).toList();
    expect((wide[3] - wide[1]) * 111000, inInclusiveRange(9800, 11300));
    expect(r.map((p) => p.name), ['Fahriye', 'Espressolab', 'Uzak Kahve']);
  });

  test('kategori (Photon): harita bölgesi verilince yalnız orada, tek istek; '
      'birden çok etiket', () async {
    final calls = <Uri>[];
    final client = MockClient((req) async {
      calls.add(req.url);
      return http.Response.bytes(
        utf8.encode(jsonEncode({
          'features': [
            for (var i = 0; i < 3; i++)
              photonFeature('Yer $i', 41.043 + i * 0.001, 29.005, value: 'restaurant'),
          ],
        })),
        200,
      );
    });
    const area = GeoBounds(41.0300, 28.9900, 41.0550, 29.0200);
    final r = await PhotonPlaceSearch(client: client)
        .nearby(PlaceCategory.food, near: kadikoy, area: area);
    expect(calls, hasLength(1));
    final q = calls.single.queryParameters;
    expect(q['include'], 'osm.amenity.restaurant,osm.amenity.fast_food,osm.amenity.food_court');
    expect(q['bbox'], '28.99,41.03,29.02,41.055');
    expect(q['lat'], '41.04');
    expect(r, hasLength(3));
  });

  test('ORS: odak noktası da kabalaştırılır; kategori için kelimeyle arar', () async {
    final urls = <Uri>[];
    final client = MockClient((req) async {
      urls.add(req.url);
      return http.Response.bytes(
        utf8.encode(jsonEncode({
          'features': [
            {
              'geometry': {
                'coordinates': [29.03, 40.99],
              },
              'properties': {'name': 'Moda Parkı', 'layer': 'venue'},
            },
          ],
        })),
        200,
      );
    });
    final s = OrsPlaceSearch(apiKey: 'KEY', client: client);
    final r = await s.nearby(PlaceCategory.park, near: kadikoy);
    expect(r.single.name, 'Moda Parkı');
    expect(urls.single.queryParameters['text'], 'park');
    expect(urls.single.queryParameters['focus.point.lat'], '40.99');
    expect(urls.single.queryParameters['focus.point.lon'], '29.03');
  });

  test('kategori: yedekli arama ve demo', () async {
    final failing = PhotonPlaceSearch(
      client: MockClient((_) async => http.Response('x', 500)),
    );
    final s = FallbackPlaceSearch(failing, const DemoPlaceSearch());
    final cafes = await s.nearby(PlaceCategory.cafe, near: kadikoy);
    expect(cafes.map((p) => p.name), ['Starbucks', 'Kahve Dünyası']);
    expect(cafes.every(PlaceCategory.cafe.matches), isTrue);
    const demo = DemoPlaceSearch();
    expect((await demo.nearby(PlaceCategory.dessert, near: kadikoy)).single.emoji, '🍰');
    expect((await demo.nearby(PlaceCategory.bar, near: kadikoy)).single.emoji, '🍻');
    // Bölge verilince demo yerleri oraya dizilir.
    final area = GeoBounds.around(const GeoPoint(41.043, 29.005), 1000);
    final there = await demo.nearby(PlaceCategory.park, near: kadikoy, area: area);
    expect(there, hasLength(2));
    expect(haversineMeters(there.first.point, area.center), lessThan(2000));
    for (final c in PlaceCategory.values) {
      expect(c.osmValues.map(placeEmoji), contains(c.emoji), reason: c.name);
      expect(PlaceCategory.byName(c.name), c);
    }
    expect(PlaceCategory.byName('yok'), isNull);
  });

  test('coğrafi bölge: çevre, kabalaştırma, boyut sınırı, eğik haritada odak', () {
    final b = GeoBounds.around(kadikoy, 1000);
    expect(b.contains(kadikoy), isTrue);
    expect(haversineMeters(GeoPoint(b.south, b.center.lng), GeoPoint(b.north, b.center.lng)),
        closeTo(2000, 5));
    expect(coarsePoint(kadikoy), const GeoPoint(40.99, 29.03));
    expect(const GeoBounds(40.98123, 29.01987, 41.00011, 29.04001).coarse(),
        const GeoBounds(40.981, 29.019, 41.001, 29.041));
    // Şehrin tamamını gösteren harita → en çok 12 km'lik kare; tek sokak → en az 1,5 km.
    final city = const GeoBounds(40.8, 28.6, 41.3, 29.4).clampSize();
    expect(haversineMeters(GeoPoint(city.south, city.center.lng),
        GeoPoint(city.north, city.center.lng)), closeTo(12000, 20));
    final street = GeoBounds.around(kadikoy, 100).clampSize();
    expect(haversineMeters(GeoPoint(street.south, street.center.lng),
        GeoPoint(street.north, street.center.lng)), closeTo(1500, 5));
    // Eğik harita: görünen bölge ufka (kuzeye) doğru 8 km uzuyor, kamera
    // güneyde bakıyor → arama kameranın baktığı yerin çevresinde kalır.
    final cam = kadikoy;
    final tilted = GeoBounds(
      offsetMeters(cam, 0, -600).lat,
      offsetMeters(cam, -1500, 0).lng,
      offsetMeters(cam, 0, 8000).lat,
      offsetMeters(cam, 1500, 0).lng,
    );
    final f = tilted.focusedOn(cam);
    expect(f.center.lat, closeTo(cam.lat, 1e-9));
    expect(haversineMeters(GeoPoint(f.south, cam.lng), cam), closeTo(750, 5));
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
