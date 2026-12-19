import Flutter
import UIKit
import FBSDKCoreKit
import FBSDKLoginKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private lazy var facebookLogin = LoginManager()
  private var facebookChannel: FlutterMethodChannel?
  private var facebookPending = false

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "StroykaFacebookLogin") else { return }
    let channel = FlutterMethodChannel(name: "stroyka/facebook_ios", binaryMessenger: registrar.messenger())
    facebookChannel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "login", let self else { result(FlutterMethodNotImplemented); return }
      self.loginFacebook(call, result: result)
    }
  }

  private func loginFacebook(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let info = Bundle.main.infoDictionary ?? [:]
    let appID = info["FacebookAppID"] as? String ?? ""
    let clientToken = info["FacebookClientToken"] as? String ?? ""
    let schemes = (info["CFBundleURLTypes"] as? [[String: Any]] ?? []).flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
    guard !appID.isEmpty, appID.allSatisfy({ $0.isNumber }), !clientToken.isEmpty,
          !clientToken.contains("$("), schemes.contains("fb" + appID) else {
      result(FlutterError(code: "facebook-configuration-missing", message: "Facebook iOS configuration is incomplete.", details: nil)); return
    }
    guard !facebookPending, let args = call.arguments as? [String: Any],
          let nonce = args["nonce"] as? String, nonce.count == 64,
          let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first(where: { $0.activationState == .foregroundActive }),
          var presenter = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController,
          let config = LoginConfiguration(permissions: ["email", "public_profile"], tracking: .limited, nonce: nonce) else {
      result(FlutterError(code: "facebook-login-unavailable", message: "Facebook login cannot begin.", details: nil)); return
    }
    while let presented = presenter.presentedViewController { presenter = presented }
    facebookPending = true
    facebookLogin.logOut()
    facebookLogin.logIn(viewController: presenter, configuration: config) { [weak self] response in
      DispatchQueue.main.async {
        self?.facebookPending = false
        switch response {
        case .cancelled: result(["cancelled": true])
        case .failed: result(FlutterError(code: "facebook-login-failed", message: "Facebook login could not finish.", details: nil))
        case .success(_, _, let accessToken):
          if let token = AuthenticationToken.current?.tokenString, !token.isEmpty {
            result(["token": token, "limited": true])
          } else if let token = accessToken?.tokenString, !token.isEmpty {
            result(["token": token, "limited": false])
          } else {
            result(FlutterError(code: "facebook-token-missing", message: "Facebook returned no credential.", details: nil))
          }
        }
      }
    }
  }
}
