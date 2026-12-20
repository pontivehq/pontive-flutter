import Flutter
import Pontive
import UIKit

/// The iOS side of pontive_flutter (pontive-spec 64 §8): each call goes to
/// pontive-swift, and its errors come back as a `PigeonError` whose code
/// names the SDK's error, for the Dart side to rebuild.
public final class PontiveFlutterPlugin: NSObject, FlutterPlugin, PontiveHostApi {
  private var pontive: Pontive?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = PontiveFlutterPlugin()
    PontiveHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: instance)
  }

  func configure(configuration: ConfigurationMessage) throws {
    guard let issuer = URL(string: configuration.issuer), issuer.scheme != nil else {
      throw PigeonError(code: "configuration", message: "The issuer is not a URL: \(configuration.issuer)", details: nil)
    }
    guard let redirect = URL(string: configuration.redirectUri), redirect.scheme != nil else {
      throw PigeonError(code: "configuration", message: "The redirect URI is not a URL: \(configuration.redirectUri)", details: nil)
    }
    let postLogout = try configuration.postLogoutRedirectUri.map { value -> URL in
      guard let url = URL(string: value), url.scheme != nil else {
        throw PigeonError(code: "configuration", message: "The post-logout redirect URI is not a URL: \(value)", details: nil)
      }
      return url
    }
    let made = Pontive(configuration: Configuration(
      issuer: issuer,
      clientID: configuration.clientId,
      redirectURI: redirect,
      postLogoutRedirectURI: postLogout,
      scopes: configuration.scopes,
      prefersEphemeralWebBrowserSession: configuration.ephemeralBrowsing
    ))
    pontive = made
  }

  func signIn(options: SignInOptionsMessage) async throws -> SessionMessage {
    let pontive = try configured()
    let session = try await translate {
      try await Self.signIn(pontive, options: SignInOptions(
        loginHint: options.loginHint,
        uiLocales: options.uiLocales,
        prompt: options.prompt,
        organizationID: options.organizationId,
        resource: options.resource,
        additionalScopes: options.additionalScopes,
        prefersEphemeralWebBrowserSession: options.ephemeralBrowsing
      ))
    }
    return SessionMessage(
      user: session.user.message,
      credentials: session.credentials.message,
      offlineAccessUnavailable: session.warnings.contains(.offlineAccessUnavailable)
    )
  }

  func credentials(minTtlSeconds: Int64) async throws -> CredentialsMessage {
    let pontive = try configured()
    return try await translate { try await pontive.credentials(minTTL: TimeInterval(minTtlSeconds)) }.message
  }

  func renew() async throws -> CredentialsMessage {
    let pontive = try configured()
    return try await translate { try await pontive.renew() }.message
  }

  func hasValidCredentials() async throws -> Bool {
    await (try configured()).hasValidCredentials()
  }

  func user() async throws -> UserMessage? {
    await (try configured()).user()?.message
  }

  func signOut() async throws {
    let pontive = try configured()
    try await translate { try await Self.signOut(pontive) }
  }

  func clear() async throws {
    let pontive = try configured()
    try await translate { try await pontive.clear() }
  }

  func authState() -> AsyncThrowingStream<AuthStateMessage, Error> {
    guard let pontive else { return AsyncThrowingStream { $0.finish() } }
    return AsyncThrowingStream { continuation in
      let task = Task {
        for await state in pontive.stateChanges {
          switch state {
          case .signedIn(let user): continuation.yield(AuthStateMessage(user: user.message))
          case .signedOut: continuation.yield(AuthStateMessage(user: nil))
          }
        }
        continuation.finish()
      }
      continuation.onTermination = { _ in task.cancel() }
    }
  }

  private func configured() throws -> Pontive {
    guard let pontive else {
      throw PigeonError(code: "not_configured", message: "Make a Pontive before calling it.", details: nil)
    }
    return pontive
  }

  // The browser sheet is presented over the app's key window.
  @MainActor
  private static func signIn(_ pontive: Pontive, options: SignInOptions) async throws -> Session {
    guard let window = keyWindow() else {
      throw PigeonError(code: "web_auth_failed", message: "No window is shown to open the sign-in page from.", details: nil)
    }
    return try await pontive.signIn(from: window, options: options)
  }

  // Without a window the browser session stays: the next sign-in may be silent.
  @MainActor
  private static func signOut(_ pontive: Pontive) async throws {
    try await pontive.signOut(from: keyWindow())
  }

  @MainActor
  private static func keyWindow() -> UIWindow? {
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
    return windows.first(where: \.isKeyWindow) ?? windows.first
  }
}

/// Runs `body`, turning the SDK's errors into the codes the Dart side reads.
private func translate<T>(_ body: () async throws -> T) async throws -> T {
  do {
    return try await body()
  } catch let error as PigeonError {
    throw error
  } catch let error as PontiveError {
    throw pigeonError(error)
  }
}

func pigeonError(_ error: PontiveError) -> PigeonError {
  let message = error.description
  switch error {
  case is ConfigurationError:
    return PigeonError(code: "configuration", message: message, details: nil)
  case let error as WebAuthError:
    switch error {
    case .userCancelled: return PigeonError(code: "user_cancelled", message: message, details: nil)
    case .presentationFailed: return PigeonError(code: "web_auth_failed", message: message, details: nil)
    case .stateMismatch: return PigeonError(code: "state_mismatch", message: message, details: nil)
    case .issuerMismatch(let expected, let received):
      return PigeonError(code: "issuer_mismatch", message: message, details: ["expected": expected, "received": received])
    case .authorizationError(let code, let description):
      return PigeonError(code: "authorization", message: message, details: ["code": code, "description": description])
    case .missingCode: return PigeonError(code: "missing_code", message: message, details: nil)
    }
  case let error as TokenError:
    switch error {
    case .oauth(let code, let description):
      return PigeonError(code: "token_oauth", message: message, details: ["code": code, "description": description])
    case .invalidResponse: return PigeonError(code: "invalid_response", message: message, details: nil)
    case .invalidIDToken: return PigeonError(code: "invalid_id_token", message: message, details: nil)
    case .network: return PigeonError(code: "network", message: message, details: nil)
    }
  case let error as CredentialsError:
    switch error {
    case .noCredentials: return PigeonError(code: "no_credentials", message: message, details: nil)
    case .noRefreshToken: return PigeonError(code: "no_refresh_token", message: message, details: nil)
    case .sessionExpired: return PigeonError(code: "session_expired", message: message, details: nil)
    case .storage, .biometricFailed, .offlineAccessUnavailable:
      return PigeonError(code: "storage", message: message, details: nil)
    }
  default:
    return PigeonError(code: "unknown", message: message, details: nil)
  }
}

extension User {
  var message: UserMessage {
    UserMessage(
      id: id, email: email, emailVerified: emailVerified, name: name, givenName: givenName,
      familyName: familyName, picture: picture?.absoluteString, sessionId: sessionID
    )
  }
}

// The refresh token stays in the Keychain: Dart has no use for it.
extension Credentials {
  var message: CredentialsMessage {
    CredentialsMessage(
      accessToken: accessToken, tokenType: tokenType, idToken: idToken,
      expiresAtMillis: Int64((expiresAt.timeIntervalSince1970 * 1000).rounded()), scope: scope
    )
  }
}
