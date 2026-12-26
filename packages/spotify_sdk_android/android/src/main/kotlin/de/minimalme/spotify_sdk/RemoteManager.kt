package de.minimalme.spotify_sdk

import android.content.Context
import android.util.Log
import com.spotify.android.appremote.api.AppRemote
import com.spotify.android.appremote.api.ConnectionParams
import com.spotify.android.appremote.api.Connector.ConnectionListener
import com.spotify.android.appremote.api.PlayerApi
import com.spotify.android.appremote.api.SpotifyAppRemote
import com.spotify.android.appremote.api.UserApi
import com.spotify.protocol.client.CallResult
import com.spotify.protocol.types.Capabilities
import com.spotify.protocol.types.PlayerContext
import com.spotify.protocol.types.PlayerState
import com.spotify.protocol.types.UserStatus
import de.minimalme.spotify_sdk.subscriptions.AppRemoteSubscriptionChannel
import de.minimalme.spotify_sdk.subscriptions.ConnectionStatusChannel

internal interface AppRemoteConnector {
    fun connect(
        context: Context?,
        params: ConnectionParams,
        onConnected: (AppRemote) -> Unit,
        onFailure: (Throwable) -> Unit,
    )

    fun disconnect(appRemote: AppRemote?)

    fun isSpotifyInstalled(context: Context): Boolean
}

private object SpotifyAppRemoteConnector : AppRemoteConnector {
    override fun connect(
        context: Context?,
        params: ConnectionParams,
        onConnected: (AppRemote) -> Unit,
        onFailure: (Throwable) -> Unit,
    ) {
        SpotifyAppRemote.connect(
            context,
            params,
            object : ConnectionListener {
                override fun onConnected(appRemote: SpotifyAppRemote) = onConnected(appRemote)
                override fun onFailure(throwable: Throwable) = onFailure(throwable)
            },
        )
    }

    override fun disconnect(appRemote: AppRemote?) {
        if (appRemote is SpotifyAppRemote) {
            SpotifyAppRemote.disconnect(appRemote)
        }
    }

    override fun isSpotifyInstalled(context: Context): Boolean =
        SpotifyAppRemote.isSpotifyInstalled(context)
}

class RemoteManager internal constructor(
    private val connector: AppRemoteConnector = SpotifyAppRemoteConnector,
) {
    constructor() : this(SpotifyAppRemoteConnector)

    private val loggingTag = "spotify_sdk"
    private var connectionGeneration: Long = 0

    var applicationContext: Context? = null
    var spotifyAppRemote: AppRemote? = null
        internal set

    val connectionStatusStreamHandler = ConnectionStatusChannel()
    val playerContextStreamHandler = AppRemoteSubscriptionChannel<PlayerApi, PlayerContext, PlayerContextDto>(
        errorCode = "subscribePlayerContextError",
        errorMessage = "error when subscribing to the player context",
        createSubscription = { it.subscribeToPlayerContext() },
        mapEvent = SpotifyDtoMapper::toPlayerContextDto,
    )
    val playerStateStreamHandler = AppRemoteSubscriptionChannel<PlayerApi, PlayerState, PlayerStateDto>(
        errorCode = "subscribePlayerStateError",
        errorMessage = "error when subscribing to the player state",
        createSubscription = { it.subscribeToPlayerState() },
        mapEvent = SpotifyDtoMapper::toPlayerStateDto,
    )
    val capabilitiesStreamHandler = AppRemoteSubscriptionChannel<UserApi, Capabilities, CapabilitiesDto>(
        errorCode = "subscribeCapabilitiesError",
        errorMessage = "error when subscribing to the users capabilities",
        createSubscription = { it.subscribeToCapabilities() },
        mapEvent = SpotifyDtoMapper::toCapabilitiesDto,
    )
    val userStatusStreamHandler = AppRemoteSubscriptionChannel<UserApi, UserStatus, UserStatusDto>(
        errorCode = "subscribeUserStatusError",
        errorMessage = "error when subscribing to the users status",
        createSubscription = { it.subscribeToUserStatus() },
        mapEvent = SpotifyDtoMapper::toUserStatusDto,
    )

    internal fun nextConnectionGeneration(): Long {
        connectionGeneration += 1
        return connectionGeneration
    }

    internal fun isCurrentConnectionGeneration(generation: Long): Boolean =
        generation == connectionGeneration

    fun attachAppRemote(appRemote: AppRemote) {
        spotifyAppRemote = appRemote
        playerContextStreamHandler.attachApi(appRemote.playerApi)
        playerStateStreamHandler.attachApi(appRemote.playerApi)
        capabilitiesStreamHandler.attachApi(appRemote.userApi)
        userStatusStreamHandler.attachApi(appRemote.userApi)
    }

    fun detachAppRemote() {
        playerContextStreamHandler.attachApi(null)
        playerStateStreamHandler.attachApi(null)
        capabilitiesStreamHandler.attachApi(null)
        userStatusStreamHandler.attachApi(null)
        spotifyAppRemote = null
    }

    fun connect(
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
        val previousRemote = spotifyAppRemote
        detachAppRemote()
        if (previousRemote != null) {
            connector.disconnect(previousRemote)
        }
        var initiallyConnected = false
        var connectedRemote: AppRemote? = null
        connector.connect(
            context = applicationContext,
            params = connectionParams,
            onConnected = { appRemote ->
                if (!isCurrentConnectionGeneration(attemptGeneration)) {
                    connector.disconnect(appRemote)
                    return@connect
                }
                connectedRemote = appRemote
                attachAppRemote(appRemote)
                initiallyConnected = true

                Log.i(loggingTag, "App Remote successfully connected")
                connectionStatusStreamHandler.emit(
                    ConnectionStatusDto(
                        connected = true,
                        message = "Successfully connected to Spotify.",
                        errorCode = null,
                        errorDetails = null,
                    ),
                )
                callback(Result.success(true))
            },
            onFailure = { throwable ->
                if (!isCurrentConnectionGeneration(attemptGeneration)) {
                    return@connect
                }
                val info = SpotifyErrorMapper.mapConnectionFailure(throwable)
                Log.e(loggingTag, info.errorMessage)
                if (initiallyConnected) {
                    if (!info.isConnected && spotifyAppRemote === connectedRemote) {
                        detachAppRemote()
                    }
                    connectionStatusStreamHandler.emit(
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
            },
        )
    }

    fun disconnect(callback: (Result<Boolean>) -> Unit) {
        nextConnectionGeneration()
        val remote = spotifyAppRemote
        if (remote != null && remote.isConnected) {
            connector.disconnect(remote)
            detachAppRemote()
            connectionStatusStreamHandler.emit(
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

    fun teardown() {
        nextConnectionGeneration()
        val remote = spotifyAppRemote
        detachAppRemote()
        if (remote != null) {
            connector.disconnect(remote)
        }
        connectionStatusStreamHandler.clearSink()
        playerContextStreamHandler.clearSink()
        playerStateStreamHandler.clearSink()
        capabilitiesStreamHandler.clearSink()
        userStatusStreamHandler.clearSink()
        applicationContext = null
    }

    fun isSpotifyInstalled(): Boolean {
        val context = applicationContext ?: return false
        return connector.isSpotifyInstalled(context)
    }

    inline fun <T> withAppRemote(
        callback: (Result<T>) -> Unit,
        block: (AppRemote) -> Unit,
    ) {
        val remote = spotifyAppRemote
        if (remote != null && remote.isConnected) {
            block(remote)
        } else {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_SPOTIFY_APP_REMOTE_NULL,
                        "spotifyAppRemote is null or disconnected",
                        "",
                    ),
                ),
            )
        }
    }

    fun <T> requireNonBlank(
        value: String,
        errorCode: String,
        errorMessage: String,
        callback: (Result<T>) -> Unit,
    ): Boolean {
        if (value.isBlank()) {
            callback(Result.failure(FlutterError(errorCode, errorMessage, "")))
            return false
        }
        return true
    }

    fun <SdkResult> executeCommand(
        errorCode: String,
        errorMessage: String,
        callback: (Result<Unit>) -> Unit,
        call: (AppRemote) -> CallResult<SdkResult>,
    ) = executeQuery(errorCode, errorMessage, callback, call) { Unit }

    fun <SdkResult, Dto> executeQuery(
        errorCode: String,
        errorMessage: String,
        callback: (Result<Dto>) -> Unit,
        call: (AppRemote) -> CallResult<SdkResult>,
        map: (SdkResult?) -> Dto,
    ) {
        withAppRemote(callback) { remote ->
            call(remote)
                .setResultCallback { result -> callback(Result.success(map(result))) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                errorCode,
                                errorMessage,
                                throwable?.toString() ?: "",
                            ),
                        ),
                    )
                }
        }
    }
}
