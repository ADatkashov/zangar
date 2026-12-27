import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  private var pendingInbox = false

  override func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
                      options connectionOptions: UIScene.ConnectionOptions) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    pendingInbox = connectionOptions.shortcutItem?.type == "zangar.inbox"
  }

  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    if pendingInbox { openInbox() }
  }

  override func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem,
                            completionHandler: @escaping (Bool) -> Void) {
    guard shortcutItem.type == "zangar.inbox" else {
      super.windowScene(windowScene, performActionFor: shortcutItem, completionHandler: completionHandler)
      return
    }
    completionHandler(openInbox())
  }

  @discardableResult
  private func openInbox() -> Bool {
    guard let controller = window?.rootViewController as? FlutterViewController else { return false }
    pendingInbox = false
    controller.pushRoute("/business/inbox")
    return true
  }
}
