import AVFoundation
import CoreMotion
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Without this a tap on a reminder would not reach the app, and one that
    // comes up while the app is open would not be shown.
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    Phone.listen(on: engineBridge.applicationRegistrar.messenger())
    EarthField.listen(on: engineBridge.applicationRegistrar.messenger())
  }
}

/// Answers `lib/core/phone/phone.dart`: torch and screen.
private enum Phone {
  /// What the brightness was before the app changed it. iOS has one brightness
  /// for the whole phone, so it has to be put back.
  private static var before: CGFloat?

  static func listen(on messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "trekperience/phone", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        switch call.method {
        case "torch":
          result(torch(call.arguments as? Bool ?? false))
        case "keepAwake":
          UIApplication.shared.isIdleTimerDisabled = call.arguments as? Bool ?? false
          result(nil)
        case "brightness":
          brightness((call.arguments as? NSNumber)?.doubleValue)
          result(nil)
        case "askToNotify":
          // iOS shows its own mark in the status bar while a walk is recorded.
          result(nil)
        case "quarterTurns":
          result(quarterTurns())
        default:
          result(FlutterMethodNotImplemented)
        }
      }
  }

  /// How often an iPad was turned to the left. On landscapeRight the bottom edge
  /// is on the right, which is one turn.
  private static func quarterTurns() -> Int {
    let scene = UIApplication.shared.connectedScenes.first { $0 is UIWindowScene }
    switch (scene as? UIWindowScene)?.interfaceOrientation {
    case .landscapeRight: return 1
    case .portraitUpsideDown: return 2
    case .landscapeLeft: return 3
    default: return 0
    }
  }

  private static func torch(_ on: Bool) -> Bool {
    guard let camera = AVCaptureDevice.default(for: .video), camera.hasTorch else { return false }
    do {
      try camera.lockForConfiguration()
      defer { camera.unlockForConfiguration() }
      if on {
        try camera.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
      } else {
        camera.torchMode = .off
      }
      return true
    } catch {
      return false
    }
  }

  private static func brightness(_ level: Double?) {
    let scene = UIApplication.shared.connectedScenes.first { $0 is UIWindowScene }
    guard let screen = (scene as? UIWindowScene)?.screen else { return }
    if let level {
      if before == nil { before = screen.brightness }
      screen.brightness = CGFloat(level)
    } else if let was = before {
      screen.brightness = was
      before = nil
    }
  }
}

/// Answers `lib/core/phone/earth_field.dart`: the magnetic field around the
/// phone. The magnetometer alone measures the magnets inside the phone as well.
/// Core Motion takes them out, once the phone has been turned about enough.
private final class EarthField: NSObject, FlutterStreamHandler {
  private let motion = CMMotionManager()

  static func listen(on messenger: FlutterBinaryMessenger) {
    FlutterEventChannel(name: "trekperience/field", binaryMessenger: messenger)
      .setStreamHandler(EarthField())
  }

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    guard motion.isDeviceMotionAvailable, motion.isMagnetometerAvailable else {
      // As an event, so that the page hears of it. What this function returns as
      // an error only ends up in Flutter's log.
      events(FlutterError(code: "NO_SENSOR", message: "This phone has no compass", details: nil))
      return nil
    }
    motion.deviceMotionUpdateInterval = 1.0 / 30
    // Only a frame that knows north keeps the magnetometer running.
    motion.startDeviceMotionUpdates(using: .xMagneticNorthZVertical, to: .main) { data, error in
      if let error {
        events(FlutterError(code: "FAILED", message: error.localizedDescription, details: nil))
      } else if let magnetic = data?.magneticField {
        let isSettled = magnetic.accuracy != .uncalibrated
        events([magnetic.field.x, magnetic.field.y, magnetic.field.z, isSettled ? 1.0 : 0.0])
      }
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    motion.stopDeviceMotionUpdates()
    return nil
  }
}
