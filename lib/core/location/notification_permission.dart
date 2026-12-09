import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android 13+ bildirim izni (arka plan paylaşımının kalıcı bildirimi için).
/// Diğer platformlarda/eski Android'de hemen true döner. Yerel taraf:
/// android/app/src/main/kotlin/.../MainActivity.kt
Future<bool> requestNotificationPermission() async {
  if (kIsWeb || !Platform.isAndroid) return true;
  try {
    return await const MethodChannel('arkada/notifications')
            .invokeMethod<bool>('request') ??
        false;
  } catch (_) {
    return false;
  }
}
