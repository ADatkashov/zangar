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
    let directions = FlutterMethodChannel(
      name: "kz.zangar.zangar_pro/directions",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    directions.setMethodCallHandler { call, result in
      DirectionsChannel.handle(call, result: result)
    }
  }
}

/// Same contract as the Android MainActivity: {street, latitude, longitude} or a bare street string,
/// opened as a Google Maps directions link (the Google Maps app when installed, otherwise Safari).
enum DirectionsChannel {
  static func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "openDirections" else {
      result(FlutterMethodNotImplemented)
      return
    }
    let args = call.arguments as? [String: Any]
    let street = ((args?["street"] as? String) ?? (call.arguments as? String))?
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let latitude = (args?["latitude"] as? NSNumber)?.doubleValue
    let longitude = (args?["longitude"] as? NSNumber)?.doubleValue
    if latitude == nil && longitude == nil && (street ?? "").isEmpty {
      result(FlutterError(code: "invalid_address", message: nil, details: nil))
      return
    }
    let destination: String
    if let latitude = latitude, let longitude = longitude {
      destination = "\(latitude),\(longitude)"
    } else {
      destination = "\(street ?? ""), Almaty, Kazakhstan"
    }
    var url = URLComponents(string: "https://www.google.com/maps/dir/")!
    url.queryItems = [
      URLQueryItem(name: "api", value: "1"),
      URLQueryItem(name: "destination", value: destination),
    ]
    UIApplication.shared.open(url.url!, options: [:]) { opened in
      result(opened ? nil : FlutterError(code: "map_unavailable", message: nil, details: nil))
    }
  }
}
