import Flutter
import UIKit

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

    // Where the app was installed from: a tag on the numbers, never a gate
    // (lib/services/install_source.dart).
    let installSource = FlutterMethodChannel(
      name: "screw_out/install_source",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    installSource.setMethodCallHandler { call, result in
      if call.method == "installSource" {
        result(AppDelegate.installSource())
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// "testflight", "app_store" or "unknown". Xcode and ad hoc builds embed a
  /// provisioning profile, which store and TestFlight builds never do; the
  /// receipt's file name then tells those two apart. App Review also runs
  /// on a sandbox receipt, so it counts as TestFlight.
  private static func installSource() -> String {
    #if targetEnvironment(simulator)
      return "unknown"
    #else
      if Bundle.main.path(forResource: "embedded", ofType: "mobileprovision") != nil {
        return "unknown"
      }
      switch Bundle.main.appStoreReceiptURL?.lastPathComponent {
      case "sandboxReceipt":
        return "testflight"
      case "receipt":
        return "app_store"
      default:
        return "unknown"
      }
    #endif
  }
}
