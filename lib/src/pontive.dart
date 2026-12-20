import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'configuration.dart';
import 'errors.dart';
import 'messages.g.dart';
import 'models.dart';

/// Signs people in to your app on Pontive's hosted sign-in page, in the system
/// browser, and keeps their tokens on the device (pontive-spec 64 §8).
///
/// Make one for the whole app. Each call goes to the platform's own SDK,
/// pontive-swift on iOS and pontive-android on Android, which hold the tokens
/// in the Keychain or a file encrypted with an Android Keystore key.
class Pontive {
  /// Makes the platform's SDK with [configuration], replacing any made before.
  Pontive(PontiveConfiguration configuration) : this._(configuration, PontiveHostApi());

  /// From `PONTIVE_ISSUER`, `PONTIVE_CLIENT_ID` and `PONTIVE_REDIRECT_URI`:
  /// `flutter run --dart-define-from-file=pontive.json`.
  factory Pontive.fromEnvironment() => Pontive(PontiveConfiguration.fromEnvironment());

  @visibleForTesting
  Pontive.withApi(PontiveConfiguration configuration, PontiveHostApi api) : this._(configuration, api);

  Pontive._(this.configuration, this._api) {
    _configured = _translate(
      () => _api.configure(
        ConfigurationMessage(
          issuer: configuration.issuer,
          clientId: configuration.clientId,
          redirectUri: configuration.redirectUri,
          postLogoutRedirectUri: configuration.postLogoutRedirectUri,
          scopes: configuration.scopes,
          ephemeralBrowsing: configuration.ephemeralBrowsing,
        ),
      ),
    );
    // A configuration that failed leaves the state loading, and each call throws why. It is
    // also reported, since an app that only watches the state would otherwise wait in silence.
    _configured.then(
      (_) {
        _subscription = _api.authState().listen((message) {
          final user = message.user;
          _update(user == null ? const SignedOut() : SignedIn(user.toUser()));
        });
      },
      onError: (Object error, StackTrace stack) => FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'pontive_flutter',
          context: ErrorDescription('while making Pontive'),
          informationCollector: () => [
            ErrorHint(
              'Made before runApp? Call WidgetsFlutterBinding.ensureInitialized() first: '
              'Pontive calls the platform as it is made.',
            ),
          ],
        ),
      ),
    );
  }

  final PontiveConfiguration configuration;
  final PontiveHostApi _api;
  late final Future<void> _configured;
  StreamSubscription<AuthStateMessage>? _subscription;
  final StreamController<AuthState> _states = StreamController.broadcast();
  AuthState _current = const AuthLoading();

  /// Who is signed in now: [AuthLoading] until the stored session is read.
  AuthState get currentState => _current;

  /// [currentState], then each change: a sign-in, a sign-out, or a session
  /// that ended on the server.
  Stream<AuthState> get state async* {
    yield _current;
    yield* _states.stream;
  }

  /// Signs in on the hosted page: authorization code and PKCE, the `state`
  /// and issuer checked, the ID token validated, the credentials stored.
  ///
  /// Throws [UserCancelledException] when the user closes the page.
  Future<Session> signIn([SignInOptions options = const SignInOptions()]) async {
    final session = (await _call(
      () => _api.signIn(
        SignInOptionsMessage(
          loginHint: options.loginHint,
          uiLocales: options.uiLocales,
          prompt: options.prompt,
          organizationId: options.organizationId,
          resource: options.resource,
          additionalScopes: options.additionalScopes,
          ephemeralBrowsing: options.ephemeralBrowsing,
        ),
      ),
    )).toSession();
    _update(SignedIn(session.user));
    return session;
  }

  /// A valid access token for your API, refreshed first when it has less than [minTtl] left.
  Future<Credentials> credentials({Duration minTtl = const Duration(seconds: 60)}) async =>
      (await _call(() => _api.credentials(minTtl.inSeconds))).toCredentials();

  /// Refreshes the tokens now, whatever their expiry.
  Future<Credentials> renew() async => (await _call(_api.renew)).toCredentials();

  /// Whether stored credentials can give an access token, refreshing if needed.
  Future<bool> hasValidCredentials() => _call(_api.hasValidCredentials);

  /// Who is signed in, from the stored ID token, or null.
  Future<User?> user() async => (await _call(_api.user))?.toUser();

  /// Revokes the refresh token, ends the browser session, and clears the stored tokens.
  Future<void> signOut() async {
    await _call(_api.signOut);
    _update(const SignedOut());
  }

  /// Forgets the stored tokens without contacting the issuer.
  Future<void> clear() async {
    await _call(_api.clear);
    _update(const SignedOut());
  }

  /// Stops following the platform's state. The stored session is kept.
  Future<void> dispose() async {
    await _subscription?.cancel();
    await _states.close();
  }

  void _update(AuthState next) {
    if (next == _current) return;
    _current = next;
    if (!_states.isClosed) _states.add(next);
  }

  /// Every call waits for the platform's SDK to be made: a refused configuration throws from each.
  Future<T> _call<T>(Future<T> Function() body) async {
    await _configured;
    return _translate(body);
  }

  static Future<T> _translate<T>(Future<T> Function() body) async {
    try {
      return await body();
    } on PlatformException catch (e) {
      throw PontiveException.fromPlatform(e);
    }
  }
}
