package de.minimalme.spotify_sdk

import android.app.Activity
import android.content.Context
import com.spotify.android.appremote.api.SpotifyAppRemote
import de.minimalme.spotify_sdk.subscriptions.CapabilitiesChannel
import de.minimalme.spotify_sdk.subscriptions.ConnectionStatusChannel
import de.minimalme.spotify_sdk.subscriptions.PlayerContextChannel
import de.minimalme.spotify_sdk.subscriptions.PlayerStateChannel
import de.minimalme.spotify_sdk.subscriptions.UserStatusChannel
import kotlinx.event.SetEvent
import kotlinx.event.event

class RemoteManager {

    var applicationContext: Context? = null
    var applicationActivity: Activity? = null
    var spotifyAppRemote: SpotifyAppRemote? = null

    var connStatusEventChannel: SetEvent<ConnectionStatusDto> = event()
    val connectionStatusStreamHandler = ConnectionStatusChannel(connStatusEventChannel)
    val playerContextStreamHandler = PlayerContextChannel()
    val playerStateStreamHandler = PlayerStateChannel()
    val capabilitiesStreamHandler = CapabilitiesChannel()
    val userStatusStreamHandler = UserStatusChannel()

    var pendingOperation: PendingOperation? = null

    fun attachAppRemote(appRemote: SpotifyAppRemote) {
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

    inline fun <T> withAppRemote(
        callback: (Result<T>) -> Unit,
        block: (SpotifyAppRemote) -> Unit,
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

    fun checkAndSetPendingOperation(
        methodName: String,
        callback: (Result<String>) -> Unit,
    ): Boolean {
        if (pendingOperation == null) {
            pendingOperation = PendingOperation(methodName, callback)
            return true
        }
        callback(
            Result.failure(
                FlutterError(
                    SpotifyErrorMapper.ERROR_PENDING_OPERATION,
                    "Operation $methodName cannot be started because another operation is pending: ${pendingOperation?.methodName}",
                    "",
                ),
            ),
        )
        return false
    }
}
