import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// D74: uygulama simgesi, açılış ekranı ve mağaza görselleri.
///
/// Görseller `scripts/brand/make_icons.py` ile üretilir; burada dosyaların
/// yerinde, doğru boyutta ve doğru bağlanmış olduğu denetlenir (Flutter'ın
/// varsayılan simgesine ya da beyaz açılışa geri dönülmesin).
void main() {
  const densities = {
    'mdpi': 1.0,
    'hdpi': 1.5,
    'xhdpi': 2.0,
    'xxhdpi': 3.0,
    'xxxhdpi': 4.0,
  };
  const res = 'android/app/src/main/res';
  const demoRes = 'android/app/src/demo/res';

  group('Android simgesi', () {
    test('her yoğunlukta eski simge + uyarlanır katmanlar doğru boyutta', () {
      for (final e in densities.entries) {
        final k = e.value;
        final mip = '$res/mipmap-${e.key}';
        expectPng('$mip/ic_launcher.png', (48 * k).round());
        for (final layer in ['background', 'foreground', 'monochrome']) {
          expectPng('$mip/ic_launcher_$layer.png', (108 * k).round());
        }
      }
    });

    test('uyarlanır simgede Android 13 tek renk katmanı var', () {
      final xml = File('$res/mipmap-anydpi-v26/ic_launcher.xml').readAsStringSync();
      expect(xml, contains('<background android:drawable="@mipmap/ic_launcher_background"'));
      expect(xml, contains('<foreground android:drawable="@mipmap/ic_launcher_foreground"'));
      expect(xml, contains('<monochrome android:drawable="@mipmap/ic_launcher_monochrome"'));
    });

    test('simge manifestte yer tutucuyla seçilir; demo simgesi yalnız demoya girer', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains(r'android:icon="${appIcon}"'));
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle, contains('"@mipmap/ic_launcher_demo" else "@mipmap/ic_launcher"'));
      expect(gradle, contains('if (demoBuild) res.srcDir("src/demo/res")'));
      // Ana kaynaklarda demo simgesi yok: mağaza derlemesine taşınmaz.
      final inMain = Directory(res)
          .listSync(recursive: true)
          .where((f) => f.path.contains('ic_launcher_demo'));
      expect(inMain, isEmpty);
      for (final e in densities.entries) {
        final mip = '$demoRes/mipmap-${e.key}';
        expectPng('$mip/ic_launcher_demo.png', (48 * e.value).round());
        expectPng('$mip/ic_launcher_demo_foreground.png', (108 * e.value).round());
      }
      final demoXml =
          File('$demoRes/mipmap-anydpi-v26/ic_launcher_demo.xml').readAsStringSync();
      expect(demoXml, contains('@mipmap/ic_launcher_demo_foreground'));
      expect(demoXml, contains('<monochrome'));
    });

    test('bildirim simgesi: saydam zeminli küçük simge, küçültmeye karşı korunuyor', () {
      for (final e in densities.entries) {
        final info = expectPng('$res/drawable-${e.key}/ic_stat_arkada.png', (24 * e.value).round());
        expect(info.hasAlpha, isTrue, reason: 'durum çubuğu simgesi saydam olmalı');
      }
      final source = File('lib/core/location/location_source.dart').readAsStringSync();
      expect(source, contains("name: 'ic_stat_arkada'"));
      expect(source, contains("defType: 'drawable'"));
      final keep = File('$res/raw/arkada_keep.xml').readAsStringSync();
      expect(keep, contains('tools:keep="@drawable/ic_stat_arkada"'));
    });
  });

  group('Android açılış ekranı', () {
    test('Android 7-11: krem zemin, ortada simge', () {
      final xml = File('$res/drawable/launch_background.xml').readAsStringSync();
      expect(xml, contains('@color/arkada_cream'));
      expect(xml, contains('@drawable/splash_logo'));
      expect(File('$res/drawable-v21/launch_background.xml').existsSync(), isFalse,
          reason: 'eski beyaz açılış minSdk 24 ile v21 klasöründen geri gelmesin');
      for (final e in densities.entries) {
        expectPng('$res/drawable-${e.key}/splash_logo.png', (96 * e.value).round());
      }
      final colors = File('$res/values/colors.xml').readAsStringSync();
      expect(colors, contains('<color name="arkada_cream">#FBF6EF</color>'));
    });

    test('Android 12+: sistem açılışı krem zeminli', () {
      final xml = File('$res/values-v31/styles.xml').readAsStringSync();
      expect(xml, contains('<item name="android:windowSplashScreenBackground">@color/arkada_cream</item>'));
    });

    test('açılış ve ilk kare uygulamanın zemininde: gündüz krem, gece koyu (D77)', () {
      final styles = Directory(res)
          .listSync()
          .whereType<Directory>()
          .map((d) => File('${d.path}/styles.xml'))
          .where((f) => f.existsSync())
          .toList();
      expect(styles.map((f) => f.parent.path.split('/').last).toSet(),
          {'values', 'values-v31', 'values-night', 'values-night-v31'});
      for (final f in styles) {
        final xml = f.readAsStringSync();
        final night = f.parent.path.contains('night');
        // Flutter'ın varsayılanı: düz beyaz/siyah sistem zemini.
        expect(xml, isNot(contains('?android:colorBackground')), reason: f.path);
        expect(xml, contains('@color/${night ? 'arkada_night' : 'arkada_cream'}</item>'),
            reason: f.path);
        expect(xml, isNot(contains(night ? 'arkada_cream' : 'arkada_night')), reason: f.path);
        if (!night) expect(xml, isNot(contains('Theme.Black')), reason: f.path);
        if (f.parent.path.endsWith('v31')) {
          expect(xml, contains('windowSplashScreenBackground'), reason: f.path);
        }
      }
      final nightSplash = File('$res/drawable-night/launch_background.xml').readAsStringSync();
      expect(nightSplash, contains('@color/arkada_night'));
      expect(nightSplash, contains('@drawable/splash_logo'));
      final colors = File('$res/values/colors.xml').readAsStringSync();
      expect(colors, contains('<color name="arkada_night">#17141F</color>'));
    });
  });

  group('iOS', () {
    test('AppIcon: her boyut var, doğru piksel ölçüsünde ve saydamlıksız', () {
      const dir = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
      final contents = jsonDecode(File('$dir/Contents.json').readAsStringSync()) as Map;
      final images = (contents['images'] as List).cast<Map>();
      expect(images.map((i) => i['size']), contains('1024x1024'));
      for (final i in images) {
        final pt = double.parse((i['size'] as String).split('x').first);
        final scale = int.parse((i['scale'] as String).replaceAll('x', ''));
        final info = expectPng('$dir/${i['filename']}', (pt * scale).round());
        expect(info.hasAlpha, isFalse, reason: '${i['filename']}: App Store saydamlık kabul etmez');
      }
    });

    test('açılış ekranı: ortada simge; zemin gündüz krem, gece koyu (D77)', () {
      const dir = 'ios/Runner/Assets.xcassets/LaunchImage.imageset';
      expectPng('$dir/LaunchImage.png', 96);
      expectPng('$dir/LaunchImage@2x.png', 192);
      expectPng('$dir/LaunchImage@3x.png', 288);
      final board = File('ios/Runner/Base.lproj/LaunchScreen.storyboard').readAsStringSync();
      expect(board, contains('<color key="backgroundColor" name="LaunchBackground"/>'));
      expect(board, contains('<namedColor name="LaunchBackground">'));
      expect(board, contains('<capability name="Named colors"'));
      expect(board, contains('image="LaunchImage"'));
      final colorset = jsonDecode(File(
        'ios/Runner/Assets.xcassets/LaunchBackground.colorset/Contents.json',
      ).readAsStringSync()) as Map;
      String hex(Map c) {
        final rgb = (c['color'] as Map)['components'] as Map;
        return [rgb['red'], rgb['green'], rgb['blue']].join();
      }
      final colors = (colorset['colors'] as List).cast<Map>();
      final light = colors.singleWhere((c) => c['appearances'] == null);
      final dark = colors.singleWhere((c) => '${c['appearances']}'.contains('dark'));
      expect(hex(light), '0xFB0xF60xEF');
      expect(hex(dark), '0x170x140x1F');
    });
  });

  test('Play mağaza görselleri: 512 simge ve 1024x500 tanıtım görseli (TR/EN)', () {
    for (final locale in ['tr-TR', 'en-US']) {
      const base = 'fastlane/metadata/android';
      expectPng('$base/$locale/images/icon.png', 512);
      final fg = expectPng('$base/$locale/images/featureGraphic.png', 1024, 500);
      expect(fg.hasAlpha, isFalse, reason: 'tanıtım görseli saydamlıksız olmalı');
    }
  });

  test('görselleri üreten betik repoda', () {
    final script = File('scripts/brand/make_icons.py').readAsStringSync();
    expect(script, contains('def android()'));
    expect(script, contains('def ios()'));
    expect(script, contains('def play()'));
  });
}

class PngInfo {
  PngInfo(this.width, this.height, this.colorType);
  final int width;
  final int height;
  final int colorType;

  /// PNG renk türleri: 4 = gri + alfa, 6 = RGBA.
  bool get hasAlpha => colorType == 4 || colorType == 6;
}

PngInfo readPng(String path) {
  final bytes = File(path).readAsBytesSync();
  const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  expect(bytes.sublist(0, 8), signature, reason: '$path PNG değil');
  final data = ByteData.sublistView(bytes);
  expect(String.fromCharCodes(bytes.sublist(12, 16)), 'IHDR');
  return PngInfo(data.getUint32(16), data.getUint32(20), bytes[25]);
}

PngInfo expectPng(String path, int width, [int? height]) {
  expect(File(path).existsSync(), isTrue, reason: '$path yok');
  final info = readPng(path);
  expect([info.width, info.height], [width, height ?? width], reason: path);
  return info;
}
