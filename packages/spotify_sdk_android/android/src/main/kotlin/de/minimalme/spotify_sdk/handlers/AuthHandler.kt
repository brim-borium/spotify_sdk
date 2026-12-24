package de.minimalme.spotify_sdk.handlers

import android.content.Intent
import android.util.Log
import com.spotify.android.appremote.api.ConnectionParams
import com.spotify.android.appremote.api.Connector.ConnectionListener
import com.spotify.android.appremote.api.SpotifyAppRemote
import com.spotify.sdk.android.auth.AuthorizationClient
import com.spotify.sdk.android.auth.AuthorizationRequest
import com.spotify.sdk.android.auth.AuthorizationResponse
import de.minimalme.spotify_sdk.AccessTokenRequestDto
import de.minimalme.spotify_sdk.ConnectRequestDto
import de.minimalme.spotify_sdk.ConnectionStatusDto
import de.minimalme.spotify_sdk.FlutterError
import de.minimalme.spotify_sdk.RemoteManager
import de.minimalme.spotify_sdk.SpotifyErrorMapper
import de.minimalme.spotify_sdk.SwapTokenRequestDto

class AuthHandler(private val remoteManager: RemoteManager) {

    private val loggingTag = "spotify_sdk"
    val requestCodeAuthentication = 1337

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
        val connectionParams = ConnectionParams.Builder(request.clientId)
            .setRedirectUri(request.redirectUrl)
            .showAuthView(true)
            .build()
        SpotifyAppRemote.disconnect(remoteManager.spotifyAppRemote)
        var initiallyConnected = false
        SpotifyAppRemote.connect(
            remoteManager.applicationContext,
            connectionParams,
            object : ConnectionListener {
                override fun onConnected(appRemote: SpotifyAppRemote) {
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
                    val info = SpotifyErrorMapper.mapConnectionFailure(throwable)
                    Log.e(loggingTag, info.errorMessage)
                    if (initiallyConnected) {
                        if (!info.isConnected) {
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

    fun getAccessToken(
        request: AccessTokenRequestDto,
        callback: (Result<String>) -> Unit,
    ) {
        val activity = remoteManager.applicationActivity
        if (activity == null) {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_CONNECTING,
                        "getAccessToken needs a foreground activity",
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
        if (!remoteManager.checkAndSetPendingOperation("getAccessToken", callback)) {
            return
        }

        val scopeArray = request.scope?.split(",")?.toTypedArray()
        val authRequest = AuthorizationRequest.Builder(
            request.clientId,
            AuthorizationResponse.Type.TOKEN,
            request.redirectUrl,
        )
            .setScopes(scopeArray)
            .build()
        AuthorizationClient.openLoginActivity(activity, requestCodeAuthentication, authRequest)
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
        if (!remoteManager.checkAndSetPendingOperation("getSwapToken", callback)) {
            return
        }

        val scopeArray = request.scope?.split(",")?.toTypedArray()
        val authRequest = AuthorizationRequest.Builder(
            request.clientId,
            AuthorizationResponse.Type.CODE,
            request.redirectUrl,
        )
            .setScopes(scopeArray)
            .build()
        AuthorizationClient.openLoginActivity(activity, requestCodeAuthentication, authRequest)
    }

    fun isSpotifyInstalled(): Boolean {
        val context = remoteManager.applicationContext ?: return false
        return SpotifyAppRemote.isSpotifyInstalled(context)
    }

    fun disconnectFromSpotify(callback: (Result<Boolean>) -> Unit) {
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
            handleAuthorizationResponse(response)
            return true
        }
        return false
    }

    internal fun handleAuthorizationResponse(response: AuthorizationResponse) {
        val pending = remoteManager.pendingOperation ?: return
        remoteManager.pendingOperation = null
        when (response.type) {
            AuthorizationResponse.Type.TOKEN -> pending.callback(Result.success(response.accessToken ?: ""))
            AuthorizationResponse.Type.CODE -> pending.callback(Result.success(response.code ?: ""))
            AuthorizationResponse.Type.CANCELLED -> pending.callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_AUTHENTICATION_CANCELLED,
                        "User cancelled Spotify authentication",
                        null,
                    ),
                ),
            )
            AuthorizationResponse.Type.ERROR -> pending.callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_AUTHENTICATION,
                        response.error,
                        null,
                    ),
                ),
            )
            else -> pending.callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_AUTHENTICATION,
                        "Authentication failed with unknown response type",
                        null,
                    ),
                ),
            )
        }
    }
}
