package de.minimalme.spotify_sdk.handlers

import android.app.Activity
import android.content.Intent
import android.util.Log
import com.spotify.android.appremote.api.ConnectionParams
import com.spotify.android.appremote.api.Connector.ConnectionListener
import com.spotify.android.appremote.api.SpotifyAppRemote
import com.spotify.sdk.android.auth.AuthorizationClient
import com.spotify.sdk.android.auth.AuthorizationRequest
import com.spotify.sdk.android.auth.AuthorizationResponse
import com.spotify.sdk.android.auth.PKCEInformation
import de.minimalme.spotify_sdk.ConnectRequestDto
import de.minimalme.spotify_sdk.ConnectionStatusDto
import de.minimalme.spotify_sdk.FlutterError
import de.minimalme.spotify_sdk.PendingOperation
import de.minimalme.spotify_sdk.PkceAuthRequestDto
import de.minimalme.spotify_sdk.PkceAuthResultDto
import de.minimalme.spotify_sdk.RemoteManager
import de.minimalme.spotify_sdk.SpotifyErrorMapper
import de.minimalme.spotify_sdk.SwapTokenRequestDto

class AuthHandler(private val remoteManager: RemoteManager) {

    private val loggingTag = "spotify_sdk"
    val requestCodeAuthentication = 1337
    private var connectionGeneration: Long = 0

    internal fun nextConnectionGeneration(): Long {
        connectionGeneration += 1
        return connectionGeneration
    }

    internal fun isCurrentConnectionGeneration(generation: Long): Boolean =
        generation == connectionGeneration

    fun connectToSpotify(
        request: ConnectRequestDto,
        callback: (Result<Boolean>) -> Unit,
    ) {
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
        val attemptGeneration = nextConnectionGeneration()
        val connectionParams = ConnectionParams.Builder(request.clientId)
            .setRedirectUri(request.redirectUrl)
            .showAuthView(true)
            .build()
        val previousRemote = remoteManager.spotifyAppRemote
        remoteManager.detachAppRemote()
        SpotifyAppRemote.disconnect(previousRemote)
        var initiallyConnected = false
        var connectedRemote: SpotifyAppRemote? = null
        SpotifyAppRemote.connect(
            remoteManager.applicationContext,
            connectionParams,
            object : ConnectionListener {
                override fun onConnected(appRemote: SpotifyAppRemote) {
                    if (!isCurrentConnectionGeneration(attemptGeneration)) {
                        SpotifyAppRemote.disconnect(appRemote)
                        return
                    }
                    connectedRemote = appRemote
                    remoteManager.attachAppRemote(appRemote)
                    initiallyConnected = true

                    Log.i(loggingTag, "App Remote successfully connected")
                    remoteManager.connStatusEventChannel(
                        ConnectionStatusDto(
                            connected = true,
                            message = "Successfully connected to Spotify.",
                            errorCode = null,
                            errorDetails = null,
                        ),
                    )
                    callback(Result.success(true))
                }

                override fun onFailure(throwable: Throwable) {
                    if (!isCurrentConnectionGeneration(attemptGeneration)) {
                        return
                    }
                    val info = SpotifyErrorMapper.mapConnectionFailure(throwable)
                    Log.e(loggingTag, info.errorMessage)
                    if (initiallyConnected) {
                        if (!info.isConnected && remoteManager.spotifyAppRemote === connectedRemote) {
                            remoteManager.detachAppRemote()
                        }
                        remoteManager.connStatusEventChannel(
                            ConnectionStatusDto(
                                connected = info.isConnected,
                                message = info.errorMessage,
                                errorCode = info.errorCode,
                                errorDetails = info.errorDetails,
                            ),
                        )
                    } else {
                        callback(
                            Result.failure(
                                FlutterError(
                                    info.errorCode,
                                    info.errorMessage,
                                    info.errorDetails,
                                ),
                            ),
                        )
                    }
                }
            },
        )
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
        val activity = remoteManager.applicationActivity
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
        if (!remoteManager.checkAndSetPendingOperation(PendingOperation.PkceAuth(callback))) {
            return
        }

        val authRequest = buildPkceAuthorizationRequest(request)
        openLoginActivitySafely(activity, authRequest, callback)
    }

    fun getSwapToken(
        request: SwapTokenRequestDto,
        callback: (Result<String>) -> Unit,
    ) {
        val activity = remoteManager.applicationActivity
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
        if (!remoteManager.checkAndSetPendingOperation(PendingOperation.SwapToken(callback))) {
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
            AuthorizationClient.openLoginActivity(activity, requestCodeAuthentication, authRequest)
        } catch (e: IllegalStateException) {
            remoteManager.pendingOperation = null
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

    fun isSpotifyInstalled(): Boolean {
        val context = remoteManager.applicationContext ?: return false
        return SpotifyAppRemote.isSpotifyInstalled(context)
    }

    fun disconnectFromSpotify(callback: (Result<Boolean>) -> Unit) {
        nextConnectionGeneration()
        val remote = remoteManager.spotifyAppRemote
        if (remote != null && remote.isConnected) {
            SpotifyAppRemote.disconnect(remote)
            remoteManager.detachAppRemote()
            remoteManager.connStatusEventChannel(
                ConnectionStatusDto(
                    connected = false,
                    message = "Successfully disconnected from Spotify.",
                    errorCode = null,
                    errorDetails = null,
                ),
            )
            callback(Result.success(true))
        } else if (remote != null && !remote.isConnected) {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_DISCONNECTING,
                        "could not disconnect spotify remote",
                        "you are not connected, no need to disconnect",
                    ),
                ),
            )
        } else {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_DISCONNECTING,
                        "could not disconnect spotify remote",
                        "spotifyAppRemote is not set",
                    ),
                ),
            )
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode == requestCodeAuthentication) {
            val response = AuthorizationClient.getResponse(resultCode, data)
            handleAuthorizationResponse(response, resultCode)
            return true
        }
        return false
    }

    internal fun handleAuthorizationResponse(
        response: AuthorizationResponse,
        resultCode: Int = Activity.RESULT_OK,
    ) {
        val pending = remoteManager.pendingOperation ?: return
        remoteManager.pendingOperation = null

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
