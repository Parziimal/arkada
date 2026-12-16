// D148: arama çubuğunda örnek marka yerine en sık yol tarifi alınan yer.
// Sayaç hesaba bağlı, yalnız telefonda.
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/features/places/place_search_screen.dart';
import 'package:arkada/state/frequent_places.dart';
import 'package:arkada/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/helpers.dart';

const _near = GeoPoint(40.9876, 29.0287);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  test('bozuk kayıt yok sayılır', () {
    expect(FrequentPlaces.decode(null), isEmpty);
    expect(FrequentPlaces.decode('{bozuk'), isEmpty);
    expect(FrequentPlaces.decode('[1,2]'), isEmpty);
    expect(FrequentPlaces.decode('{"Kafe":2,"x":"y","Park":0}'), {'Kafe': 2});
  });

  testWidgets('en sık yer: sayaç, eşitlikte son kullanılan; arama ekranında tek '
      'dokunuş; hesap silinince gider', (tester) async {
    final env = await TestEnv.create(locale: 'tr');
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        return const PlaceSearchScreen(near: _near);
      }),
      locale: 'tr',
    ));
    await _settle(tester);
    expect(ref.read(topPlaceProvider), isNull);
    expect(find.byKey(const Key('frequent-place')), findsNothing);
    expect(find.text('Yer ya da adres ara'), findsOneWidget);

    final places = ref.read(frequentPlacesProvider.notifier);
    places.record('Moda Kahvecisi');
    places.record('Yoğurtçu Parkı');
    places.record('moda kahvecisi ');
    expect(ref.read(frequentPlacesProvider), {'Yoğurtçu Parkı': 1, 'moda kahvecisi': 2});
    expect(ref.read(topPlaceProvider), 'moda kahvecisi');
    places.record('Yoğurtçu Parkı');
    expect(ref.read(topPlaceProvider), 'Yoğurtçu Parkı', reason: 'eşitlikte son kullanılan');
    await _settle(tester);

    expect(find.byKey(const Key('frequent-place')), findsOneWidget);
    expect(find.text('En sık gittiğin'), findsOneWidget);
    // Telefonda, hesaba bağlı.
    expect(env.prefs.getString(FrequentPlaces.keyFor('u_demo')), contains('Yoğurtçu Parkı'));

    await FrequentPlaces.forget(env.prefs, 'u_demo');
    expect(env.prefs.getString(FrequentPlaces.keyFor('u_demo')), isNull);
  });

  testWidgets('en çok 30 yer; dolunca en az kullanılan düşer', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(Consumer(builder: (context, r, _) {
      ref = r;
      return Text(r.watch(currentUidProvider) ?? '-');
    })));
    await _settle(tester);
    final places = ref.read(frequentPlacesProvider.notifier);
    places.record('Sık');
    places.record('Sık');
    for (var i = 0; i < 35; i++) {
      places.record('Yer $i');
    }
    final m = ref.read(frequentPlacesProvider);
    expect(m.length, FrequentPlaces.maxEntries);
    expect(m['Sık'], 2);
    expect(ref.read(topPlaceProvider), 'Sık');
  });
}
