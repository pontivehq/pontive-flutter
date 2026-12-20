import 'package:flutter_test/flutter_test.dart';
import 'package:pontive_flutter/pontive_flutter.dart';
import 'package:pontive_flutter/pontive_flutter_pigeon.dart';
import 'package:pontive_flutter/pontive_flutter_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockPontiveFlutterPlatform
    with MockPlatformInterfaceMixin
    implements PontiveFlutterPlatform {
  @override
  Future<String?> getPlatformVersion() => Future.value('42');
}

void main() {
  final initialPlatform = PontiveFlutterPlatform.instance;

  test('PigeonPontiveFlutter is the default instance', () {
    expect(initialPlatform, isInstanceOf<PigeonPontiveFlutter>());
  });

  test('getPlatformVersion', () async {
    PontiveFlutter pontiveFlutterPlugin = PontiveFlutter();
    MockPontiveFlutterPlatform fakePlatform = MockPontiveFlutterPlatform();
    PontiveFlutterPlatform.instance = fakePlatform;

    expect(await pontiveFlutterPlugin.getPlatformVersion(), '42');
  });
}
