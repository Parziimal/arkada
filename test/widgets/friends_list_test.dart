import 'package:arkada_takip/core/geo/geo.dart';
import 'package:arkada_takip/core/location/upload_policy.dart';
import 'package:arkada_takip/data/models/app_user.dart';
import 'package:arkada_takip/data/models/friendship.dart';
import 'package:arkada_takip/data/models/user_location.dart';
import 'package:arkada_takip/features/friends/friends_screen.dart';
import 'package:arkada_takip/state/location_tracker.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const _me = GeoPoint(40.9876, 29.0287);

/// Konumum sabit; izin/akış yok (yalnız liste ekranı için).
class _FixedTracker extends LocationTracker {
  @override
  TrackerState build() => TrackerState(me: LocationSample(point: _me, time: DateTime.now()));
}

FriendView _f(String uid, String name, GeoPoint? at) => FriendView(
      link: Friendship(ownerUid: 'me', friendUid: uid, shareLocation: true),
      user: AppUser(uid: uid, displayName: name),
      location: at == null ? null : UserLocation(uid: uid, point: at, updatedAt: DateTime(2026)),
    );

double _meters(String s) {
  final m = RegExp(r'([\d.,]+)\s*(km|m)\b').firstMatch(s)!;
  final v = double.parse(m.group(1)!.replaceAll(',', '.'));
  return m.group(2) == 'km' ? v * 1000 : v;
}

void main() {
  test('pusula: 8 yön, sınırlar ve negatif açı', () {
    expect(compassPoint(0), 'n');
    expect(compassPoint(22.4), 'n');
    expect(compassPoint(22.6), 'ne');
    expect(compassPoint(90), 'e');
    expect(compassPoint(180), 's');
    expect(compassPoint(225), 'sw');
    expect(compassPoint(300), 'nw');
    expect(compassPoint(359), 'n');
    expect(compassPoint(-10), 'n');
    expect(compassPoint(bearingDegrees(_me, offsetMeters(_me, 500, 500))), 'ne');
  });

  test('sıralama: yakından uzağa, konumu görünmeyenler sonda ada göre; konumum yoksa ada göre', () {
    final list = [
      _f('c', 'Can', null),
      _f('z', 'Zeynep', offsetMeters(_me, 0, 2000)),
      _f('a', 'Ayşe', offsetMeters(_me, 300, 0)),
      _f('b', 'Bora', null),
    ];
    expect(sortByDistance(list, _me).map((f) => f.uid), ['a', 'z', 'b', 'c']);
    expect(sortByDistance(list, null).map((f) => f.uid), ['a', 'b', 'c', 'z']);
  });

  testWidgets('arkadaş listesi: en yakın üstte, uzaklık + yön + güncellik yazıyor',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(
      const FriendsScreen(),
      overrides: [locationTrackerProvider.overrideWith(_FixedTracker.new)],
    ));
    await tester.pumpAndSettle();

    final lines = [
      for (final e in find.byWidgetPredicate((w) =>
              w is Text && (w.key is ValueKey<String>) &&
              (w.key! as ValueKey<String>).value.startsWith('friend-where-'))
          .evaluate())
        (e.widget as Text).data!,
    ];
    final located = lines.where((t) => t.contains('Updated') && t.contains(' · ')).toList();
    expect(located.length, greaterThanOrEqualTo(3), reason: '$lines');
    for (final t in located) {
      expect(t, matches(RegExp(r'^[\d.,]+ (km|m) (north|northeast|east|southeast|south|southwest|west|northwest) · Updated ')),
          reason: t);
    }
    final d = located.map(_meters).toList();
    expect(d, orderedEquals([...d]..sort()), reason: '$located');
    // Konumunu paylaşmayanlar en sonda.
    final hiddenAt = lines.indexWhere((t) => t == 'Location not shared with you');
    if (hiddenAt >= 0) expect(hiddenAt, greaterThanOrEqualTo(located.length));
  });
}
