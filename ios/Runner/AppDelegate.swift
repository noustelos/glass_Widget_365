import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // So that a reminder is also shown while the app is open
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}

/// iOS 27 closes an app that has no scene. Flutter 3.24.5 has no scene delegate of its own, so this is ours:
/// the storyboard named in Info.plist makes the window, and the plugins are registered with what it shows,
/// because the app delegate has no window any more.
@objc(SceneDelegate) class SceneDelegate: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?

  func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
    guard let controller = window?.rootViewController as? FlutterViewController else { return }
    GeneratedPluginRegistrant.register(with: controller)
  }
}
