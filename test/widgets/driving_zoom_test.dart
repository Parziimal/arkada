import 'package:arkada_takip/features/map/home_map_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('araç modu yakınlığı: yürüyüşten gelince 14,5; seçilen yakınlık korunur (en az 14)', () {
    expect(drivingZoom(17.2), 14.5); // yürüyüş → araç (CI #36: arkadaşlar ekran dışındaydı)
    expect(drivingZoom(null), 14.5);
    expect(drivingZoom(15.2), 15.2);
    expect(drivingZoom(12), 14);
  });
}
