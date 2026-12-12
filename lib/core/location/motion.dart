import '../../data/models/user_location.dart';
import 'upload_policy.dart';

/// Arkadaş kartında "🚶 yürüyor / 🚗 araçta" (GELISTIRME_PLANI §4.6, D96).
enum Motion { walking, driving }

/// Yürüme sayılan en düşük hız: GPS'in masada 0,5 m/sn'ye kadar oynadığı olur.
const double walkingSpeedMps = 0.8;

/// Konum taze değilse (2 dk) hareket yazılmaz: duran kişi bir süre yükleme
/// yapmadığı için son kayıt hâlâ "yürüyor" diyebilir.
const Duration motionFreshFor = Duration(minutes: 2);

Motion? motionOf(UserLocation loc, DateTime now) {
  if (now.difference(loc.updatedAt) > motionFreshFor) return null;
  if (loc.speedMps >= UploadPolicy.drivingSpeedMps) return Motion.driving;
  if (loc.speedMps >= walkingSpeedMps) return Motion.walking;
  return null;
}
