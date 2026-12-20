import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pontive_flutter/pontive_flutter.dart';

/// On a device: the plugin reaches the platform's SDK, which reads its empty
/// store, and a sign-in gets as far as asking an issuer that does not answer.
/// CI checks the Android redirect's scheme in the merged manifest.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final pontive = Pontive(
    PontiveConfiguration(
      // Nothing listens on this port.
      issuer: 'https://127.0.0.1:9',
      clientId: 'app_test',
      redirectUri: 'com.pontive.pontiveflutterexample://auth',
    ),
  );

  testWidgets('nobody is signed in on a new install', (tester) async {
    await pontive.clear();
    expect(await pontive.state.firstWhere((s) => s is! AuthLoading), const SignedOut());
    expect(await pontive.user(), isNull);
    expect(await pontive.hasValidCredentials(), isFalse);
    await expectLater(pontive.credentials(), throwsA(isA<NoCredentialsException>()));
  });

  testWidgets('a sign-in reaches the issuer, and says it could not', (tester) async {
    await expectLater(pontive.signIn(), throwsA(isA<NetworkException>()));
  });
}
