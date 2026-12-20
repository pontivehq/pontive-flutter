import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'pontive_flutter_pigeon.dart';

abstract class PontiveFlutterPlatform extends PlatformInterface {
  /// Constructs a PontiveFlutterPlatform.
  PontiveFlutterPlatform() : super(token: _token);

  static final Object _token = Object();

  static PontiveFlutterPlatform _instance = PigeonPontiveFlutter();

  /// The instance of [PontiveFlutterPlatform] to use.
  ///
  /// Defaults to [PigeonPontiveFlutter].
  static PontiveFlutterPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [PontiveFlutterPlatform] when
  /// they register themselves.
  static set instance(PontiveFlutterPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
