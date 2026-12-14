import '../geo/geo.dart';
import 'navigation_session.dart';

/// Söylenecek bir cümle (GELISTIRME_PLANI §5.13, D117).
class VoicePrompt {
  const VoicePrompt.step(this.instruction, {this.inMeters}) : arrived = false;
  const VoicePrompt.arrived()
      : instruction = '',
        inMeters = null,
        arrived = true;

  final String instruction;

  /// Ön anons: "350 metre sonra, …". Null ise "şimdi".
  final double? inMeters;
  final bool arrived;

  @override
  String toString() => arrived ? 'VoicePrompt.arrived' : 'VoicePrompt($instruction, $inMeters)';
}

/// Navigasyon durumundan ne zaman ne söyleneceğine karar verir. Her adım için
/// en çok iki kez konuşur: adım sıraya girince uzaklığıyla ("350 metre sonra,
/// sağa dönün"), adıma yaklaşınca yalnız talimatla. Varışta bir kez "Vardın".
class VoiceGuide {
  VoiceGuide({required this.driving});

  final bool driving;

  /// Bu kadar yaklaşınca "şimdi" anonsu: araçta ~10 sn, yürürken ~20 sn önce.
  double get nowM => driving ? 150 : 30;

  String? _step;
  bool _early = false;
  bool _now = false;
  bool _arrived = false;

  VoicePrompt? update(NavigationSnapshot s) {
    if (s.arrived) {
      if (_arrived) return null;
      _arrived = true;
      return const VoicePrompt.arrived();
    }
    _arrived = false;
    final step = s.nextStep;
    final me = s.me;
    if (step == null || me == null || step.instruction.trim().isEmpty) return null;
    final key = '${step.instruction}|${step.location.lat},${step.location.lng}';
    if (key != _step) {
      _step = key;
      _early = false;
      _now = false;
    }
    if (_now) return null;
    // Rota boyunca kalan (üst çubuktaki sayıyla aynı, D119); yoksa kuş uçuşu.
    final d = s.nextStepM ?? haversineMeters(me, step.location);
    if (d <= nowM) {
      _now = true;
      return VoicePrompt.step(step.instruction);
    }
    if (_early) return null;
    _early = true;
    return VoicePrompt.step(step.instruction, inMeters: d);
  }

  /// Ses yeniden açıldı: sıradaki adım hemen söylensin.
  void reset() {
    _step = null;
    _arrived = false;
  }

  /// Söylenecek uzaklık: 100 m'ye kadar 10'un, 1 km'ye kadar 50'nin katı;
  /// üstünde bir ondalıklı kilometre.
  static ({int? meters, double? km}) spokenDistance(double m) {
    if (m < 100) return (meters: ((m / 10).round() * 10).clamp(10, 100).toInt(), km: null);
    if (m < 1000) {
      final r = (m / 50).round() * 50;
      return r >= 1000 ? (meters: null, km: 1.0) : (meters: r, km: null);
    }
    return (meters: null, km: (m / 100).round() / 10);
  }
}
