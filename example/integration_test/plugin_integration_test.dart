// This is a basic Flutter integration test.
//
// Since integration tests run in a full Flutter application, they can interact
// with the host side of a plugin implementation, unlike Dart unit tests.
//
// For more information about Flutter integration tests, please see
// https://flutter.dev/to/integration-testing

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:pontive_flutter/pontive_flutter.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('getPlatformVersion test', (WidgetTester tester) async {
    final PontiveFlutter plugin = PontiveFlutter();
    final String? version = await plugin.getPlatformVersion();
    // The spike for pontive-spec 64 D14: on iOS the plugin links pontive-swift,
    // resolved by Swift Package Manager from its URL.
    expect(version, contains('pontive-swift'));
  });
}
