import 'messages.g.dart';

/// Who is signed in, read from the validated ID token.
class User {
  const User({
    required this.id,
    this.email,
    this.emailVerified,
    this.name,
    this.givenName,
    this.familyName,
    this.picture,
    this.sessionId,
  });

  /// The user's id (`user_…`).
  final String id;
  final String? email;
  final bool? emailVerified;
  final String? name;
  final String? givenName;
  final String? familyName;
  final String? picture;

  /// The session the ID token was issued in, when it is session-bound.
  final String? sessionId;

  @override
  bool operator ==(Object other) =>
      other is User &&
      other.id == id &&
      other.email == email &&
      other.emailVerified == emailVerified &&
      other.name == name &&
      other.givenName == givenName &&
      other.familyName == familyName &&
      other.picture == picture &&
      other.sessionId == sessionId;

  @override
  int get hashCode => Object.hash(id, email, emailVerified, name, givenName, familyName, picture, sessionId);

  @override
  String toString() => 'User($id)';
}

/// The tokens the app uses. The refresh token stays in the device's secure
/// store, on the native side.
class Credentials {
  const Credentials({
    required this.accessToken,
    this.tokenType = 'Bearer',
    this.idToken,
    required this.expiresAt,
    required this.scope,
  });

  final String accessToken;
  final String tokenType;

  /// The ID token the credentials were issued with, or the last refresh's.
  final String? idToken;

  /// When the access token expires.
  final DateTime expiresAt;

  /// The scopes granted, which may be fewer than asked for.
  final List<String> scope;

  /// Whether the access token has more than [minTtl] left.
  bool isValid({Duration minTtl = Duration.zero, DateTime? now}) =>
      expiresAt.difference(now ?? DateTime.now()) > minTtl;

  /// Whether the grant includes offline access: a refresh token not bound to the browser session.
  bool get hasOfflineAccess => scope.contains('offline_access');

  /// The `Authorization` header value for a call to your API.
  String get authorizationHeader => '$tokenType $accessToken';

  @override
  String toString() => 'Credentials(tokenType: $tokenType, expiresAt: $expiresAt, scope: $scope)';
}

/// Something that went less well than asked during a sign-in, without failing it.
enum SignInWarning {
  /// The app is not offline-capable, so sign-in fell back to a session-bound
  /// refresh token, which ends after the session's idle timeout.
  offlineAccessUnavailable,
}

/// The result of a sign-in: who signed in, and their credentials.
class Session {
  const Session({required this.user, required this.credentials, this.warnings = const []});

  final User user;
  final Credentials credentials;
  final List<SignInWarning> warnings;
}

/// Whether someone is signed in, as [Pontive.state] reports it.
sealed class AuthState {
  const AuthState();
}

/// The stored session is still being read, just after the app starts.
final class AuthLoading extends AuthState {
  const AuthLoading();

  @override
  bool operator ==(Object other) => other is AuthLoading;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'AuthLoading()';
}

final class SignedOut extends AuthState {
  const SignedOut();

  @override
  bool operator ==(Object other) => other is SignedOut;

  @override
  int get hashCode => 1;

  @override
  String toString() => 'SignedOut()';
}

final class SignedIn extends AuthState {
  const SignedIn(this.user);

  final User user;

  @override
  bool operator ==(Object other) => other is SignedIn && other.user == user;

  @override
  int get hashCode => user.hashCode;

  @override
  String toString() => 'SignedIn(${user.id})';
}

extension UserFromMessage on UserMessage {
  User toUser() => User(
    id: id,
    email: email,
    emailVerified: emailVerified,
    name: name,
    givenName: givenName,
    familyName: familyName,
    picture: picture,
    sessionId: sessionId,
  );
}

extension CredentialsFromMessage on CredentialsMessage {
  Credentials toCredentials() => Credentials(
    accessToken: accessToken,
    tokenType: tokenType,
    idToken: idToken,
    expiresAt: DateTime.fromMillisecondsSinceEpoch(expiresAtMillis, isUtc: true),
    scope: List.unmodifiable(scope),
  );
}

extension SessionFromMessage on SessionMessage {
  Session toSession() => Session(
    user: user.toUser(),
    credentials: credentials.toCredentials(),
    warnings: [if (offlineAccessUnavailable) SignInWarning.offlineAccessUnavailable],
  );
}
