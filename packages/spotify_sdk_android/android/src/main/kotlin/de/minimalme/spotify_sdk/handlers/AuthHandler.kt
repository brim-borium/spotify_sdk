package de.minimalme.spotify_sdk.handlers

import android.app.Activity
import android.content.Intent
import com.spotify.sdk.android.auth.AuthorizationClient
import com.spotify.sdk.android.auth.AuthorizationRequest
import com.spotify.sdk.android.auth.AuthorizationResponse
import com.spotify.sdk.android.auth.PKCEInformation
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
) {
    constructor(activityProvider: () -> Activity?) : this(
        activityProvider = activityProvider,
        loginActivityLauncher = AuthorizationClient::openLoginActivity,
        responseParser = AuthorizationClient::getResponse,
    )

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
        if (!checkAndSetPendingOperation(PendingOperation.PkceAuth(callback))) {
            return
        }

        val authRequest = buildPkceAuthorizationRequest(request)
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
        try {
            loginActivityLauncher(activity, requestCodeAuthentication, authRequest)
        } catch (e: IllegalStateException) {
            pendingOperation = null
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_AUTHENTICATION,
                        e.message ?: "RedirectUriReceiverActivity is not configured for redirectUri",
                        "Declare com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity with a matching <intent-filter> in AndroidManifest.xml.",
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
            AuthorizationResponse.Type.ERROR -> pending.fail(
                FlutterError(
                    SpotifyErrorMapper.ERROR_AUTHENTICATION,
                    response.error ?: "Authentication failed",
                    null,
                ),
            )
            else -> pending.fail(
                FlutterError(
                    SpotifyErrorMapper.ERROR_AUTHENTICATION,
                    "Authentication failed with unknown response type",
                    null,
                ),
            )
        }
    }
}
