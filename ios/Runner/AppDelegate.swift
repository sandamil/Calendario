import UIKit
import Flutter

@UIApplicationMain
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
//    // This is required to make any communication available in the action isolate.
//       FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { (registry) in
//           GeneratedPluginRegistrant.register(with: registry)
//       }

      if #available(iOS 10.0, *) {
        UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
      }

    GeneratedPluginRegistrant.register(with: self)
    let result = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(name: "calendario/consent", binaryMessenger: controller.binaryMessenger)
      channel.setMethodCallHandler { call, result in
        if call.method == "getTCString" {
          result(UserDefaults.standard.string(forKey: "IABTCF_TCString"))
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }
    return result
  }
}
