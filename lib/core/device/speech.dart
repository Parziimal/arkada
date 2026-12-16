import 'package:flutter/services.dart';

/// Sesli yönlendirme için konuşma (D117). Eklenti yerine küçük bir yerel
/// kanal: Android `TextToSpeech`, iOS `AVSpeechSynthesizer`. (flutter_tts
/// Swift Package Manager desteklemiyor, iOS derlemesine CocoaPods getirecekti.)
abstract class Speaker {
  /// Söylenen önceki cümle kesilir (en yeni talimat geçerli).
  Future<void> speak(String text, {required String lang});
  Future<void> stop();
}

class ChannelSpeaker implements Speaker {
  const ChannelSpeaker();

  static const _channel = MethodChannel('arkada/speech');

  /// 'tr' → 'tr-TR', 'en' → 'en-US'.
  static String languageTag(String lang) => lang.startsWith('tr') ? 'tr-TR' : 'en-US';

  @override
  Future<void> speak(String text, {required String lang}) async {
    try {
      await _channel.invokeMethod<void>('speak', {'text': text, 'lang': languageTag(lang)});
    } catch (_) {
      // Ses motoru yok ya da kanal yok (testler): sessizce geç.
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {}
  }
}

/// Canlı navigasyonda ekranın kararmaması (D147). Ayrı eklenti yerine
/// konuşma kanalındaki bir yöntem: Android `FLAG_KEEP_SCREEN_ON`, iOS
/// `isIdleTimerDisabled`. Kanal yoksa (testler) sessizce geçer.
class ScreenAwake {
  const ScreenAwake();

  static const _channel = MethodChannel('arkada/speech');

  Future<void> set(bool on) async {
    try {
      await _channel.invokeMethod<void>('keepScreenOn', {'on': on});
    } catch (_) {}
  }
}
