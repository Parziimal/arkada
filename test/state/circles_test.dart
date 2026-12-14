// D124: arkadaş çemberleri yalnız telefonda; liste ve harita süzgeci, toplu
// paylaşım.
import 'dart:convert';

import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/data/models/friend_circle.dart';
import 'package:arkada/features/friends/circles_screen.dart';
import 'package:arkada/features/friends/friends_screen.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/features/map/map_layers.dart';
import 'package:arkada/state/circles.dart';
import 'package:arkada/state/providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show MapLibrePlatform;
import 'package:material_ui/material_ui.dart';

import '../widgets/fake_map_platform.dart';
import '../widgets/helpers.dart';

class _Quiet implements LocationSource {
  @override
  Future<LocationAccess> checkAccess() async => LocationAccess.whileInUse;
  @override
  Future<LocationAccess> requestAccess({bool background = false}) async =>
      LocationAccess.whileInUse;
  @override
  Future<void> openSettings() async {}
  @override
  Future<void> openLocationSettings() async {}
  @override
  Future<LocationSample?> current() async => null;
  @override
  Stream<LocationSample> samples({
    required bool background,
    required int distanceFilterM,
    required String notificationTitle,
    required String notificationText,
  }) =>
      const Stream.empty();
}

Future<void> _settle(WidgetTester tester, [int rounds = 8]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(rootBundle.clear);

  test('kayıt biçimi: gidip gelir; bozuk kayıt boş liste', () {
    const c = FriendCircle(id: 'c1', name: 'Aile', emoji: '👪', members: {'u_b', 'u_a'});
    final back = decodeCircles(encodeCircles([c]));
    expect(back, hasLength(1));
    expect(back.single.id, 'c1');
    expect(back.single.name, 'Aile');
    expect(back.single.emoji, '👪');
    expect(back.single.members, {'u_a', 'u_b'});
    expect(jsonDecode(encodeCircles([c]))[0]['members'], ['u_a', 'u_b'], reason: 'sıralı');
    expect(decodeCircles('{bozuk'), isEmpty);
    expect(decodeCircles('{"a":1}'), isEmpty);
    expect(decodeCircles('[{"id":"x"},{"id":"c2","name":"Okul","emoji":"🎓"}]').single.id, 'c2');
    expect(decodeCircles(null), isEmpty);
  });

  test('ad kırpılır, boş ad ve 11. çember eklenmez; hesap silinince gider', () async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final container = ProviderContainer(overrides: [
      backendProvider.overrideWithValue(env.backend),
      sharedPrefsProvider.overrideWithValue(env.prefs),
    ]);
    addTearDown(container.dispose);
    final sub = container.listen(currentUidProvider, (_, _) {});
    addTearDown(sub.close);
    for (var i = 0; i < 50 && container.read(currentUidProvider) == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(container.read(currentUidProvider), 'u_demo');
    final n = container.read(myCirclesProvider.notifier);
    expect(n.add('   ', '👪'), isNull);
    final id = n.add('  Uzun   bir  ${'x' * 40}', '🎓')!;
    expect(container.read(myCirclesProvider).single.name, hasLength(FriendCircle.maxName));
    expect(container.read(myCirclesProvider).single.name, startsWith('Uzun bir x'));
    for (var i = 1; i < FriendCircle.maxCircles; i++) {
      expect(n.add('Ç$i', '⭐'), isNotNull);
    }
    expect(n.add('Fazla', '⭐'), isNull);
    expect(decodeCircles(env.prefs.getString(MyCircles.keyFor('u_demo'))), hasLength(10));

    container.read(activeCircleIdProvider.notifier).select(id);
    expect(container.read(activeCircleProvider)?.id, id);
    n.remove(id);
    expect(container.read(activeCircleIdProvider), isNull, reason: 'silinen çember süzgeç kalmaz');

    await env.prefs.setString(MyCircles.keyFor('u_other'), '[]');
    await MyCircles.forget(env.prefs, 'u_demo');
    expect(env.prefs.getKeys().where((k) => k.startsWith('circles.')), ['circles.u_other']);
  });

  testWidgets('ayarlardan çember: ad, simge, üyeler, toplu paylaşım, yeniden adlandırma, silme',
      (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(const CirclesScreen()));
    await _settle(tester);
    expect(find.text('No circles yet. Create one, for example “Family”.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('circle-add')));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.byKey(const Key('circle-save'))).onPressed, isNull,
        reason: 'ad boşken kaydedilmez');
    await tester.enterText(find.byKey(const Key('circle-name')), '  Aile ');
    await tester.tap(find.byKey(const Key('circle-emoji-1')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('circle-save')));
    await _settle(tester);
    // Yeni çemberin ekranı açılır.
    expect(find.text('🎓 Aile'), findsOneWidget);
    expect(find.byKey(const Key('circle-share')), findsNothing, reason: 'üye yokken');
    await tester.tap(find.byKey(const Key('circle-member-u_ayse')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('circle-member-u_mehmet')));
    await _settle(tester);
    final saved = decodeCircles(env.prefs.getString(MyCircles.keyFor('u_demo'))).single;
    expect(saved.name, 'Aile');
    expect(saved.members, {'u_ayse', 'u_mehmet'});
    // Sunucuya çemberle ilgili hiçbir şey gitmez.
    final mine = await tester.runAsync(() => env.db.doc('users/u_demo').get());
    expect(jsonEncode(mine!.data()).contains('Aile'), isFalse);

    Future<bool> shares(String uid) async =>
        (await tester.runAsync(() => env.db.doc('users/u_demo/friends/$uid').get()))!
            .data()!['shareLocation'] as bool;
    expect(await shares('u_ayse'), isTrue);
    expect(find.text('2 of 2 can see you'), findsOneWidget);
    await tester.tap(find.byKey(const Key('circle-share')));
    await _settle(tester);
    expect(await shares('u_ayse'), isFalse);
    expect(await shares('u_mehmet'), isFalse);
    expect(await shares('u_zeynep'), isTrue, reason: 'çemberde olmayana dokunulmaz');
    expect(find.text('0 of 2 can see you'), findsOneWidget);
    await tester.tap(find.byKey(const Key('circle-share')));
    await _settle(tester);
    expect(await shares('u_ayse'), isTrue);
    expect(await shares('u_mehmet'), isTrue);

    await tester.tap(find.byKey(const Key('circle-rename')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('circle-name')), 'Ailem');
    await tester.tap(find.byKey(const Key('circle-save')));
    await _settle(tester);
    expect(find.text('🎓 Ailem'), findsOneWidget);

    await tester.tap(find.byKey(const Key('circle-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('circle-delete-confirm')));
    await _settle(tester);
    expect(find.byType(CircleScreen), findsNothing);
    expect(find.text('No circles yet. Create one, for example “Family”.'), findsOneWidget);
    expect(env.prefs.getString(MyCircles.keyFor('u_demo')), isNull);
  });

  testWidgets('arkadaş listesinde çember seçilince liste ve harita süzülür; şeritten herkes',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final map = FakeMapPlatform(create: true);
    final previous = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = () => map;
    addTearDown(() => MapLibrePlatform.createInstance = previous);
    final env = await TestEnv.create();
    await env.prefs.setBool('onboardingDone', true);
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await env.prefs.setString(
      MyCircles.keyFor('u_demo'),
      encodeCircles([
        const FriendCircle(id: 'c1', name: 'Aile', emoji: '👪', members: {'u_ayse', 'u_zeynep'}),
      ]),
    );
    await tester.pumpWidget(env.wrap(const HomeMapScreen(), overrides: [
      locationSourceProvider.overrideWithValue(_Quiet()),
    ]));
    await _settle(tester);
    map.onMapStyleLoadedPlatform(null);
    await _settle(tester);
    Set<String> people() => {
          for (final f in jsonDecode(map.geoJsonWrites[MapLayers.peopleSource]!.last)['features']
              as List)
            f['id'] as String,
        };
    final everyone = people();
    expect(everyone, containsAll(['u_ayse', 'u_mehmet', 'u_zeynep']));
    expect(find.byKey(const Key('pill-circle')), findsNothing);

    // Arkadaş listesi: çember çipleri; "Aile" seçilince yalnız üyeleri.
    await tester.tap(find.text('Friends').first);
    await _settle(tester);
    expect(find.byType(FriendsScreen), findsOneWidget);
    expect(find.text('Mehmet Kaya'), findsOneWidget);
    await tester.tap(find.byKey(const Key('circle-chip-c1')));
    await _settle(tester);
    expect(find.text('Ayşe Yılmaz'), findsOneWidget);
    expect(find.text('Zeynep Demir'), findsOneWidget);
    expect(find.text('Mehmet Kaya'), findsNothing);
    await tester.pageBack();
    await _settle(tester);

    // Harita: yalnız Aile (ve ben); şerit.
    expect(people(), {'u_ayse', 'u_zeynep', ...everyone.where((u) => u == 'u_demo')});
    expect(find.text('👪 Only Aile on the map'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pill-circle')));
    await _settle(tester);
    expect(people(), everyone);
    expect(find.byKey(const Key('pill-circle')), findsNothing);
  });
}
