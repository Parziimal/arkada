import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Telefon üreticisi: pil tasarrufunun nerede kapatılacağı buna göre değişir
/// (D131; adımlar dontkillmyapp.com'daki yollara göre).
enum PhoneVendor { xiaomi, samsung, huawei, oppo, vivo, other }

PhoneVendor vendorOf(String manufacturer) {
  final m = manufacturer.toLowerCase();
  if (m.contains('xiaomi') || m.contains('redmi') || m.contains('poco')) return PhoneVendor.xiaomi;
  if (m.contains('samsung')) return PhoneVendor.samsung;
  if (m.contains('huawei') || m.contains('honor')) return PhoneVendor.huawei;
  if (m.contains('oppo') || m.contains('realme') || m.contains('oneplus')) {
    return PhoneVendor.oppo;
  }
  if (m.contains('vivo') || m.contains('iqoo')) return PhoneVendor.vivo;
  return PhoneVendor.other;
}

/// Android'in Arkada'ya pil kısıtlaması.
/// - [optimized]: pil iyileştirmesi açık (çoğu uygulamada varsayılan). Saf
///   Android'de ön plan servisi sürer, ama birçok üretici uygulamayı yine de
///   kapatır.
/// - [restricted]: kullanıcı ya da sistem "Kısıtlanmış" yapmış (Android 9+):
///   arka planda paylaşım kesin durur.
class BatteryStatus {
  const BatteryStatus({this.optimized = false, this.restricted = false, this.manufacturer = ''});

  /// iOS, testler ya da kanal yoksa: uyarılacak bir şey yok.
  static const none = BatteryStatus();

  final bool optimized;
  final bool restricted;
  final String manufacturer;

  bool get limitsSharing => optimized || restricted;
  PhoneVendor get vendor => vendorOf(manufacturer);
}

abstract class BatteryOptimization {
  Future<BatteryStatus> status();

  /// Uygulama bilgisi sayfası (Pil → Kısıtlanmamış). Açılamazsa false.
  Future<bool> openSettings();
}

/// Küçük yerel kanal (`arkada/battery`, MainActivity). Yalnız Android.
class ChannelBatteryOptimization implements BatteryOptimization {
  const ChannelBatteryOptimization();

  static const _channel = MethodChannel('arkada/battery');

  @override
  Future<BatteryStatus> status() async {
    if (defaultTargetPlatform != TargetPlatform.android) return BatteryStatus.none;
    try {
      final m = await _channel.invokeMapMethod<String, Object?>('status');
      if (m == null) return BatteryStatus.none;
      return BatteryStatus(
        optimized: m['optimized'] == true,
        restricted: m['restricted'] == true,
        manufacturer: m['manufacturer'] as String? ?? '',
      );
    } catch (_) {
      return BatteryStatus.none;
    }
  }

  @override
  Future<bool> openSettings() async {
    try {
      return await _channel.invokeMethod<bool>('open') ?? false;
    } catch (_) {
      return false;
    }
  }
}
