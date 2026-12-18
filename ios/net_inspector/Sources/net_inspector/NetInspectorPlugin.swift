import CoreMotion
import Flutter
import UIKit

public final class NetInspectorPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  private let motion = CMMotionManager()
  private var sink: FlutterEventSink?
  private var thresholdG = 1.8
  private var debounce: TimeInterval = 0.5
  private var lastShake: TimeInterval = 0
  private var gravity = (x: 0.0, y: 0.0, z: 0.0)

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = NetInspectorPlugin()
    let infoChannel = FlutterMethodChannel(
      name: "dev.ritikpatle.net_inspector/shake_info",
      binaryMessenger: registrar.messenger()
    )
    infoChannel.setMethodCallHandler { call, result in
      if call.method == "isAvailable" {
        result(
          instance.motion.isDeviceMotionAvailable
            || instance.motion.isAccelerometerAvailable
        )
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    let shakeChannel = FlutterEventChannel(
      name: "dev.ritikpatle.net_inspector/shake",
      binaryMessenger: registrar.messenger()
    )
    shakeChannel.setStreamHandler(instance)
  }

  public func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    let args = arguments as? [String: Any]
    thresholdG = (args?["thresholdG"] as? NSNumber)?.doubleValue ?? 1.8
    debounce = ((args?["debounceMs"] as? NSNumber)?.doubleValue ?? 500) / 1000

    if motion.isDeviceMotionAvailable {
      sink = events
      motion.deviceMotionUpdateInterval = 1.0 / 20
      motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
        guard let a = data?.userAcceleration else { return }
        self?.check(a.x, a.y, a.z)
      }
      events("listening")
    } else if motion.isAccelerometerAvailable {
      sink = events
      motion.accelerometerUpdateInterval = 1.0 / 20
      motion.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
        guard let self = self, let a = data?.acceleration else { return }
        self.gravity = (
          0.8 * self.gravity.x + 0.2 * a.x,
          0.8 * self.gravity.y + 0.2 * a.y,
          0.8 * self.gravity.z + 0.2 * a.z
        )
        self.check(
          a.x - self.gravity.x,
          a.y - self.gravity.y,
          a.z - self.gravity.z
        )
      }
      events("listening")
    } else {
      events("unavailable")
    }
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    motion.stopDeviceMotionUpdates()
    motion.stopAccelerometerUpdates()
    sink = nil
    return nil
  }

  private func check(_ x: Double, _ y: Double, _ z: Double) {
    let now = Date().timeIntervalSince1970
    guard ShakeMath.isShake(x: x, y: y, z: z, thresholdG: thresholdG),
      now - lastShake > debounce
    else { return }
    lastShake = now
    sink?("shake")
  }
}
