import AVKit
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var airPlayPicker: AVRoutePickerView?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()
    LiveActivityManager.shared.register(with: messenger)
    EqualizerPlugin.shared.register(with: messenger)
    SongloftBackendPlugin.shared.register(with: messenger)

    let airPlayChannel = FlutterMethodChannel(
      name: "com.songloft/airplay", binaryMessenger: messenger)
    airPlayChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "showPicker" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(self?.showAirPlayPicker() ?? false)
    }
  }
  private func showAirPlayPicker() -> Bool {
    let window = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .filter { $0.activationState == .foregroundActive }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow }
    guard let window else { return false }

    let picker = airPlayPicker ?? AVRoutePickerView(
      frame: CGRect(x: 0, y: 0, width: 44, height: 44))
    picker.prioritizesVideoDevices = false
    picker.alpha = 0.01
    picker.accessibilityElementsHidden = true
    if picker.superview !== window {
      picker.removeFromSuperview()
      window.insertSubview(picker, at: 0)
    }
    airPlayPicker = picker
    guard let button = picker.subviews.compactMap({ $0 as? UIButton }).first else {
      return false
    }
    button.sendActions(for: .touchUpInside)
    return true
  }
}
