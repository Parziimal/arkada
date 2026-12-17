import AVFoundation
import Flutter
import UIKit
import UserNotifications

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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LocalAlerts") {
      LocalAlerts.register(with: registrar)
    }
  }
}

/// Arka planda istek/davet/mesaj/dürt bildirimi (D149). Sunucu yok: uygulama
/// arka planda çalışırken (konum paylaşımı) olayı görüp yerel bildirim
/// gösterir. Dokunulunca açılacak ekran "takeRoute" ile bir kez alınır.
final class LocalAlerts: NSObject, FlutterPlugin, UNUserNotificationCenterDelegate,
  FlutterSceneLifeCycleDelegate
{
  private var route: String?

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "arkada/notifications", binaryMessenger: registrar.messenger())
    let instance = LocalAlerts()
    UNUserNotificationCenter.current().delegate = instance
    registrar.addMethodCallDelegate(instance, channel: channel)
    registrar.addSceneDelegate(instance)
    publishShortcuts()
  }

  /// Simgeye uzun basınca çıkan kısayollar (D152); yön bildirimlerle aynı
  /// yoldan ("takeRoute") gider.
  private static func publishShortcuts() {
    let tr = Locale.preferredLanguages.first?.hasPrefix("tr") ?? false
    func item(_ type: String, _ title: String, _ symbol: String) -> UIApplicationShortcutItem {
      UIApplicationShortcutItem(
        type: type, localizedTitle: title, localizedSubtitle: nil,
        icon: UIApplicationShortcutIcon(systemImageName: symbol), userInfo: nil)
    }
    UIApplication.shared.shortcutItems = [
      item("ghost", tr ? "Hayalet mod" : "Ghost mode", "eye.slash"),
      item("meetups", tr ? "Buluşmalar" : "Meetups", "mappin.and.ellipse"),
      item("friends", tr ? "Arkadaşlar" : "Friends", "person.2"),
    ]
  }

  func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    if let item = connectionOptions?.shortcutItem {
      route = item.type
    }
    return false
  }

  func windowScene(
    _ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem,
    completionHandler: @escaping (Bool) -> Void
  ) -> Bool {
    route = shortcutItem.type
    completionHandler(true)
    return true
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "request":
      // Arka plan paylaşımının kalıcı bildirimi yalnız Android'de var.
      result(true)
    case "requestAlerts":
      UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) {
        granted, _ in
        DispatchQueue.main.async { result(granted) }
      }
    case "show":
      let content = UNMutableNotificationContent()
      content.title = args?["title"] as? String ?? ""
      content.body = args?["body"] as? String ?? ""
      content.sound = .default
      if let route = args?["route"] as? String {
        content.userInfo = ["route": route]
      }
      let id = args?["id"] as? Int ?? 0
      let request = UNNotificationRequest(
        identifier: "arkada-\(id)", content: content, trigger: nil)
      UNUserNotificationCenter.current().add(request)
      result(nil)
    case "cancelAll":
      UNUserNotificationCenter.current().removeAllDeliveredNotifications()
      result(nil)
    case "takeRoute":
      result(route)
      route = nil
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // Uygulama açıkken bildirim gösterilmez (rozetler ve kısa notlar var).
  func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([])
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    if let r = response.notification.request.content.userInfo["route"] as? String {
      route = r
    }
    completionHandler()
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
