package com.pontive.flutter

import android.app.Activity
import android.content.Context
import com.pontive.android.AuthState
import com.pontive.android.Configuration
import com.pontive.android.ConfigurationException
import com.pontive.android.Credentials
import com.pontive.android.CredentialsException
import com.pontive.android.Pontive
import com.pontive.android.PontiveException
import com.pontive.android.Session
import com.pontive.android.SignInOptions
import com.pontive.android.TokenException
import com.pontive.android.User
import com.pontive.android.WebAuthException
import com.pontive.android.Warning
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.emptyFlow
import kotlinx.coroutines.flow.mapNotNull
import kotlin.time.Duration.Companion.seconds

/**
 * The Android side of pontive_flutter (pontive-spec 64 §8): each call goes to
 * pontive-android, and its errors come back as a [FlutterError] whose code
 * names the SDK's exception, for the Dart side to rebuild.
 */
class PontiveFlutterPlugin : FlutterPlugin, ActivityAware, PontiveHostApi {
    private lateinit var context: Context
    private var activity: Activity? = null
    private var pontive: Pontive? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        PontiveHostApi.setUp(binding.binaryMessenger, this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        PontiveHostApi.setUp(binding.binaryMessenger, null)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivity() {
        activity = null
    }

    override fun configure(configuration: ConfigurationMessage) {
        val made = translate {
            Pontive(
                context,
                Configuration(
                    issuer = configuration.issuer,
                    clientId = configuration.clientId,
                    redirectUri = configuration.redirectUri,
                    postLogoutRedirectUri = configuration.postLogoutRedirectUri,
                    scopes = configuration.scopes,
                    ephemeralBrowsing = configuration.ephemeralBrowsing,
                ),
            )
        }
        pontive = made
    }

    override suspend fun signIn(options: SignInOptionsMessage): SessionMessage = call {
        val activity = activity
            ?: throw FlutterError("web_auth_failed", "No activity is shown to open the sign-in page from.")
        it.signIn(
            activity,
            SignInOptions(
                loginHint = options.loginHint,
                uiLocales = options.uiLocales,
                prompt = options.prompt,
                organizationId = options.organizationId,
                resource = options.resource,
                additionalScopes = options.additionalScopes,
                ephemeralBrowsing = options.ephemeralBrowsing,
            ),
        ).toMessage()
    }

    override suspend fun credentials(minTtlSeconds: Long): CredentialsMessage = call {
        it.credentials(minTtlSeconds.seconds).toMessage()
    }

    override suspend fun renew(): CredentialsMessage = call { it.renew().toMessage() }

    override suspend fun hasValidCredentials(): Boolean = call { it.hasValidCredentials() }

    override suspend fun user(): UserMessage? = call { it.user()?.toMessage() }

    // Without an activity the browser session stays: the next sign-in may be silent.
    override suspend fun signOut() = call { it.signOut(activity) }

    override suspend fun clear() = call { it.clear() }

    // Dart starts out loading: nothing is sent until the stored session is read.
    override fun authState(): Flow<AuthStateMessage> = pontive?.state?.mapNotNull { state ->
        when (state) {
            AuthState.Loading -> null
            AuthState.SignedOut -> AuthStateMessage(user = null)
            is AuthState.SignedIn -> AuthStateMessage(user = state.user.toMessage())
        }
    } ?: emptyFlow()

    private suspend fun <T> call(block: suspend (Pontive) -> T): T {
        val pontive = pontive ?: throw FlutterError("not_configured", "Make a Pontive before calling it.")
        return try {
            block(pontive)
        } catch (e: PontiveException) {
            throw e.toFlutterError()
        }
    }
}

/** Runs [block], turning the SDK's exceptions into the codes the Dart side reads. */
private inline fun <T> translate(block: () -> T): T =
    try {
        block()
    } catch (e: PontiveException) {
        throw e.toFlutterError()
    }

internal fun PontiveException.toFlutterError(): FlutterError = when (this) {
    is ConfigurationException -> FlutterError("configuration", message)
    is WebAuthException.UserCancelled -> FlutterError("user_cancelled", message)
    is WebAuthException.BrowserNotAvailable -> FlutterError("browser_not_available", message)
    is WebAuthException.StateMismatch -> FlutterError("state_mismatch", message)
    is WebAuthException.IssuerMismatch ->
        FlutterError("issuer_mismatch", message, mapOf("expected" to expected, "received" to received))
    is WebAuthException.Authorization ->
        FlutterError("authorization", message, mapOf("code" to code, "description" to description))
    is WebAuthException.MissingCode -> FlutterError("missing_code", message)
    is WebAuthException.Failed -> FlutterError("web_auth_failed", message)
    is TokenException.OAuth -> FlutterError("token_oauth", message, mapOf("code" to code, "description" to description))
    is TokenException.InvalidResponse -> FlutterError("invalid_response", message)
    is TokenException.InvalidIdToken -> FlutterError("invalid_id_token", message)
    is TokenException.Network -> FlutterError("network", message)
    is CredentialsException.NoCredentials -> FlutterError("no_credentials", message)
    is CredentialsException.NoRefreshToken -> FlutterError("no_refresh_token", message)
    is CredentialsException.SessionExpired -> FlutterError("session_expired", message)
    is CredentialsException.Storage -> FlutterError("storage", message)
}

internal fun User.toMessage() = UserMessage(
    id = id,
    email = email,
    emailVerified = emailVerified,
    name = name,
    givenName = givenName,
    familyName = familyName,
    picture = picture,
    sessionId = sessionId,
)

// The refresh token stays in the SDK's store: Dart has no use for it.
internal fun Credentials.toMessage() = CredentialsMessage(
    accessToken = accessToken,
    tokenType = tokenType,
    idToken = idToken,
    expiresAtMillis = expiresAt.toEpochMilli(),
    scope = scope,
)

internal fun Session.toMessage() = SessionMessage(
    user = user.toMessage(),
    credentials = credentials.toMessage(),
    offlineAccessUnavailable = Warning.OfflineAccessUnavailable in warnings,
)
