import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pontive_flutter/pontive_flutter.dart';
import 'package:pontive_flutter/src/messages.g.dart';

/// The platform side, as the Dart side sees it.
class FakeHost implements PontiveHostApi {
  ConfigurationMessage? configured;
  PlatformException? configureError;
  SignInOptionsMessage? signedInWith;
  int? minTtl;
  final states = StreamController<AuthStateMessage>.broadcast();
  Object? next;

  Future<T> answer<T>() async {
    final value = next;
    if (value is PlatformException) throw value;
    return value as T;
  }

  @override
  Future<void> configure(ConfigurationMessage configuration) async {
    if (configureError != null) throw configureError!;
    configured = configuration;
  }

  @override
  Future<SessionMessage> signIn(SignInOptionsMessage options) {
    signedInWith = options;
    return answer();
  }

  @override
  Future<CredentialsMessage> credentials(int minTtlSeconds) {
    minTtl = minTtlSeconds;
    return answer();
  }

  @override
  Future<CredentialsMessage> renew() => answer();

  @override
  Future<bool> hasValidCredentials() => answer();

  @override
  Future<UserMessage?> user() => answer();

  @override
  Future<void> signOut() async {}

  @override
  Future<void> clear() async {}

  @override
  Stream<AuthStateMessage> authState() => states.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final ada = UserMessage(id: 'user_1', email: 'ada@example.com', emailVerified: true);

CredentialsMessage tokens({int expiresAtMillis = 1893456000000}) => CredentialsMessage(
  accessToken: 'at',
  tokenType: 'Bearer',
  idToken: 'id',
  expiresAtMillis: expiresAtMillis,
  scope: ['openid', 'offline_access'],
);

PontiveConfiguration config({String issuer = 'https://acme.auth.us.pontive.com/'}) =>
    PontiveConfiguration(issuer: issuer, clientId: 'app_1', redirectUri: 'com.acme.app://auth', scopes: ['email']);

void main() {
  late FakeHost host;
  setUp(() => host = FakeHost());

  test('configures the platform SDK: the issuer without its slash, openid always asked for', () async {
    final pontive = Pontive.withApi(config(), host);
    await pontive.hasValidCredentials().catchError((_) => false);
    expect(host.configured!.issuer, 'https://acme.auth.us.pontive.com');
    expect(host.configured!.clientId, 'app_1');
    expect(host.configured!.redirectUri, 'com.acme.app://auth');
    expect(host.configured!.scopes, ['openid', 'email']);
    expect(host.configured!.ephemeralBrowsing, isFalse);
  });

  test('is loading until the platform has read the stored session, then follows it', () async {
    final pontive = Pontive.withApi(config(), host);
    expect(pontive.currentState, const AuthLoading());
    final seen = <AuthState>[];
    final sub = pontive.state.listen(seen.add);
    await pumpEventQueue();
    host.states.add(AuthStateMessage(user: ada));
    await pumpEventQueue();
    host.states.add(AuthStateMessage());
    await pumpEventQueue();
    expect(seen, [
      const AuthLoading(),
      SignedIn(const User(id: 'user_1', email: 'ada@example.com', emailVerified: true)),
      const SignedOut(),
    ]);
    await sub.cancel();
  });

  test('signs in with the options, returns the session and says who is signed in', () async {
    final pontive = Pontive.withApi(config(), host);
    host.next = SessionMessage(user: ada, credentials: tokens(), offlineAccessUnavailable: true);
    final session = await pontive.signIn(const SignInOptions(prompt: 'create', loginHint: 'ada@example.com'));
    expect(host.signedInWith!.prompt, 'create');
    expect(host.signedInWith!.loginHint, 'ada@example.com');
    expect(host.signedInWith!.uiLocales, isEmpty);
    expect(session.user.email, 'ada@example.com');
    expect(session.credentials.authorizationHeader, 'Bearer at');
    expect(session.credentials.expiresAt, DateTime.utc(2030));
    expect(session.credentials.hasOfflineAccess, isTrue);
    expect(session.warnings, [SignInWarning.offlineAccessUnavailable]);
    expect(pontive.currentState, isA<SignedIn>());
  });

  test('asks for credentials with their minimum time to live in seconds', () async {
    final pontive = Pontive.withApi(config(), host);
    host.next = tokens(expiresAtMillis: DateTime.now().add(const Duration(minutes: 10)).millisecondsSinceEpoch);
    final credentials = await pontive.credentials(minTtl: const Duration(minutes: 2));
    expect(host.minTtl, 120);
    expect(credentials.isValid(minTtl: const Duration(minutes: 5)), isTrue);
    expect(credentials.isValid(minTtl: const Duration(minutes: 15)), isFalse);
  });

  test('rebuilds each platform error as its exception', () async {
    final pontive = Pontive.withApi(config(), host);
    Future<PontiveException> fails(String code, [Object? details]) async {
      host.next = PlatformException(code: code, message: 'why', details: details);
      try {
        await pontive.renew();
      } on PontiveException catch (e) {
        return e;
      }
      fail('$code did not throw');
    }

    expect(await fails('user_cancelled'), isA<UserCancelledException>());
    expect(await fails('session_expired'), isA<SessionExpiredException>());
    expect(await fails('no_credentials'), isA<NoCredentialsException>());
    expect(await fails('network'), isA<NetworkException>());
    expect(await fails('configuration'), isA<ConfigurationException>());
    final oauth = await fails('token_oauth', {'code': 'invalid_grant', 'description': 'gone'}) as OAuthException;
    expect((oauth.code, oauth.description, oauth.message), ('invalid_grant', 'gone', 'why'));
    final issuer = await fails('issuer_mismatch', {'expected': 'a', 'received': null}) as IssuerMismatchException;
    expect((issuer.expected, issuer.received), ('a', null));
  });

  test(
    'a configuration the platform refuses throws from every call, keeps the state loading, and is reported',
    () async {
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      addTearDown(() => FlutterError.onError = previous);

      host.configureError = PlatformException(code: 'configuration', message: 'The issuer is not a URL: x');
      final pontive = Pontive.withApi(config(issuer: 'x'), host);
      await expectLater(pontive.user(), throwsA(isA<ConfigurationException>()));
      await expectLater(pontive.signIn(), throwsA(isA<ConfigurationException>()));
      expect(pontive.currentState, const AuthLoading());
      expect(reported.single.library, 'pontive_flutter');
      expect(reported.single.exception, isA<ConfigurationException>());
    },
  );

  test('signing out says so at once', () async {
    final pontive = Pontive.withApi(config(), host);
    host.states.add(AuthStateMessage(user: ada));
    await pontive.signOut();
    expect(pontive.currentState, const SignedOut());
  });

  test('fromEnvironment names the first value the build did not define', () {
    expect(
      PontiveConfiguration.fromEnvironment,
      throwsA(
        isA<ConfigurationException>().having(
          (e) => e.message,
          'message',
          'Set PONTIVE_ISSUER: run the app with --dart-define-from-file=pontive.json.',
        ),
      ),
    );
  });
}
