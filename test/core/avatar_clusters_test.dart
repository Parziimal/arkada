// D123: üst üste binen avatarların kümelenmesi (saf hesap).
import 'package:arkada/core/geo/avatar_clusters.dart';
import 'package:arkada/core/geo/geo.dart';
import 'package:flutter_test/flutter_test.dart';

const _p = GeoPoint(40.9876, 29.0287);

void main() {
  test('izdüşüm: zoom 0 dünyası 512 dp, her adımda iki katı', () {
    final o = AvatarClusters.project(const GeoPoint(0, 0), 0);
    expect(o.x, closeTo(256, 1e-9));
    expect(o.y, closeTo(256, 1e-9));
    final a = AvatarClusters.project(_p, 14);
    final b = AvatarClusters.project(_p, 15);
    expect(b.x / a.x, closeTo(2, 1e-9));
    // Kuzeydeki nokta ekranda yukarıda (y küçük).
    expect(AvatarClusters.project(offsetMeters(_p, 0, 100), 14).y, lessThan(a.y));
  });

  test('yakındakiler önderin kümesine girer; uzaklaşınca ayrılır', () {
    final order = [
      (uid: 'a', point: _p),
      (uid: 'b', point: offsetMeters(_p, 20, 0)),
      (uid: 'c', point: offsetMeters(_p, 0, 40)),
      (uid: 'd', point: offsetMeters(_p, 2000, 0)),
    ];
    // Zoom 14,5'te 28 dp ≈ 70 m.
    expect(AvatarClusters.compute(order, 14.5), {
      'a': ['a', 'b', 'c'],
    });
    // Zoom 17'de ≈ 12 m: hepsi ayrı.
    expect(AvatarClusters.compute(order, 17), isEmpty);
    // Zoom 9'da (≈ 115 m/dp) hepsi tek kümede, önder sıradaki ilk kişi.
    expect(AvatarClusters.compute([...order.reversed], 9), {
      'd': ['d', 'c', 'b', 'a'],
    });
  });

  test('küme geçişli değil: önderden uzak olan kendi kümesini kurar', () {
    // a–b 50 m, b–c 50 m, a–c 100 m; zoom 14,5'te eşik ≈ 70 m.
    final order = [
      (uid: 'a', point: _p),
      (uid: 'b', point: offsetMeters(_p, 50, 0)),
      (uid: 'c', point: offsetMeters(_p, 100, 0)),
    ];
    expect(AvatarClusters.compute(order, 14.5), {
      'a': ['a', 'b'],
    });
  });

  test('genişleme zoom\'u: herkes ayrılsın, ekrana sığsın, 18\'i geçmesin', () {
    final spread = [_p, offsetMeters(_p, 30, 0), offsetMeters(_p, 0, 45)];
    final z = AvatarClusters.expansionZoom(spread, 14, fitDp: 240)!;
    expect(z, greaterThanOrEqualTo(15));
    expect(z, lessThanOrEqualTo(AvatarClusters.maxZoom));
    // O zoom'da hiçbiri birbirini örtmez.
    expect(
      AvatarClusters.compute([for (final (i, p) in spread.indexed) (uid: '$i', point: p)], z),
      isEmpty,
    );

    // Biri neredeyse aynı yerde, öbürü uzakta: en yakın düzeyde de ayrılmayan
    // ikili için 18'e gidilir, ama ekrana sığma sınırı daha önce durdurabilir.
    final pair = [_p, offsetMeters(_p, 1, 0), offsetMeters(_p, 60, 0)];
    final zp = AvatarClusters.expansionZoom(pair, 14, fitDp: 240)!;
    expect(zp, lessThanOrEqualTo(AvatarClusters.maxZoom));
    expect(zp, greaterThanOrEqualTo(15));
  });

  test('aynı yerdekiler (18\'de de tek avatar) ya da zaten en yakında: null', () {
    expect(
      AvatarClusters.expansionZoom([_p, offsetMeters(_p, 3, 2)], 14, fitDp: 240),
      isNull,
    );
    expect(
      AvatarClusters.expansionZoom([_p, offsetMeters(_p, 3000, 0)], 18, fitDp: 240),
      isNull,
    );
    expect(AvatarClusters.expansionZoom([_p], 12, fitDp: 240), isNull);
  });

  test('en az bir zoom adımı yaklaşılır', () {
    // Ekrana sığma sınırı 0,4 adım derse de en az 1 adım.
    final far = [_p, offsetMeters(_p, 60, 0)];
    final z = AvatarClusters.expansionZoom(far, 14.5, fitDp: 30)!;
    expect(z, closeTo(15.5, 1e-9));
  });

  test('orta nokta', () {
    final c = AvatarClusters.center([const GeoPoint(40, 29), const GeoPoint(41, 30)]);
    expect(c.lat, 40.5);
    expect(c.lng, 29.5);
  });
}
