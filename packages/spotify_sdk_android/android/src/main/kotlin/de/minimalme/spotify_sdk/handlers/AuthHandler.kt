package de.minimalme.spotify_sdk.handlers

import android.app.Activity
import android.app.Application
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ResolveInfo
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.spotify.sdk.android.auth.AuthorizationClient
import com.spotify.sdk.android.auth.AuthorizationRequest
import com.spotify.sdk.android.auth.AuthorizationResponse
import com.spotify.sdk.android.auth.PKCEInformation
import com.spotify.sdk.android.auth.browser.BrowserAuthHandler
import de.minimalme.spotify_sdk.FlutterError
import de.minimalme.spotify_sdk.PkceAuthRequestDto
import de.minimalme.spotify_sdk.PkceAuthResultDto
import de.minimalme.spotify_sdk.SpotifyErrorMapper
import de.minimalme.spotify_sdk.SwapTokenRequestDto

class AuthHandler internal constructor(
    private val activityProvider: () -> Activity?,
    private val loginActivityLauncher: (Activity, Int, AuthorizationRequest) -> Unit =
        AuthorizationClient::openLoginActivity,
    private val responseParser: (Int, Intent?) -> AuthorizationResponse =
        AuthorizationClient::getResponse,
    private val redirectUriValidator: (Activity, String) -> Boolean =
        ::hasMatchingRedirectUriReceiver,
    browserFallbackLauncher: ((Activity, AuthorizationRequest) -> Boolean)? = null,
) {
    constructor(activityProvider: () -> Activity?) : this(
        activityProvider = activityProvider,
        loginActivityLauncher = AuthorizationClient::openLoginActivity,
        responseParser = AuthorizationClient::getResponse,
        redirectUriValidator = ::hasMatchingRedirectUriReceiver,
        browserFallbackLauncher = null,
    )

    private val browserFallbackLauncher: (Activity, AuthorizationRequest) -> Boolean =
        browserFallbackLauncher ?: ::launchBrowserFallback

    private var activeBrowserAuthHandler: BrowserAuthHandler? = null
    private var activeLifecycleCallbacks: Application.ActivityLifecycleCallbacks? = null
    private var registeredApplication: Application? = null

    companion object {
        private const val LOGGING_TAG = "spotify_sdk"
        internal const val ERROR_AUTHENTICATION_SERVICE_UNAVAILABLE =
            "AUTHENTICATION_SERVICE_UNAVAILABLE"
        internal const val REDIRECT_URI_RECEIVER_ACTIVITY =
            "com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity"
        private const val LOGIN_ACTIVITY =
            "com.spotify.sdk.android.auth.LoginActivity"

        /**
         * Mirrors `com.spotify.sdk.android.auth.AuthorizationClient`'s
         * `checkRedirectUriConfiguration` check before launching
         * `LoginActivity`.
         *
         * In `com.spotify.android:auth:5.0.0`, `AuthorizationClient.openLoginActivity`
         * returns immediately and `LoginActivity.onCreate()` throws an uncaught
         * `IllegalStateException` on the main looper when no matching
         * `RedirectUriReceiverActivity` intent-filter is declared, crashing the
         * process. Pre-checking here turns that crash into a catchable
         * `FlutterError`.
         */
        internal fun hasMatchingRedirectUriReceiver(
            activity: Activity,
            redirectUri: String,
        ): Boolean {
            val packageManager = activity.packageManager ?: return true
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(redirectUri)).apply {
                addCategory(Intent.CATEGORY_DEFAULT)
                addCategory(Intent.CATEGORY_BROWSABLE)
            }
            val resolvedActivities = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.queryIntentActivities(
                    intent,
                    PackageManager.ResolveInfoFlags.of(
                        PackageManager.GET_RESOLVED_FILTER.toLong(),
                    ),
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager.queryIntentActivities(intent, PackageManager.GET_RESOLVED_FILTER)
            }
            return matchesRedirectUriReceiver(resolvedActivities, activity.packageName)
        }

        internal fun matchesRedirectUriReceiver(
            resolvedActivities: List<ResolveInfo>,
            appPackage: String?,
        ): Boolean = resolvedActivities.any { resolveInfo ->
            val activityInfo = resolveInfo.activityInfo
            activityInfo?.name == REDIRECT_URI_RECEIVER_ACTIVITY &&
                (appPackage == null || activityInfo.packageName == appPackage)
        }
    }

    internal sealed class PendingOperation(val methodName: String) {
        abstract fun fail(error: FlutterError)

        class SwapToken(
            val callback: (Result<String>) -> Unit,
        ) : PendingOperation("getSwapToken") {
            override fun fail(error: FlutterError) {
                callback(Result.failure(error))
            }
        }

        class PkceAuth(
            val authRequest: AuthorizationRequest? = null,
            var usedBrowserFallback: Boolean = false,
            val callback: (Result<PkceAuthResultDto>) -> Unit,
        ) : PendingOperation("authorizePkce") {
            override fun fail(error: FlutterError) {
                callback(Result.failure(error))
            }
        }
    }

    val requestCodeAuthentication = 1337
    internal var pendingOperation: PendingOperation? = null

    internal fun checkAndSetPendingOperation(operation: PendingOperation): Boolean {
        val current = pendingOperation
        if (current == null) {
            pendingOperation = operation
            return true
        }
        operation.fail(
            FlutterError(
                SpotifyErrorMapper.ERROR_PENDING_OPERATION,
                "Operation ${operation.methodName} cannot be started because another operation is pending: ${current.methodName}",
                "",
            ),
        )
        return false
    }

    internal fun clearPendingOperation() {
        cleanupBrowserFallback()
        pendingOperation = null
    }

    /**
     * Initiates OAuth 2.0 Authorization Code flow with PKCE via Spotify Android
     * Auth SDK 5.0.0 (`AuthorizationResponse.Type.CODE` +
     * `PKCEInformation.sha256`), preserving native Spotify app SSO when
     * installed and returning the authorization code to Dart for serverless
     * client-side token exchange via `spotify_sdk_auth`.
     */
    fun authorizePkce(
        request: PkceAuthRequestDto,
        callback: (Result<PkceAuthResultDto>) -> Unit,
    ) {
        val activity = activityProvider()
        if (activity == null) {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_CONNECTING,
                        "authorizePkce needs a foreground activity",
                        "",
                    ),
                ),
            )
            return
        }
        if (request.clientId.isBlank() || request.redirectUrl.isBlank()) {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_AUTHENTICATION,
                        "Client id or redirectUrl are not set or have invalid format",
                        "",
                    ),
                ),
            )
            return
        }
        if (request.codeVerifier.isBlank() || request.codeChallenge.isBlank() || request.state.isBlank()) {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_AUTHENTICATION,
                        "PKCE verifier, challenge, and state must not be blank",
                        "",
                    ),
                ),
            )
            return
        }
        val authRequest = buildPkceAuthorizationRequest(request)
        if (!checkAndSetPendingOperation(PendingOperation.PkceAuth(authRequest = authRequest, callback = callback))) {
            return
        }

        openLoginActivitySafely(activity, authRequest, callback)
    }

    fun getSwapToken(
        request: SwapTokenRequestDto,
        callback: (Result<String>) -> Unit,
    ) {
        val activity = activityProvider()
        if (activity == null) {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_CONNECTING,
                        "getSwapToken needs a foreground activity",
                        "",
                    ),
                ),
            )
            return
        }
        if (request.clientId.isBlank() || request.redirectUrl.isBlank()) {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_AUTHENTICATION,
                        "Client id or redirectUrl are not set or have invalid format",
                        "",
                    ),
                ),
            )
            return
        }
        if (!checkAndSetPendingOperation(PendingOperation.SwapToken(callback))) {
            return
        }

        val authRequest = buildSwapTokenAuthorizationRequest(request)
        openLoginActivitySafely(activity, authRequest, callback)
    }

    internal fun buildPkceAuthorizationRequest(request: PkceAuthRequestDto): AuthorizationRequest {
        val builder = AuthorizationRequest.Builder(
            request.clientId,
            AuthorizationResponse.Type.CODE,
            request.redirectUrl,
        )
            .setState(request.state)
            .setShowDialog(request.showDialog)
            .setPkceInformation(
                PKCEInformation.sha256(
                    request.codeVerifier,
                    request.codeChallenge,
                ),
            )
        normalizeScopeArray(request.scope)?.let { builder.setScopes(it) }
        return builder.build()
    }

    internal fun buildSwapTokenAuthorizationRequest(request: SwapTokenRequestDto): AuthorizationRequest {
        val builder = AuthorizationRequest.Builder(
            request.clientId,
            AuthorizationResponse.Type.CODE,
            request.redirectUrl,
        )
        normalizeScopeArray(request.scope)?.let { builder.setScopes(it) }
        return builder.build()
    }

    internal fun normalizeScopeArray(scope: String?): Array<String>? {
        if (scope.isNullOrBlank()) {
            return null
        }
        val tokens = scope
            .split(Regex("[\\s,]+"))
            .filter { it.isNotBlank() }
        return if (tokens.isEmpty()) null else tokens.toTypedArray()
    }

    private fun <T> openLoginActivitySafely(
        activity: Activity,
        authRequest: AuthorizationRequest,
        callback: (Result<T>) -> Unit,
    ) {
        if (!redirectUriValidator(activity, authRequest.redirectUri)) {
            pendingOperation = null
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_AUTHENTICATION,
                        "No intent-filter found for RedirectUriReceiverActivity matching redirect URI '${authRequest.redirectUri}'.",
                        "Declare $REDIRECT_URI_RECEIVER_ACTIVITY with a matching <intent-filter> in AndroidManifest.xml.",
                    ),
                ),
            )
            return
        }
        try {
            loginActivityLauncher(activity, requestCodeAuthentication, authRequest)
        } catch (e: IllegalStateException) {
            pendingOperation = null
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_AUTHENTICATION,
                        e.message ?: "RedirectUriReceiverActivity is not configured for redirectUri",
                        "Declare $REDIRECT_URI_RECEIVER_ACTIVITY with a matching <intent-filter> in AndroidManifest.xml.",
                    ),
                ),
            )
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode == requestCodeAuthentication) {
            val response = responseParser(resultCode, data)
            handleAuthorizationResponse(response, resultCode)
            return true
        }
        return false
    }

    internal fun handleAuthorizationResponse(
        response: AuthorizationResponse,
        resultCode: Int = Activity.RESULT_OK,
    ) {
        val pending = pendingOperation ?: return
        pendingOperation = null

        // In android-auth 5.0.0, LoginActivity delivers Type.CANCELLED with
        // RESULT_CANCELED, but AuthorizationClient.getResponse() converts any
        // non-RESULT_OK intent into Type.EMPTY. Treat both as user cancellation.
        val isCancelled = response.type == AuthorizationResponse.Type.CANCELLED ||
            (resultCode == Activity.RESULT_CANCELED && response.type == AuthorizationResponse.Type.EMPTY)

        if (isCancelled) {
            pending.fail(
                FlutterError(
                    SpotifyErrorMapper.ERROR_AUTHENTICATION_CANCELLED,
                    "User cancelled Spotify authentication",
                    null,
                ),
            )
            return
        }

        when (response.type) {
            AuthorizationResponse.Type.CODE -> {
                val code = response.code
                when (pending) {
                    is PendingOperation.PkceAuth -> {
                        if (code.isNullOrEmpty()) {
                            pending.fail(
                                FlutterError(
                                    SpotifyErrorMapper.ERROR_AUTHENTICATION,
                                    "Spotify returned an empty authorization code",
                                    null,
                                ),
                            )
                        } else {
                            pending.callback(
                                Result.success(
                                    PkceAuthResultDto(
                                        code = code,
                                        state = response.state,
                                        callbackUrl = null,
                                    ),
                                ),
                            )
                        }
                    }
                    is PendingOperation.SwapToken -> pending.callback(Result.success(code ?: ""))
                }
            }
            AuthorizationResponse.Type.ERROR -> {
                val errorMessage = response.error ?: "Authentication failed"
                if (
                    errorMessage == ERROR_AUTHENTICATION_SERVICE_UNAVAILABLE &&
                    pending is PendingOperation.PkceAuth &&
                    !pending.usedBrowserFallback &&
                    pending.authRequest != null
                ) {
                    val activity = activityProvider()
                    if (activity != null && startBrowserFallback(activity, pending)) {
                        return
                    }
                }
                val details = if (errorMessage == ERROR_AUTHENTICATION_SERVICE_UNAVAILABLE) {
                    "Spotify native SSO rejected the request. Verify that your Android " +
                        "package name, debug/release SHA-1 fingerprint, and redirect URI " +
                        "are registered in the Spotify Developer Dashboard."
                } else {
                    null
                }
                pending.fail(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_AUTHENTICATION,
                        errorMessage,
                        details,
                    ),
                )
            }
            else -> pending.fail(
                FlutterError(
                    SpotifyErrorMapper.ERROR_AUTHENTICATION,
                    "Authentication failed with unknown response type",
                    null,
                ),
            )
        }
    }

    private fun startBrowserFallback(
        activity: Activity,
        pending: PendingOperation.PkceAuth,
    ): Boolean {
        val authRequest = pending.authRequest ?: return false
        Log.w(
            LOGGING_TAG,
            "Native Spotify SSO returned $ERROR_AUTHENTICATION_SERVICE_UNAVAILABLE for PKCE; " +
                "falling back to browser/Custom Tabs.",
        )
        pending.usedBrowserFallback = true
        pendingOperation = pending
        val launched = browserFallbackLauncher(activity, authRequest)
        if (!launched) {
            pendingOperation = null
            cleanupBrowserFallback()
        }
        return launched
    }

    private fun launchBrowserFallback(
        hostActivity: Activity,
        authRequest: AuthorizationRequest,
    ): Boolean {
        val application = hostActivity.application ?: return false
        cleanupBrowserFallback()

        val browserHandler = BrowserAuthHandler()
        activeBrowserAuthHandler = browserHandler

        val callbacks = object : Application.ActivityLifecycleCallbacks {
            private var hostPaused = false
            private var capturedCallbackUrl: String? = null
            private var returnLaunched = false

            private fun bringHostToFront(fromActivity: Activity) {
                if (returnLaunched) {
                    return
                }
                returnLaunched = true
                val returnIntent = Intent(fromActivity, hostActivity.javaClass).apply {
                    addFlags(
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP,
                    )
                }
                fromActivity.startActivity(returnIntent)
            }

            override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) {
                val className = activity.javaClass.name
                if (className == REDIRECT_URI_RECEIVER_ACTIVITY) {
                    val callbackUri = activity.intent?.data
                    if (callbackUri != null) {
                        capturedCallbackUrl = callbackUri.toString()
                    }
                } else if (className == LOGIN_ACTIVITY && capturedCallbackUrl != null) {
                    // RedirectUriReceiverActivity forwards to LoginActivity (which exits
                    // immediately because callingActivity is null, leaving Custom Tabs
                    // visible on top of MainActivity). Relaunch hostActivity with
                    // CLEAR_TOP | SINGLE_TOP from the foreground LoginActivity so Custom
                    // Tabs closes cleanly and MainActivity resumes in the foreground
                    // before Dart sends the /api/token HTTPS request.
                    bringHostToFront(activity)
                }
            }

            override fun onActivityStarted(activity: Activity) = Unit

            override fun onActivityResumed(activity: Activity) {
                if (activity === hostActivity) {
                    val callbackUrl = capturedCallbackUrl
                    if (callbackUrl != null) {
                        completeBrowserFallback(callbackUrl)
                    } else if (hostPaused) {
                        Handler(Looper.getMainLooper()).post {
                            val lateCallbackUrl = capturedCallbackUrl
                            if (lateCallbackUrl != null) {
                                completeBrowserFallback(lateCallbackUrl)
                            } else {
                                cancelBrowserFallbackIfPending()
                            }
                        }
                    }
                }
            }

            override fun onActivityPaused(activity: Activity) {
                if (activity === hostActivity) {
                    hostPaused = true
                }
            }

            override fun onActivityStopped(activity: Activity) = Unit
            override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) = Unit

            override fun onActivityDestroyed(activity: Activity) {
                if (activity === hostActivity) {
                    cancelBrowserFallbackIfPending()
                }
            }
        }

        application.registerActivityLifecycleCallbacks(callbacks)
        registeredApplication = application
        activeLifecycleCallbacks = callbacks

        return try {
            val started = browserHandler.start(hostActivity, authRequest)
            if (!started) {
                cleanupBrowserFallback()
            }
            started
        } catch (_: Exception) {
            cleanupBrowserFallback()
            false
        }
    }

    internal fun completeBrowserFallback(callbackUrl: String) {
        val pending = pendingOperation as? PendingOperation.PkceAuth ?: return
        if (!pending.usedBrowserFallback) {
            return
        }
        pendingOperation = null
        cleanupBrowserFallback()
        pending.callback(
            Result.success(
                PkceAuthResultDto(
                    code = null,
                    state = null,
                    callbackUrl = callbackUrl,
                ),
            ),
        )
    }

    internal fun cancelBrowserFallbackIfPending() {
        val pending = pendingOperation as? PendingOperation.PkceAuth ?: return
        if (!pending.usedBrowserFallback) {
            return
        }
        pendingOperation = null
        cleanupBrowserFallback()
        pending.fail(
            FlutterError(
                SpotifyErrorMapper.ERROR_AUTHENTICATION_CANCELLED,
                "User cancelled Spotify authentication",
                null,
            ),
        )
    }

    private fun cleanupBrowserFallback() {
        activeLifecycleCallbacks?.let { callbacks ->
            registeredApplication?.unregisterActivityLifecycleCallbacks(callbacks)
        }
        activeLifecycleCallbacks = null
        registeredApplication = null
        activeBrowserAuthHandler?.stop()
        activeBrowserAuthHandler = null
    }
}
