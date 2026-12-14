import 'dart:math' as math;

import 'package:arkada/core/map_style/map_style.dart';
import 'package:arkada/core/map_style/sun_times.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG 2 bağıl parlaklık ve kontrast oranı.
double _lum(String hex) {
  final v = int.parse(hex.substring(1), radix: 16);
  double ch(int c) {
    final s = c / 255;
    return s <= 0.03928 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * ch(v >> 16 & 0xFF) + 0.7152 * ch(v >> 8 & 0xFF) + 0.0722 * ch(v & 0xFF);
}

double contrast(String a, String b) {
  final x = _lum(a), y = _lum(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  group('harita temaları (D87)', () {
    final pastelIds = [
      for (final l in const MapStyleBuilder().build()['layers'] as List) (l as Map)['id'],
    ];

    for (final id in MapThemeId.values) {
      final p = MapPalette.of(id);
      test('${id.name}: stil geçerli, katmanlar Pastel ile aynı, renkler temadan', () {
        final style = MapStyleBuilder(palette: p).build();
        final layers = (style['layers'] as List).cast<Map<String, dynamic>>();
        // Fazladan yalnız Gece'de kıyı parıltısı (D93), Neon'da yol parıltısı
        // (D129) var.
        const extra = {'water-glow', 'road-glow'};
        expect([for (final l in layers) if (!extra.contains(l['id'])) l['id']], pastelIds);
        expect(layers.first['paint']['background-color'], p.background);
        final water = layers.firstWhere((l) => l['id'] == 'water');
        expect(water['paint']['fill-color'], p.water);
        final label = layers.firstWhere((l) => l['id'] == 'road-label');
        expect(label['paint']['text-color'], p.label);
        expect(label['paint']['text-halo-color'], p.labelHalo);
        // Bütün renkler #RRGGBB.
        final hex = RegExp(r'^#[0-9A-F]{6}$');
        for (final c in RegExp(r'"(#[^"]*)"').allMatches(MapStyleBuilder(palette: p).buildJson())) {
          expect(hex.hasMatch(c.group(1)!), isTrue, reason: c.group(1));
        }
      });

      // Plan §4.5: etiket/zemin ≥ 4,5:1 (küçük yazı). Yollar ve yer adları
      // zeminin yanında yerleşim alanının üstünde de okunmalı.
      test('${id.name}: etiket kontrastı ≥ 4,5:1', () {
        for (final (what, fg, bg) in [
          ('etiket / zemin', p.label, p.background),
          ('etiket / yerleşim', p.label, p.residential),
          ('etiket / park', p.label, p.park),
          ('su adı / su', p.waterLabel, p.water),
          ('mekân adı / zemin', p.poiLabel, p.background),
          ('mekân adı / yerleşim', p.poiLabel, p.residential),
        ]) {
          expect(contrast(fg, bg), greaterThanOrEqualTo(4.5), reason: '$what: $fg / $bg');
        }
      });
    }

    test('Pastel renkleri değişmedi (CI piksel kontrolü bunları arıyor)', () {
      const p = MapPalette.pastel;
      expect(p.background, '#FBF6EF');
      expect(p.water, '#BFE3F2');
      expect(p.park, '#CFEFC9');
      expect(p.building, '#EADFF2');
      expect(p.roadMinor, '#FFFFFF');
      expect(p.roadPrimary, '#FFE3B8');
      expect(p.residential, '#F6EEE6');
      expect(MapPalette.of(MapThemeId.pastel), same(MapPalette.pastel));
    });

    test('kıyı parıltısı yalnız Gece\'de, suyun hemen üstünde (D93)', () {
      for (final id in MapThemeId.values) {
        final ids = [
          for (final l in MapStyleBuilder(palette: MapPalette.of(id)).build()['layers'] as List)
            (l as Map)['id'],
        ];
        if (id == MapThemeId.night) {
          expect(ids.indexOf('water-glow'), ids.indexOf('water') + 1);
        } else {
          expect(ids, isNot(contains('water-glow')), reason: id.name);
        }
      }
      final glow = (MapStyleBuilder(palette: MapPalette.night).build()['layers'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((l) => l['id'] == 'water-glow');
      expect(glow['type'], 'line');
      expect(glow['source-layer'], 'water');
      expect(glow['paint']['line-color'], MapPalette.night.waterGlow);
    });

    test('Gece: yüksek binalar alçaklardan açık ve daha sıcak (D93)', () {
      int ch(String hex, int i) => int.parse(hex.substring(1 + i * 2, 3 + i * 2), radix: 16);
      const p = MapPalette.night;
      // Açıklık artıyor.
      expect(ch(p.buildingHigh, 0) + ch(p.buildingHigh, 1), greaterThan(ch(p.buildingLow, 0) + ch(p.buildingLow, 1)));
      // Kırmızı/mavi oranı alçak binalardan yüksek: mor yerine sıcak leylak.
      expect(ch(p.buildingHigh, 0) / ch(p.buildingHigh, 2), greaterThan(ch(p.buildingLow, 0) / ch(p.buildingLow, 2)));
    });

    test('Yüksek kontrast: siyah, kalın yol kenarı; kalın hale; düz bina (D113)', () {
      List<Map<String, dynamic>> layers(MapPalette p) =>
          (MapStyleBuilder(palette: p).build()['layers'] as List).cast<Map<String, dynamic>>();
      Map<String, dynamic> layer(MapPalette p, String id) => layers(p).firstWhere((l) => l['id'] == id);
      const c = MapPalette.contrast;
      final casing = layer(c, 'road-primary-casing')['paint'];
      expect(casing['line-color'], '#000000');
      final fill = layer(c, 'road-primary')['paint']['line-width'] as List;
      final width = casing['line-width'] as List;
      // Kenar, dolgudan zoom 12'de 2, zoom 18'de 6 birim geniş (Pastel'de 1 ve 3).
      expect([width[4] - fill[4], width[6] - fill[6]], [2, 6]);
      final pastelCasing = layer(MapPalette.pastel, 'road-primary-casing')['paint']['line-width'] as List;
      final pastelFill = layer(MapPalette.pastel, 'road-primary')['paint']['line-width'] as List;
      expect([pastelCasing[4] - pastelFill[4], pastelCasing[6] - pastelFill[6]], [1, 3]);
      for (final id in ['water-name', 'road-label', 'poi', 'place-label']) {
        expect(layer(c, id)['paint']['text-halo-width'],
            closeTo((layer(MapPalette.pastel, id)['paint']['text-halo-width'] as num) * 1.7, 1e-9),
            reason: id);
      }
      expect(c.flatBuildings, isTrue);
      expect([for (final id in MapThemeId.values) if (MapPalette.of(id).flatBuildings) id],
          [MapThemeId.contrast]);
      // Etiketler siyah, zeminler açık: en az 7:1 (AAA) zemin ve yerleşimde.
      expect(contrast(c.label, c.background), greaterThanOrEqualTo(7));
      expect(contrast(c.label, c.residential), greaterThanOrEqualTo(7));
      expect(contrast(c.roadCasing, c.roadMinor), greaterThanOrEqualTo(7));
    });

    test('yalnız Gece ve Neon koyu', () {
      expect([for (final id in MapThemeId.values) if (MapPalette.of(id).dark) id],
          [MapThemeId.night, MapThemeId.neon]);
    });

    test('Neon: ana yol ve otoyolun altında kendi renginde parıltı (D129)', () {
      for (final id in MapThemeId.values) {
        final ids = [
          for (final l in MapStyleBuilder(palette: MapPalette.of(id)).build()['layers'] as List)
            (l as Map)['id'],
        ];
        if (id == MapThemeId.neon) {
          // Bütün yol katmanlarının altında: ilk yol katmanından (patika) hemen önce.
          expect(ids.indexOf('road-glow'), ids.indexOf('road-path') - 1);
          expect(ids.indexOf('road-glow'), lessThan(ids.indexOf('road-minor-casing')));
        } else {
          expect(ids, isNot(contains('road-glow')), reason: id.name);
        }
      }
      final glow = (MapStyleBuilder(palette: MapPalette.neon).build()['layers'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((l) => l['id'] == 'road-glow');
      expect(glow['type'], 'line');
      expect(glow['source-layer'], 'transportation');
      expect(glow['paint']['line-color'],
          ['match', ['get', 'class'], 'motorway', MapPalette.neon.roadMotorway, MapPalette.neon.roadPrimary]);
      expect(glow['paint']['line-blur'], isNotNull);
      // Yollar zeminden çok parlak.
      expect(contrast(MapPalette.neon.roadPrimary, MapPalette.neon.background), greaterThan(10));
      expect(contrast(MapPalette.neon.roadMotorway, MapPalette.neon.background), greaterThan(5));
    });

    test('Retro atlas kahverengi yol kenarı, Kış karlı park (D129)', () {
      int ch(String hex, int i) => int.parse(hex.substring(1 + i * 2, 3 + i * 2), radix: 16);
      const a = MapPalette.atlas;
      // Kenar: kırmızı > yeşil > mavi (kahverengi) ve dolgudan belirgin koyu.
      expect(ch(a.roadCasing, 0), greaterThan(ch(a.roadCasing, 1)));
      expect(ch(a.roadCasing, 1), greaterThan(ch(a.roadCasing, 2)));
      expect(contrast(a.roadCasing, a.roadPrimary), greaterThan(2));
      const w = MapPalette.winter;
      // Park neredeyse beyaz ve mavimsi: yeşil değil.
      expect(ch(w.park, 2), greaterThanOrEqualTo(ch(w.park, 1)));
      expect(contrast(w.park, '#FFFFFF'), lessThan(1.2));
    });
  });

  group('güneş saatleri (D87)', () {
    const istanbul = (41.0082, 28.9784);
    void near(DateTime? got, DateTime want) {
      expect(got, isNotNull);
      expect(got!.difference(want).inMinutes.abs(), lessThanOrEqualTo(5), reason: '$got ≈ $want');
    }

    test('İstanbul: yaz ve kış gündönümü (gerçek saatlerden ±5 dk)', () {
      // Türkiye yıl boyu UTC+3. 21 Haziran: 05:32 / 20:40; 21 Aralık: 08:26 / 17:40.
      final june = sunTimes(DateTime.utc(2026, 6, 21), istanbul.$1, istanbul.$2);
      near(june.rise, DateTime.utc(2026, 6, 21, 2, 32));
      near(june.set, DateTime.utc(2026, 6, 21, 17, 40));
      final dec = sunTimes(DateTime.utc(2026, 12, 21), istanbul.$1, istanbul.$2);
      near(dec.rise, DateTime.utc(2026, 12, 21, 5, 26));
      near(dec.set, DateTime.utc(2026, 12, 21, 14, 40));
    });

    test('batıştan 30 dk sonra gece, doğuştan 30 dk sonra gündüz', () {
      bool night(int h, int m) =>
          nightState(DateTime.utc(2026, 6, 21, h, m), istanbul.$1, istanbul.$2).night;
      expect(night(12, 0), isFalse); // öğle
      expect(night(17, 55), isFalse); // batıştan 15 dk sonra: henüz değil
      expect(night(18, 20), isTrue); // 40 dk sonra
      expect(night(23, 0), isTrue);
      expect(night(1, 0), isTrue); // gece yarısından sonra
      expect(night(2, 50), isTrue); // doğuştan 18 dk sonra: henüz değil
      expect(night(3, 10), isFalse);
    });

    test('sonraki geçiş anı: gündüz → batış+30, gece → doğuş+30', () {
      final day = nightState(DateTime.utc(2026, 6, 21, 12), istanbul.$1, istanbul.$2);
      near(day.next, DateTime.utc(2026, 6, 21, 18, 10));
      final night = nightState(DateTime.utc(2026, 6, 21, 22), istanbul.$1, istanbul.$2);
      near(night.next, DateTime.utc(2026, 6, 22, 3, 2));
    });

    test('uzak boylam (Auckland, UTC gününe denk gelmeyen yerel gün)', () {
      // Auckland 21 Haziran (kış): doğuş 07:33, batış 17:12 (UTC+12).
      // 20 Haziran 21:00 UTC = yerel 21 Haziran 09:00 → gündüz.
      expect(nightState(DateTime.utc(2026, 6, 20, 21), -36.85, 174.76).night, isFalse);
      // 21 Haziran 07:00 UTC = yerel 19:00 → gece.
      expect(nightState(DateTime.utc(2026, 6, 21, 7), -36.85, 174.76).night, isTrue);
    });

    test('kutup gecesi ve gece yarısı güneşi (Tromsø)', () {
      expect(nightState(DateTime.utc(2026, 12, 21, 11), 69.65, 18.96).night, isTrue);
      expect(nightState(DateTime.utc(2026, 6, 21, 23), 69.65, 18.96).night, isFalse);
    });
  });
}
