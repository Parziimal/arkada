import 'package:battery_plus/battery_plus.dart';

/// Pil durumu (GELISTIRME_PLANI §5.4, D116).
class BatteryReading {
  const BatteryReading({required this.level, required this.charging});

  /// 0–100, 5'in katına yuvarlanmış.
  final int level;
  final bool charging;

  /// Arkadaşlara giden değer kaba olsun: %37 → %35. "Telefonu ölmek üzere"
  /// demek için yeter, her dakika değişen bir parmak izi olmaz.
  static int round(int level) => ((level.clamp(0, 100) / 5).round() * 5).clamp(0, 100);

  @override
  bool operator ==(Object other) =>
      other is BatteryReading && other.level == level && other.charging == charging;

  @override
  int get hashCode => Object.hash(level, charging);
}

/// Bu seviyede ya da altında (şarjda değilken) haritada 🔋 rozeti.
const int lowBatteryLevel = 15;

abstract class BatterySource {
  /// Okunamazsa (eklenti yok, masaüstü, zaman aşımı) null.
  Future<BatteryReading?> read();
}

class PlusBatterySource implements BatterySource {
  PlusBatterySource([Battery? battery]) : _battery = battery ?? Battery();

  final Battery _battery;

  @override
  Future<BatteryReading?> read() async {
    try {
      const wait = Duration(seconds: 1);
      final level = await _battery.batteryLevel.timeout(wait);
      final state = await _battery.batteryState.timeout(wait);
      if (level < 0 || level > 100) return null;
      return BatteryReading(
        level: BatteryReading.round(level),
        charging: state == BatteryState.charging || state == BatteryState.full,
      );
    } catch (_) {
      return null;
    }
  }
}
