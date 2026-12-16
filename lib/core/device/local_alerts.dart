import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Telefonun bildirim perdesine yerel bildirim (D149). Sunucu (FCM) yok:
/// uygulama arka plandayken dinlediği olaylardan bildirim kendisi gösterir.
///
/// Eklenti yerine küçük bir yerel kanal ('arkada/notifications'): Android
/// `NotificationManager` (ayrı "Arkadaşlardan" kanalı), iOS
/// `UNUserNotificationCenter`. Bildirime dokununca uygulama açılır;
/// [takeRoute] hangi ekranın açılacağını bir kez verir.
abstract class LocalAlerts {
  /// [id] aynıysa öncekinin yerine geçer (ör. aynı kişiden yeni mesaj).
  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? route,
  });

  /// Uygulamaya dönünce perdedeki bildirimler kalkar (rozetler zaten görünüyor).
  Future<void> cancelAll();

  /// Dokunulan bildirimin yönü ('friends', 'meetups', 'chat:UID'); bir kez.
  Future<String?> takeRoute();

  /// iOS'ta bildirim izni (Android'de izin akışında zaten soruldu, D35).
  Future<bool> requestPermission();
}

class ChannelLocalAlerts implements LocalAlerts {
  const ChannelLocalAlerts();

  static const _channel = MethodChannel('arkada/notifications');

  static bool get _supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? route,
  }) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>(
          'show', {'id': id, 'title': title, 'body': body, 'route': route});
    } catch (_) {
      // İzin yok ya da kanal yok (testler): sessizce geç.
    }
  }

  @override
  Future<void> cancelAll() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('cancelAll');
    } catch (_) {}
  }

  @override
  Future<String?> takeRoute() async {
    if (!_supported) return null;
    try {
      return await _channel.invokeMethod<String>('takeRoute');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (!_supported) return false;
    try {
      return await _channel.invokeMethod<bool>(Platform.isIOS ? 'requestAlerts' : 'request') ??
          false;
    } catch (_) {
      return false;
    }
  }
}
