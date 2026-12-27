import EventKit
import EventKitUI
import Flutter
import UIKit

public final class ZangarCalendarPlugin: NSObject, FlutterPlugin, EKEventEditViewDelegate {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "kz.zangar/calendar", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(ZangarCalendarPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "edit" else { result(FlutterMethodNotImplemented); return }
    // iOS 17+ presents the editor without granting the app calendar access.
    guard #available(iOS 17.0, *),
          let root = UIApplication.shared.connectedScenes.filter({ $0.activationState == .foregroundActive })
            .compactMap({ ($0 as? UIWindowScene)?.keyWindow?.rootViewController }).first,
          root.presentedViewController == nil, root.view.window != nil,
          let args = call.arguments as? [String: Any],
          let title = args["title"] as? String,
          let start = args["start"] as? NSNumber, let end = args["end"] as? NSNumber,
          end.doubleValue > start.doubleValue else { result(false); return }
    let store = EKEventStore()
    let event = EKEvent(eventStore: store)
    event.title = title
    event.startDate = Date(timeIntervalSince1970: start.doubleValue / 1000)
    event.endDate = Date(timeIntervalSince1970: end.doubleValue / 1000)
    let editor = EKEventEditViewController()
    editor.eventStore = store
    editor.event = event
    editor.editViewDelegate = self
    root.present(editor, animated: true)
    result(true)
  }

  public func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) {
    controller.dismiss(animated: true)
  }
}
