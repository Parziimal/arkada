import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/places/opening_hours_service.dart';
import 'package:arkada/core/places/place.dart';
import 'package:arkada/core/places/place_search_service.dart';
import 'package:arkada/features/places/place_search_screen.dart';
import 'package:arkada/features/places/place_sheet.dart';
import 'package:arkada/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const near = GeoPoint(40.9905, 29.0290);

class _Failing implements PlaceSearchService {
  int calls = 0;
  @override
  String get name => 'failing';
  @override
  Future<List<Place>> search(String query, {GeoPoint? near, int limit = 15}) async {
    calls++;
    throw PlaceSearchException('offline');
  }

  @override
  Future<List<Place>> nearby(
    PlaceCategory category, {
    required GeoPoint near,
    GeoBounds? area,
    int limit = 20,
  }) async {
    calls++;
    throw PlaceSearchException('offline');
  }
}

/// Hangi merkez ve bölgeyle arandığını kaydeden demo servisi.
class _Recording extends DemoPlaceSearch {
  final calls = <(String, GeoPoint?, GeoBounds?)>[];

  @override
  Future<List<Place>> search(String query, {GeoPoint? near, int limit = 15}) {
    calls.add((query, near, null));
    return super.search(query, near: near, limit: limit);
  }

  @override
  Future<List<Place>> nearby(
    PlaceCategory category, {
    required GeoPoint near,
    GeoBounds? area,
    int limit = 20,
  }) {
    calls.add((category.name, near, area));
    return super.nearby(category, near: near, area: area, limit: limit);
  }
}

/// Beşiktaş: Kadıköy'deki konumdan ≈ 5 km; başka semtte buluşma planı.
const besiktas = GeoPoint(41.0430, 29.0050);
final besiktasArea = GeoBounds.around(besiktas, 1200);

/// PlaceSearchScreen'i açan ve dönen sonucu tutan basit sayfa.
class _Host<T> extends StatefulWidget {
  const _Host({required this.page});
  final Widget page;
  @override
  State<_Host<T>> createState() => _HostState<T>();
}

class _HostState<T> extends State<_Host<T>> {
  T? result;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('result: $result', key: const Key('host-result')),
              TextButton(
                key: const Key('host-open'),
                onPressed: () async {
                  final r = await Navigator.of(context)
                      .push<T>(MaterialPageRoute(builder: (_) => widget.page));
                  setState(() => result = r);
                },
                child: const Text('open'),
              ),
            ],
          ),
        ),
      );
}

void main() {
  testWidgets('yer arama: yazınca yakındakiler mesafeyle listelenir, seçilen döner',
      (tester) async {
    final env = await TestEnv.create();
    await tester.pumpWidget(env.wrap(const _Host<Place>(
      page: PlaceSearchScreen(near: near, debounce: Duration(milliseconds: 10)),
    )));
    await tester.tap(find.byKey(const Key('host-open')));
    await tester.pumpAndSettle();
    expect(find.text('Find places nearby: type, or pick a kind above. Closest results come first.'),
        findsOneWidget);
    // Konum ve harita merkezi aynı yerdeyse "Yakınımda/Haritada" seçimi yok.
    expect(find.byKey(const Key('scope-map')), findsNothing);

    await tester.enterText(find.byKey(const Key('place-search-field')), "mcdonald's");
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(find.text("McDonald's"), findsNWidgets(3));
    // En yakın en üstte: Bahariye Cd. (≈ 400 m).
    final first = find.byKey(const Key('place-result-0'));
    expect(find.descendant(of: first, matching: find.text('Bahariye Cd. 12')), findsOneWidget);
    expect(find.descendant(of: first, matching: find.textContaining('m')), findsWidgets);

    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(find.textContaining("result: Place(McDonald's"), findsOneWidget);
  });

  testWidgets('son aramalar: seçince kaydedilir (en yenisi üstte), dokununca yeniden arar, temizlenir',
      (tester) async {
    final env = await TestEnv.create();
    await env.prefs.setStringList('recentPlaceSearches', ['Moda']);
    await tester.pumpWidget(env.wrap(const _Host<Place>(
      page: PlaceSearchScreen(near: near, debounce: Duration(milliseconds: 10)),
    )));
    await tester.tap(find.byKey(const Key('host-open')));
    await tester.pumpAndSettle();
    expect(find.text('Recent searches'), findsOneWidget);
    expect(find.byKey(const Key('recent-0')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('place-search-field')), "mcdonald's");
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(find.text('Recent searches'), findsNothing);
    await tester.tap(find.byKey(const Key('place-result-0')));
    await tester.pumpAndSettle();
    expect(env.prefs.getStringList('recentPlaceSearches'), ["mcdonald's", 'Moda']);

    await tester.tap(find.byKey(const Key('host-open')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byKey(const Key('recent-0')), matching: find.text("mcdonald's")),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('recent-0')));
    await tester.pumpAndSettle();
    expect(find.text("McDonald's"), findsNWidgets(3));

    await tester.enterText(find.byKey(const Key('place-search-field')), '');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('recent-clear')));
    await tester.pumpAndSettle();
    expect(find.text('Recent searches'), findsNothing);
    expect(env.prefs.getStringList('recentPlaceSearches'), isNull);
  });

  testWidgets('yer arama: sonuç yoksa açıklama',
      (tester) async {
    final env = await TestEnv.create();
    await tester.pumpWidget(env.wrap(const _Host<Place>(
      page: PlaceSearchScreen(near: near, debounce: Duration(milliseconds: 10)),
    )));
    await tester.tap(find.byKey(const Key('host-open')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('place-search-field')), 'zzzz yok');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(find.text('No results. Try another word.'), findsOneWidget);
  });

  testWidgets('yer arama: hata olursa açıklama + tekrar dene', (tester) async {
    final env = await TestEnv.create();
    final failing = _Failing();
    await tester.pumpWidget(env.wrap(
      const _Host<Place>(
        page: PlaceSearchScreen(near: near, debounce: Duration(milliseconds: 10)),
      ),
      overrides: [placeSearchProvider.overrideWithValue(failing)],
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('host-open')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('place-search-field')), 'kafe');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(find.text('Search failed. Check your internet connection.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(failing.calls, 2);
  });

  testWidgets('yer kartı: ad, adres ve işlemler; "Yol tarifi" seçimi döner',
      (tester) async {
    final env = await TestEnv.create();
    const place = Place(
      name: 'Moda Parkı',
      point: near,
      category: 'park',
      address: 'Moda, Kadıköy',
    );
    await tester.pumpWidget(env.wrap(const _Host<PlaceAction>(
      page: Scaffold(body: PlaceSheet(place: place)),
    )));
    await tester.tap(find.byKey(const Key('host-open')));
    await tester.pumpAndSettle();
    expect(find.text('Moda Parkı'), findsOneWidget);
    expect(find.text('Moda, Kadıköy'), findsOneWidget);
    expect(find.text('🌳'), findsOneWidget);
    expect(find.text('Set up a meetup here'), findsOneWidget);
    expect(find.text('Open in Google Maps'), findsOneWidget);
    await tester.tap(find.byKey(const Key('place-directions')));
    await tester.pumpAndSettle();
    expect(find.text('result: PlaceAction.directions'), findsOneWidget);
  });

  testWidgets('yer kartı: açılış saati satırı (D120); bilinmeyen biçimde ve adreste yok',
      (tester) async {
    final env = await TestEnv.create();
    final hours = _Hours();
    Future<void> show(Place place) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(env.wrap(
        Scaffold(body: PlaceSheet(place: place)),
        overrides: [openingHoursServiceProvider.overrideWithValue(hours)],
      ));
      await tester.pumpAndSettle();
    }

    const cafe = Place(name: 'Kafe', point: near, category: 'cafe', osmRef: 'N1');
    hours.value = '24/7';
    await show(cafe);
    expect(find.text('🟢 Open 24/7'), findsOneWidget);
    expect(hours.asked, ['N1']);

    hours.value = 'off';
    await show(const Place(name: 'Kapalı', point: near, category: 'cafe', osmRef: 'N2'));
    expect(find.text('🔴 Closed'), findsOneWidget);

    hours.value = 'sunrise-sunset';
    await show(const Place(name: 'Park', point: near, category: 'park', osmRef: 'W3'));
    expect(find.byKey(const Key('place-hours')), findsNothing);

    await show(const Place(name: 'Bahariye Cd. 12', point: near, category: 'house'));
    expect(find.byKey(const Key('place-hours')), findsNothing);
    expect(hours.asked, ['N1', 'N2', 'W3'], reason: 'adres için sorulmaz');

    // Açık ya da kapalı, saatiyle (ne zaman çalışırsa çalışsın).
    hours.value = 'Mo-Su 08:00-23:00';
    await show(const Place(name: 'Kafe 2', point: near, category: 'cafe', osmRef: 'N4'));
    expect(find.textContaining(RegExp(r'^(🟢 Open · closes|🟠 Closing soon ·|🔴 Closed · opens)')),
        findsOneWidget);
  });

  testWidgets('kategori: ☕ Kafe yazmadan yakındaki kafeleri listeler; '
      'tekrar dokununca kapanır, yazınca kategori bırakılır', (tester) async {
    final env = await TestEnv.create();
    final svc = _Recording();
    await tester.pumpWidget(env.wrap(
      const _Host<Place>(
        page: PlaceSearchScreen(near: near, debounce: Duration(milliseconds: 10)),
      ),
      overrides: [placeSearchProvider.overrideWithValue(svc)],
    ));
    await tester.tap(find.byKey(const Key('host-open')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('category-cafe')));
    await tester.pumpAndSettle();
    expect(svc.calls.single, ('cafe', near, null));
    expect(find.text('Starbucks'), findsOneWidget);
    expect(find.text('Kahve Dünyası'), findsOneWidget);
    expect(find.text("McDonald's"), findsNothing);
    final first = find.byKey(const Key('place-result-0'));
    expect(find.descendant(of: first, matching: find.text('☕')), findsOneWidget);

    // Başka kategori: önceki sonuçların yerine.
    await tester.tap(find.byKey(const Key('category-bar')));
    await tester.pumpAndSettle();
    expect(find.text('Arka Oda'), findsOneWidget);
    expect(find.text('Starbucks'), findsNothing);
    // Aynı çipe tekrar: kapanır, giriş metni geri gelir.
    await tester.tap(find.byKey(const Key('category-bar')));
    await tester.pumpAndSettle();
    expect(find.text('Arka Oda'), findsNothing);
    expect(find.textContaining('pick a kind above'), findsOneWidget);

    // Kategori seçiliyken yazmak kategoriyi bırakır, metinle arar.
    await tester.tap(find.byKey(const Key('category-park')));
    await tester.pumpAndSettle();
    expect(find.text('Moda Parkı'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('place-search-field')), 'sinema');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(svc.calls.last.$1, 'sinema');
    expect(find.text('Sinema Rexx'), findsOneWidget);
    expect(find.text('Moda Parkı'), findsNothing);
    final park = tester.widget<FilterChip>(find.byKey(const Key('category-park')));
    expect(park.selected, isFalse);

    // Kategori sonucundan seçmek "son aramalar"a kategori adı yazmaz.
    await tester.tap(find.byKey(const Key('category-cafe')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place-result-0')));
    await tester.pumpAndSettle();
    expect(find.textContaining('result: Place(Starbucks'), findsOneWidget);
    expect(env.prefs.getStringList('recentPlaceSearches'), isNull);
  });

  testWidgets('harita başka semtteyse arama orada yapılır; "Yakınımda" ile '
      'konumuma döner, sonuç aynı seçimle tekrarlanır', (tester) async {
    final env = await TestEnv.create();
    final svc = _Recording();
    await tester.pumpWidget(env.wrap(
      _Host<Place>(
        page: PlaceSearchScreen(
          near: near,
          mapCenter: besiktas,
          mapArea: besiktasArea,
          debounce: const Duration(milliseconds: 10),
        ),
      ),
      overrides: [placeSearchProvider.overrideWithValue(svc)],
    ));
    await tester.tap(find.byKey(const Key('host-open')));
    await tester.pumpAndSettle();
    expect(find.text('In map area'), findsOneWidget);
    expect(tester.widget<ChoiceChip>(find.byKey(const Key('scope-map'))).selected, isTrue);

    await tester.tap(find.byKey(const Key('category-cafe')));
    await tester.pumpAndSettle();
    expect(svc.calls.last, ('cafe', besiktas, besiktasArea));
    // Demo kafeleri Beşiktaş'ta; mesafe yine benden (≈ 5-6 km) yazılır.
    expect(find.textContaining(RegExp(r'^\d+(\.\d)? km$')), findsWidgets);

    await tester.tap(find.byKey(const Key('scope-near')));
    await tester.pumpAndSettle();
    expect(svc.calls.last, ('cafe', near, null));
    expect(find.textContaining(RegExp(r'^\d+ m$')), findsWidgets);

    // Metin aramasında da seçili merkez kullanılır.
    await tester.tap(find.byKey(const Key('scope-map')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('place-search-field')), 'starbucks');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(svc.calls.last, ('starbucks', besiktas, null));
  });
}

class _Hours implements OpeningHoursService {
  String? value;
  final asked = <String>[];

  @override
  Future<String?> fetch(String osmRef) async {
    asked.add(osmRef);
    return value;
  }
}
