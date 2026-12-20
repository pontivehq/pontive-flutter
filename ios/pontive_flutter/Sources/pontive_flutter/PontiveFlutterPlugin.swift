import Flutter
import Pontive
import UIKit

public class PontiveFlutterPlugin: NSObject, FlutterPlugin, PontiveFlutterPluginApi {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = PontiveFlutterPlugin()
    PontiveFlutterPluginApiSetup.setUp(binaryMessenger: registrar.messenger(), api: instance)
  }

  public func getPlatformVersion() throws -> String {
    return "iOS " + UIDevice.current.systemVersion + ", pontive-swift " + PontiveSDK.version
  }
}
