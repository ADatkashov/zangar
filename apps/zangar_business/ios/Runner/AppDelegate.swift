import Flutter
import Security
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    clearKeychainOnFirstLaunch(application)
    // Needed by flutter_local_notifications to present and route notifications while in the foreground.
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// The Keychain survives uninstall (Android data does not), so a reinstall must not restore the old
  /// session. Skipped while the device is locked: UserDefaults can then read as empty.
  private func clearKeychainOnFirstLaunch(_ application: UIApplication) {
    let key = "zangar.installed"
    guard application.isProtectedDataAvailable, !UserDefaults.standard.bool(forKey: key) else { return }
    SecItemDelete([kSecClass as String: kSecClassGenericPassword] as CFDictionary)
    UserDefaults.standard.set(true, forKey: key)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
