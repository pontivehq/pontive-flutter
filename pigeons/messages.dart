// The channels between the Dart API and the native SDKs (pontive-spec 64 §8,
// D15), generated with Pigeon: `dart run pigeon --input pigeons/messages.dart`.
//
// Tokens cross only as far as the app needs them: the refresh token stays in
// the native store (the Keychain, or the Keystore-encrypted file), and Dart
// gets the access token and the ID token.

import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    dartPackageName: 'pontive_flutter',
    kotlinOut: 'android/src/main/kotlin/com/pontive/flutter/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.pontive.flutter'),
    swiftOut: 'ios/pontive_flutter/Sources/pontive_flutter/Messages.g.swift',
  ),
)
/// What the native SDK is made with.
class ConfigurationMessage {
  ConfigurationMessage({
    required this.issuer,
    required this.clientId,
    required this.redirectUri,
    this.postLogoutRedirectUri,
    required this.scopes,
    required this.ephemeralBrowsing,
  });

  String issuer;
  String clientId;
  String redirectUri;
  String? postLogoutRedirectUri;
  List<String> scopes;
  bool ephemeralBrowsing;
}

/// One sign-in's options, forwarded to the hosted page.
class SignInOptionsMessage {
  SignInOptionsMessage({
    this.loginHint,
    required this.uiLocales,
    this.prompt,
    this.organizationId,
    this.resource,
    required this.additionalScopes,
    this.ephemeralBrowsing,
  });

  String? loginHint;
  List<String> uiLocales;
  String? prompt;
  String? organizationId;
  String? resource;
  List<String> additionalScopes;
  bool? ephemeralBrowsing;
}

/// Who is signed in, from the validated ID token.
class UserMessage {
  UserMessage({
    required this.id,
    this.email,
    this.emailVerified,
    this.name,
    this.givenName,
    this.familyName,
    this.picture,
    this.sessionId,
  });

  String id;
  String? email;
  bool? emailVerified;
  String? name;
  String? givenName;
  String? familyName;
  String? picture;
  String? sessionId;
}

/// The tokens Dart sees: never the refresh token.
class CredentialsMessage {
  CredentialsMessage({
    required this.accessToken,
    required this.tokenType,
    this.idToken,
    required this.expiresAtMillis,
    required this.scope,
  });

  String accessToken;
  String tokenType;
  String? idToken;

  /// When the access token expires, in milliseconds since the epoch (UTC).
  int expiresAtMillis;
  List<String> scope;
}

class SessionMessage {
  SessionMessage({required this.user, required this.credentials, required this.offlineAccessUnavailable});

  UserMessage user;
  CredentialsMessage credentials;

  /// The app is not offline-capable, so sign-in fell back to a session-bound refresh token.
  bool offlineAccessUnavailable;
}

/// Whether someone is signed in. With no user, signed out.
class AuthStateMessage {
  AuthStateMessage({this.user});

  UserMessage? user;
}

@HostApi()
abstract class PontiveHostApi {
  /// Makes the native SDK, replacing any made before.
  void configure(ConfigurationMessage configuration);

  @async
  SessionMessage signIn(SignInOptionsMessage options);

  @async
  CredentialsMessage credentials(int minTtlSeconds);

  @async
  CredentialsMessage renew();

  @async
  bool hasValidCredentials();

  @async
  UserMessage? user();

  @async
  void signOut();

  @async
  void clear();

  /// Who is signed in: the current state once the stored session is read,
  /// then each change. Cancelled with the Dart subscription.
  Stream<AuthStateMessage> authState();
}
