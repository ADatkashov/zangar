import Flutter
import LocalAuthentication

/// Notices a change of the enrolled biometrics: iOS gives an opaque "domain state" that changes when a finger or face is
/// added or removed. No prompt is shown and no biometric data is read.
public class ZangarAppLockPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "kz.zangar/app_lock", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(ZangarAppLockPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "supported":
      result(true)
    case "mark":
      result(current().state)
    case "check":
      let marker = (call.arguments as? [String: Any])?["marker"] as? String
      let now = current()
      if let state = now.state {
        result(state == marker)
      } else if now.removed {
        result(false)
      } else {
        result(nil)
      }
    case "clear":
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func current() -> (state: String?, removed: Bool) {
    let context = LAContext()
    var error: NSError?
    if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
      return (context.evaluatedPolicyDomainState?.base64EncodedString(), false)
    }
    let code = error.flatMap { LAError.Code(rawValue: $0.code) }
    return (nil, code == .biometryNotEnrolled || code == .passcodeNotSet)
  }
}
