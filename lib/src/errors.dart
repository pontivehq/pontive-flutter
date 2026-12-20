import 'package:flutter/services.dart';

/// Every error the SDK throws is a [PontiveException] (pontive-spec 64 §8),
/// the same on iOS and Android. Its [message] can be shown.
sealed class PontiveException implements Exception {
  const PontiveException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';

  /// Rebuilds the native SDK's error from the code the plugin sends.
  static PontiveException fromPlatform(PlatformException e) {
    final message = e.message ?? e.code;
    final details = e.details is Map ? (e.details as Map).cast<Object?, Object?>() : const <Object?, Object?>{};
    String? detail(String key) => details[key] as String?;
    return switch (e.code) {
      'configuration' => ConfigurationException(message),
      'not_configured' => ConfigurationException(message),
      'user_cancelled' => UserCancelledException(message),
      'browser_not_available' => BrowserNotAvailableException(message),
      'state_mismatch' => StateMismatchException(message),
      'issuer_mismatch' => IssuerMismatchException(
        message,
        expected: detail('expected') ?? '',
        received: detail('received'),
      ),
      'authorization' => AuthorizationException(
        message,
        code: detail('code') ?? '',
        description: detail('description'),
      ),
      'missing_code' => MissingCodeException(message),
      'web_auth_failed' => WebAuthFailedException(message),
      'token_oauth' => OAuthException(message, code: detail('code') ?? '', description: detail('description')),
      'invalid_response' => InvalidResponseException(message),
      'invalid_id_token' => InvalidIdTokenException(message),
      'network' => NetworkException(message),
      'no_credentials' => NoCredentialsException(message),
      'no_refresh_token' => NoRefreshTokenException(message),
      'session_expired' => SessionExpiredException(message),
      _ => StorageException(message),
    };
  }
}

/// The configuration is incomplete or does not fit the app.
final class ConfigurationException extends PontiveException {
  const ConfigurationException(super.message);
}

/// The browser leg of sign-in or sign-out.
sealed class WebAuthException extends PontiveException {
  const WebAuthException(super.message);
}

/// The user closed the sign-in page. Apps usually ignore this one.
final class UserCancelledException extends WebAuthException {
  const UserCancelledException([super.message = 'The user cancelled sign-in.']);
}

/// No browser on the device can open the sign-in page (Android).
final class BrowserNotAvailableException extends WebAuthException {
  const BrowserNotAvailableException(super.message);
}

/// The redirect came back without the `state` this sign-in sent: it is not ours to finish.
final class StateMismatchException extends WebAuthException {
  const StateMismatchException(super.message);
}

/// The redirect named an issuer other than the configured one (RFC 9207).
final class IssuerMismatchException extends WebAuthException {
  const IssuerMismatchException(super.message, {required this.expected, this.received});

  final String expected;
  final String? received;
}

/// The authorization server answered with an OAuth error on the redirect.
final class AuthorizationException extends WebAuthException {
  const AuthorizationException(super.message, {required this.code, this.description});

  final String code;
  final String? description;
}

/// The redirect carried no authorization code.
final class MissingCodeException extends WebAuthException {
  const MissingCodeException(super.message);
}

/// The sign-in page could not be shown, or the browser failed to return a result.
final class WebAuthFailedException extends WebAuthException {
  const WebAuthFailedException(super.message);
}

/// The token endpoint and the tokens it returned.
sealed class TokenException extends PontiveException {
  const TokenException(super.message);
}

/// The token endpoint answered with an OAuth error (RFC 6749 §5.2).
final class OAuthException extends TokenException {
  const OAuthException(super.message, {required this.code, this.description});

  final String code;
  final String? description;
}

/// The issuer answered with something that is not what was asked for.
final class InvalidResponseException extends TokenException {
  const InvalidResponseException(super.message);
}

/// The ID token failed validation.
final class InvalidIdTokenException extends TokenException {
  const InvalidIdTokenException(super.message);
}

/// A transport failure talking to the issuer.
final class NetworkException extends TokenException {
  const NetworkException(super.message);
}

/// The stored credentials.
sealed class CredentialsException extends PontiveException {
  const CredentialsException(super.message);
}

/// Nobody is signed in.
final class NoCredentialsException extends CredentialsException {
  const NoCredentialsException(super.message);
}

/// The access token expired and there is no refresh token to renew it.
final class NoRefreshTokenException extends CredentialsException {
  const NoRefreshTokenException(super.message);
}

/// The refresh token was refused: the session ended, was revoked, or the
/// token was already rotated. The user must sign in again.
final class SessionExpiredException extends CredentialsException {
  const SessionExpiredException(super.message);
}

/// Reading or writing the stored credentials failed.
final class StorageException extends CredentialsException {
  const StorageException(super.message);
}
