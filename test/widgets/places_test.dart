import 'package:arkada_takip/core/geo/geo.dart';
import 'package:arkada_takip/core/places/place.dart';
import 'package:arkada_takip/core/places/place_search_service.dart';
import 'package:arkada_takip/features/places/place_search_screen.dart';
import 'package:arkada_takip/features/places/place_sheet.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:flutter/material.dart';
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
}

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
    expect(find.text('Find places nearby: start typing. Closest results come first.'),
        findsOneWidget);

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
}
