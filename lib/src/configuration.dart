import 'errors.dart';

/// What a [Pontive] is made with: the instance, and this app as registered on it.
class PontiveConfiguration {
  /// The scopes asked for by default. `offline_access` keeps the user signed
  /// in after the browser session ends (pontive-spec 64 §3.5).
  static const List<String> defaultScopes = ['openid', 'email', 'profile', 'offline_access'];

  PontiveConfiguration({
    required String issuer,
    required this.clientId,
    required this.redirectUri,
    this.postLogoutRedirectUri,
    List<String> scopes = defaultScopes,
    this.ephemeralBrowsing = false,
  }) : issuer = issuer.replaceFirst(RegExp(r'/+$'), ''),
       // Without `openid` there is no ID token to validate.
       scopes = scopes.contains('openid') ? List.unmodifiable(scopes) : List.unmodifiable(['openid', ...scopes]);

  /// Reads `PONTIVE_ISSUER`, `PONTIVE_CLIENT_ID` and `PONTIVE_REDIRECT_URI`
  /// from the build's environment: `flutter run --dart-define-from-file=pontive.json`.
  ///
  /// Throws a [ConfigurationException] naming the first one that is not set.
  factory PontiveConfiguration.fromEnvironment() {
    const issuer = String.fromEnvironment('PONTIVE_ISSUER');
    const clientId = String.fromEnvironment('PONTIVE_CLIENT_ID');
    const redirectUri = String.fromEnvironment('PONTIVE_REDIRECT_URI');
    for (final (name, value) in [
      ('PONTIVE_ISSUER', issuer),
      ('PONTIVE_CLIENT_ID', clientId),
      ('PONTIVE_REDIRECT_URI', redirectUri),
    ]) {
      if (value.trim().isEmpty) {
        throw ConfigurationException('Set $name: run the app with --dart-define-from-file=pontive.json.');
      }
    }
    return PontiveConfiguration(issuer: issuer.trim(), clientId: clientId.trim(), redirectUri: redirectUri.trim());
  }

  /// The instance's issuer, such as `https://acme.auth.us.pontive.com`, without a trailing slash.
  final String issuer;

  /// The native app's client id (`app_…`).
  final String clientId;

  /// The redirect URI registered on the app: the iOS bundle ID, lowercased,
  /// then `://auth` (pontive-spec 64 D13), the same on iOS and Android.
  final String redirectUri;

  /// Where the browser returns after sign-out. The redirect URI when null.
  final String? postLogoutRedirectUri;

  final List<String> scopes;

  /// An ephemeral browser session shares no cookies with the browser: no single sign-on with it.
  final bool ephemeralBrowsing;
}

/// Options for one sign-in, forwarded to the hosted page.
class SignInOptions {
  const SignInOptions({
    this.loginHint,
    this.uiLocales = const [],
    this.prompt,
    this.organizationId,
    this.resource,
    this.additionalScopes = const [],
    this.ephemeralBrowsing,
  });

  /// Pre-fills the login ID on the hosted page.
  final String? loginHint;

  /// The languages to show the hosted page in, most preferred first.
  final List<String> uiLocales;

  /// `login` forces a fresh sign-in, `create` opens sign-up, `consent` asks again.
  final String? prompt;

  /// Signs in into this organization.
  final String? organizationId;

  /// The API to issue the access token for (RFC 8707): its identifier.
  final String? resource;

  /// Extra scopes for this sign-in only, added to the configured ones.
  final List<String> additionalScopes;

  /// Overrides [PontiveConfiguration.ephemeralBrowsing] for this sign-in.
  final bool? ephemeralBrowsing;
}
