import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Hafif sekmeli yay eğrisi (§4.7, D128): hızlı çıkar, hedefi ~%3 geçer ve
/// yumuşakça yerine oturur. Sönümlü yay denkleminin (ζ = [damping], ω =
/// [frequency]) basamak yanıtı; t = 1'de tam 1 olsun diye kalan küçük fark
/// doğrusal olarak dağıtılır.
class SpringCurve extends Curve {
  const SpringCurve({this.damping = 0.75, this.frequency = 7});

  /// Sönüm oranı ζ (0 < ζ < 1): küçüldükçe daha çok seker. 0,75 ≈ %3.
  final double damping;

  /// Doğal açısal frekans ω (eğrinin 0–1 zamanına göre).
  final double frequency;

  double _step(double t) {
    final z = damping;
    final w = frequency;
    final wd = w * math.sqrt(1 - z * z);
    return 1 - math.exp(-z * w * t) * (math.cos(wd * t) + z * w / wd * math.sin(wd * t));
  }

  @override
  double transformInternal(double t) => _step(t) + (1 - _step(1)) * t;
}

/// Alt pencerelerin açılışı (§4.7, D128): yay eğrisiyle 420 ms; kapanış
/// Material'ın varsayılanı. Sistemde "animasyonları kaldır" açıksa pencere
/// doğrudan açılır (D107, D108 ile aynı ilke).
AnimationStyle sheetMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ? AnimationStyle.noAnimation : sheetSpring;

/// Hareket azaltma kapalıyken kullanılan stil.
const sheetSpring = AnimationStyle(
  curve: SpringCurve(),
  duration: Duration(milliseconds: 420),
);

/// Haritada dokunulan avatarın "zıplaması" (§4.7, D128): 1 → ~1,14 → ~0,95 →
/// 1 boyut çarpanı, [p] 0–1 ilerleme.
double avatarPop(double p) {
  if (p <= 0 || p >= 1) return 1;
  final fade = (1 - p) * (1 - p);
  return 1 + 0.2 * math.sin(3 * math.pi * p) * fade;
}
