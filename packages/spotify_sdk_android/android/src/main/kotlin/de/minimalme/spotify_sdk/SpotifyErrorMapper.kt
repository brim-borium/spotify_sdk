package de.minimalme.spotify_sdk

import com.spotify.android.appremote.api.error.*

object SpotifyErrorMapper {

    const val ERROR_CONNECTING = "errorConnecting"
    const val ERROR_DISCONNECTING = "errorDisconnecting"
    const val ERROR_AUTHENTICATION = "authenticationError"
    const val ERROR_INVALID_REDIRECT_URI = "invalid_redirect_uri"
    const val ERROR_AUTHENTICATION_CANCELLED = "authenticationCancelled"
    const val ERROR_PENDING_OPERATION = "errorPendingOperation"
    const val ERROR_SPOTIFY_APP_REMOTE_NULL = "spotifyAppRemoteNull"
    const val ERROR_CONNECT_SWITCH_TO_LOCAL_DEVICE = "errorConnectSwitchToLocalDevice"
    const val ERROR_CROSSFADE_STATE = "crossfadeStateError"
    const val ERROR_PLAYER_STATE = "PlayerStateError"
    const val ERROR_PLAY = "playError"
    const val ERROR_PAUSE = "pauseError"
    const val ERROR_QUEUE = "queueError"
    const val ERROR_RESUME = "resumeError"
    const val ERROR_SEEK_TO = "seekToError"
    const val ERROR_SEEK_TO_RELATIVE_POSITION = "seekToRelativePositionError"
    const val ERROR_SET_PODCAST_PLAYBACK_SPEED = "setPodcastPlaybackSpeedError"
    const val ERROR_SKIP_NEXT = "skipNextError"
    const val ERROR_SKIP_PREVIOUS = "skipPreviousError"
    const val ERROR_SKIP_TO_INDEX = "skipToIndexError"
    const val ERROR_TOGGLE_SHUFFLE = "toggleShuffleError"
    const val ERROR_SET_SHUFFLE = "setShuffleError"
    const val ERROR_TOGGLE_REPEAT = "toggleRepeatError"
    const val ERROR_SET_REPEAT_MODE = "setRepeatModeError"
    const val ERROR_ADD_TO_LIBRARY = "addToLibraryError"
    const val ERROR_REMOVE_FROM_LIBRARY = "removeFromLibraryError"
    const val ERROR_GET_CAPABILITIES = "getCapabilitiesError"
    const val ERROR_GET_LIBRARY_STATE = "getLibraryStateError"
    const val ERROR_GET_IMAGE = "getImageError"
    const val ERROR_GET_RECOMMENDED_CONTENT_ITEMS = "getRecommendedContentItemsError"
    const val ERROR_GET_CHILDREN_OF_CONTENT_ITEM = "getChildrenOfContentItemError"
    const val ERROR_PLAY_CONTENT_ITEM = "playContentItemError"

    data class ErrorInfo(
        val errorCode: String,
        val errorMessage: String,
        val errorDetails: String,
        val isConnected: Boolean = false
    )

    fun mapConnectionFailure(throwable: Throwable): ErrorInfo {
        val errorDetails = throwable.toString()
        val errorMessage: String
        val errorCode: String
        var connected = false

        when (throwable) {
            is SpotifyDisconnectedException, is SpotifyConnectionTerminatedException -> {
                errorMessage = "The Spotify app was/is disconnected by the Spotify app.Reconnect necessary"
                errorCode = "SpotifyDisconnectedException"
            }
            is CouldNotFindSpotifyApp -> {
                errorMessage = "The Spotify app is not installed on the device"
                errorCode = "CouldNotFindSpotifyApp"
            }
            is AuthenticationFailedException -> {
                errorMessage = "Partner app failed to authenticate with Spotify. Check client credentials and make sure your app is registered correctly at developer.spotify.com"
                errorCode = "AuthenticationFailedException"
            }
            is UserNotAuthorizedException -> {
                errorMessage = "Indicates the user did not authorize this client of App Remote to use Spotify on the users behalf."
                errorCode = "UserNotAuthorizedException"
            }
            is UnsupportedFeatureVersionException -> {
                errorMessage = "Spotify app can't support requested features. User should update Spotify app."
                errorCode = "UnsupportedFeatureVersionException"
                connected = true
            }
            is OfflineModeException -> {
                errorMessage = "Spotify user has set their Spotify app to be in offline mode"
                errorCode = "OfflineModeException"
                connected = true
            }
            is NotLoggedInException -> {
                errorMessage = "User has logged out from Spotify."
                errorCode = "NotLoggedInException"
            }
            is SpotifyRemoteServiceException -> {
                errorMessage = "Encapsulates possible SecurityException and IllegalStateException errors."
                errorCode = "SpotifyRemoteServiceException"
            }
            else -> {
                errorMessage = "Something went wrong connecting spotify remote"
                errorCode = "errorConnection"
            }
        }
        return ErrorInfo(errorCode, errorMessage, errorDetails, connected)
    }
}
