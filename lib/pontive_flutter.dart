
import 'pontive_flutter_platform_interface.dart';

class PontiveFlutter {
  Future<String?> getPlatformVersion() {
    return PontiveFlutterPlatform.instance.getPlatformVersion();
  }
}
