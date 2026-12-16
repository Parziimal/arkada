import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NavigationSpeech") {
      NavigationSpeech.register(with: registrar)
    }
  }
}

/// Navigasyonda sesli yönlendirme (D117): telefonun kendi sesiyle okur,
/// konuşurken çalan müziğin sesi kısılır. Sessiz anahtarında da duyulur
/// (navigasyon talimatı), bitince ses oturumu bırakılır.
final class NavigationSpeech: NSObject, FlutterPlugin, AVSpeechSynthesizerDelegate {
  private let synthesizer = AVSpeechSynthesizer()

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "arkada/speech", binaryMessenger: registrar.messenger())
    let instance = NavigationSpeech()
    instance.synthesizer.delegate = instance
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "speak":
      let args = call.arguments as? [String: Any]
      let text = args?["text"] as? String ?? ""
      let lang = args?["lang"] as? String ?? "tr-TR"
      if !text.isEmpty {
        speak(text, lang: lang)
      }
      result(nil)
    case "stop":
      synthesizer.stopSpeaking(at: .immediate)
      release()
      result(nil)
    case "keepScreenOn":
      // Canlı navigasyonda ekran kararmasın (D147).
      let args = call.arguments as? [String: Any]
      UIApplication.shared.isIdleTimerDisabled = args?["on"] as? Bool ?? false
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func speak(_ text: String, lang: String) {
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(
      .playback, mode: .voicePrompt,
      options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
    try? session.setActive(true)
    // En yeni talimat geçerli: önceki cümle kesilir.
    if synthesizer.isSpeaking {
      synthesizer.stopSpeaking(at: .immediate)
    }
    let utterance = AVSpeechUtterance(string: text)
    utterance.voice = AVSpeechSynthesisVoice(language: lang)
    synthesizer.speak(utterance)
  }

  private func release() {
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    if !synthesizer.isSpeaking {
      release()
    }
  }
}
