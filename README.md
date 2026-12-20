# Pontive for Flutter

Sign users in to your Flutter app with [Pontive](https://pontive.com), on iOS and Android.

The plugin opens Pontive's hosted sign-in page in the system browser, so every sign-in method your
instance has on (passwords, email codes, passkeys, social providers, MFA) works without any sign-in
screens in your app. It then keeps the user's tokens on the device and hands you a valid access token
whenever you call your API.

It is a thin layer over Pontive's native SDKs, [pontive-swift](https://github.com/pontivehq/pontive-swift)
and [pontive-android](https://github.com/pontivehq/pontive-android), which do the work:

- OAuth 2.0 authorization code with PKCE, `state`, `nonce` and issuer (`iss`) checks, as a public client
  (no secret in the app).
- ID tokens verified against the issuer's keys.
- Refresh handled for you, one at a time, so token rotation never logs a user out.
- Tokens in the iOS Keychain, or encrypted with an Android Keystore key and kept out of backups. The
  refresh token never reaches Dart.

## Requirements

Flutter 3.44 or later, with Swift Package Manager on (Flutter's default since 3.44). iOS 15 or later,
and Android 8.0 (API 26) or later.

## Set up your app in Pontive

1. In the dashboard, choose **Create app**, then **Mobile** and **Flutter**, and enter your iOS bundle ID
   and your Android package name.
2. The app is created with `com.acme.app://auth` as its redirect URI: your iOS bundle ID in lowercase,
   then `://auth`. Both platforms use it.
3. Copy the instance's **issuer** and the app's **client ID**.

New native apps keep users signed in across days (*offline access*). If an app has it off, sign-in still
works, but the session ends after the instance's idle timeout (30 minutes by default), and
`Session.warnings` contains `SignInWarning.offlineAccessUnavailable` to tell you why.

## Install

```sh
flutter pub add pontive_flutter
```

On Android, set the redirect's scheme in `android/app/build.gradle.kts` (the iOS bundle ID in
lowercase) and raise `minSdk` to 26:

```kotlin
android {
    defaultConfig {
        minSdk = 26
        manifestPlaceholders["pontiveRedirectScheme"] = "com.acme.app"
    }
}
```

iOS needs nothing more: the browser hands the redirect straight back to the plugin.

Put the values in `pontive.json`, next to `pubspec.yaml`:

```json
{
  "PONTIVE_ISSUER": "https://acme.auth.us.pontive.com",
  "PONTIVE_CLIENT_ID": "app_…",
  "PONTIVE_REDIRECT_URI": "com.acme.app://auth"
}
```

and run the app with them:

```sh
flutter run --dart-define-from-file=pontive.json
```

## Use it

```dart
import 'package:pontive_flutter/pontive_flutter.dart';

// Make one, and keep it for the life of the app.
final pontive = Pontive.fromEnvironment();

// Sign in.
final session = await pontive.signIn();
print(session.user.email ?? session.user.id);

// Call your API: a valid access token, refreshed first if needed.
final credentials = await pontive.credentials();
request.headers['Authorization'] = credentials.authorizationHeader;

// Sign out: revokes the refresh token, ends the browser session, clears the stored tokens.
await pontive.signOut();
```

### Who is signed in

`pontive.state` is a stream of `AuthState`: `AuthLoading` while the stored session is read when the app
starts, then `SignedIn(user)` or `SignedOut`, updated on sign-in, sign-out, and a session that ended on
the server. `pontive.currentState` is the latest.

```dart
StreamBuilder<AuthState>(
  stream: pontive.state,
  initialData: pontive.currentState,
  builder: (context, snapshot) => switch (snapshot.data!) {
    AuthLoading() => const CircularProgressIndicator(),
    SignedIn(:final user) => Text('Signed in as ${user.email ?? user.id}'),
    SignedOut() => FilledButton(onPressed: pontive.signIn, child: const Text('Sign in')),
  },
)
```

### Options

```dart
// One sign-in: pre-fill the email, force the page even with a browser session, or open sign-up.
await pontive.signIn(const SignInOptions(loginHint: 'ada@example.com', prompt: 'login'));
await pontive.signIn(const SignInOptions(prompt: 'create'));

// An access token for one of your APIs (its identifier, as registered in Pontive).
await pontive.signIn(const SignInOptions(resource: 'https://api.acme.com'));

// Everything else is on PontiveConfiguration.
final pontive = Pontive(PontiveConfiguration(
  issuer: 'https://acme.auth.us.pontive.com',
  clientId: 'app_…',
  redirectUri: 'com.acme.app://auth',
  ephemeralBrowsing: true, // no single sign-on with the browser
));
```

### Errors

Every error is a `PontiveException`:

| Error | When |
|---|---|
| `UserCancelledException` | The user closed the page. Usually ignored. |
| `AuthorizationException` | The hosted page refused the sign-in (`access_denied`, …). |
| `StateMismatchException`, `IssuerMismatchException` | The redirect is not this sign-in's. |
| `BrowserNotAvailableException` | No browser on the device can open the page. |
| `SessionExpiredException` | The session ended or was revoked: sign in again. |
| `NoCredentialsException` | No one is signed in. |
| `NetworkException` | The issuer could not be reached. |
| `ConfigurationException` | A setting is missing, or the redirect URI does not reach the app. |

## How signing out works

A mobile app is a public client, and the server cannot tell which browser session belongs to it. So
`signOut()` revokes the stored refresh token, opens Pontive's sign-out page in the browser to end its
session (skipped for ephemeral sessions, which share nothing), and clears the stored tokens. `clear()`
only forgets the stored tokens.

## Not in this version

Web, macOS, Windows and Linux; a biometric check before the tokens are read; and finishing a sign-in
after Android stopped the app while the page was open (the user signs in again).

## Develop

```sh
flutter test                                          # the Dart tests
dart run pigeon --input pigeons/messages.dart         # regenerate the platform channels
cd example && flutter test integration_test -d <id>   # the device tests, on a simulator or emulator
```

## License

MIT. See [SECURITY.md](SECURITY.md) to report a vulnerability.
