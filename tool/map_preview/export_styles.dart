// Harita temalarının stil JSON'larını yazar: build/map_preview/<tema>.json
//
//   dart run tool/map_preview/export_styles.dart
//
// Sonra render.mjs ile gerçek karolar üzerinde PNG'ye çizilir (README §
// "Harita temasını emülatörsüz görmek"). Uygulamanın kullandığı stil
// birebir budur (MapStyleBuilder).
import 'dart:io';

import 'package:arkada/core/map_style/map_style.dart';

void main() {
  final dir = Directory('build/map_preview')..createSync(recursive: true);
  for (final id in MapThemeId.values) {
    final file = File('${dir.path}/${id.name}.json');
    file.writeAsStringSync(MapStyleBuilder(palette: MapPalette.of(id)).buildJson());
    stdout.writeln(file.path);
  }
}
