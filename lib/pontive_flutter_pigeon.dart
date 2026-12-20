import 'package:flutter/foundation.dart';

import 'pontive_flutter_platform_interface.dart';
import 'src/messages.g.dart';

/// An implementation of [PontiveFlutterPlatform] that uses Pigeon, for
/// non-web platforms.
class PigeonPontiveFlutter extends PontiveFlutterPlatform {
  /// Creates a new plugin implementation instance.
  PigeonPontiveFlutter({@visibleForTesting PontiveFlutterPluginApi? api})
    : _hostApi = api ?? PontiveFlutterPluginApi();

  final PontiveFlutterPluginApi _hostApi;

  @override
  Future<String?> getPlatformVersion() async {
    return _hostApi.getPlatformVersion();
  }
}
