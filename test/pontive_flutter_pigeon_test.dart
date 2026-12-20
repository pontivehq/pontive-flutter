import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pontive_flutter/pontive_flutter_pigeon.dart';
import 'package:pontive_flutter/src/messages.g.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('getPlatformVersion', () async {
    final api = FakePontiveFlutterPluginApi(platformVersion: '42');
    final plugin = PigeonPontiveFlutter(api: api);

    expect(await plugin.getPlatformVersion(), '42');
  });
}

/// Fake implementation of the Pigeon API that provides a pre-set response.
class FakePontiveFlutterPluginApi implements PontiveFlutterPluginApi {
  FakePontiveFlutterPluginApi({required this.platformVersion});

  final String platformVersion;

  @override
  Future<String> getPlatformVersion() async {
    return platformVersion;
  }

  @override
  // ignore: non_constant_identifier_names
  BinaryMessenger? get pigeonVar_binaryMessenger => null;

  @override
  // ignore: non_constant_identifier_names
  String get pigeonVar_messageChannelSuffix => '';
}
