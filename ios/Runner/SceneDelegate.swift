import Flutter
import UIKit
import FBSDKCoreKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    let appID = Bundle.main.object(forInfoDictionaryKey: "FacebookAppID") as? String ?? ""
    let remaining = URLContexts.filter { context in
      guard !appID.isEmpty, context.url.scheme == "fb" + appID else { return true }
      return !ApplicationDelegate.shared.application(UIApplication.shared, open: context.url,
        sourceApplication: context.options.sourceApplication, annotation: context.options.annotation)
    }
    if !remaining.isEmpty { super.scene(scene, openURLContexts: Set(remaining)) }
  }
}
