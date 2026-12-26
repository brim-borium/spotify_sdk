package de.minimalme.spotify_sdk.handlers

import de.minimalme.spotify_sdk.CrossfadeStateDto
import de.minimalme.spotify_sdk.PlayerStateDto
import de.minimalme.spotify_sdk.PodcastPlaybackSpeedDto
import de.minimalme.spotify_sdk.RemoteManager
import de.minimalme.spotify_sdk.RepeatModeDto
import de.minimalme.spotify_sdk.SpotifyDtoMapper
import de.minimalme.spotify_sdk.SpotifyErrorMapper

class PlayerHandler(private val remoteManager: RemoteManager) {

    fun switchToLocalDevice(callback: (Result<Unit>) -> Unit) =
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_CONNECT_SWITCH_TO_LOCAL_DEVICE,
            "error when switching to local device",
            callback,
        ) { it.connectApi.connectSwitchToLocalDevice() }

    fun getCrossfadeState(callback: (Result<CrossfadeStateDto?>) -> Unit) =
        remoteManager.executeQuery(
            SpotifyErrorMapper.ERROR_CROSSFADE_STATE,
            "error when getting current crossfade setting",
            callback,
            { it.playerApi.crossfadeState },
        ) { state -> state?.let(SpotifyDtoMapper::toCrossfadeStateDto) }

    fun getPlayerState(callback: (Result<PlayerStateDto?>) -> Unit) =
        remoteManager.executeQuery(
            SpotifyErrorMapper.ERROR_PLAYER_STATE,
            "error when getting current player state",
            callback,
            { it.playerApi.playerState },
        ) { state -> state?.let(SpotifyDtoMapper::toPlayerStateDto) }

    fun play(spotifyUri: String, callback: (Result<Unit>) -> Unit) {
        if (!remoteManager.requireNonBlank(
                spotifyUri,
                SpotifyErrorMapper.ERROR_PLAY,
                "spotifyUri has invalid format or is not set",
                callback,
            )
        ) {
            return
        }
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_PLAY,
            "error when playing uri: $spotifyUri",
            callback,
        ) { it.playerApi.play(spotifyUri) }
    }

    fun pause(callback: (Result<Unit>) -> Unit) =
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_PAUSE,
            "error when pausing",
            callback,
        ) { it.playerApi.pause() }

    fun queue(spotifyUri: String, callback: (Result<Unit>) -> Unit) {
        if (!remoteManager.requireNonBlank(
                spotifyUri,
                SpotifyErrorMapper.ERROR_QUEUE,
                "spotifyUri has invalid format or is not set",
                callback,
            )
        ) {
            return
        }
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_QUEUE,
            "error when queueing uri: $spotifyUri",
            callback,
        ) { it.playerApi.queue(spotifyUri) }
    }

    fun resume(callback: (Result<Unit>) -> Unit) =
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_RESUME,
            "error when resuming",
            callback,
        ) { it.playerApi.resume() }

    fun seekTo(positionedMilliseconds: Long, callback: (Result<Unit>) -> Unit) =
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_SEEK_TO,
            "error when seeking to position",
            callback,
        ) { it.playerApi.seekTo(positionedMilliseconds) }

    fun seekToRelativePosition(relativeMilliseconds: Long, callback: (Result<Unit>) -> Unit) =
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_SEEK_TO_RELATIVE_POSITION,
            "error when seeking to relative position",
            callback,
        ) { it.playerApi.seekToRelativePosition(relativeMilliseconds) }

    fun setPodcastPlaybackSpeed(speed: PodcastPlaybackSpeedDto, callback: (Result<Unit>) -> Unit) {
        val speedValue = SpotifyDtoMapper.toSdkPodcastSpeed(speed)
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_SET_PODCAST_PLAYBACK_SPEED,
            "error when setting podcast playback speed",
            callback,
        ) { it.playerApi.setPodcastPlaybackSpeed(speedValue) }
    }

    fun skipNext(callback: (Result<Unit>) -> Unit) =
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_SKIP_NEXT,
            "error when skipping to next",
            callback,
        ) { it.playerApi.skipNext() }

    fun skipPrevious(callback: (Result<Unit>) -> Unit) =
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_SKIP_PREVIOUS,
            "error when skipping to previous",
            callback,
        ) { it.playerApi.skipPrevious() }

    fun skipToIndex(spotifyUri: String, trackIndex: Long, callback: (Result<Unit>) -> Unit) {
        if (!remoteManager.requireNonBlank(
                spotifyUri,
                SpotifyErrorMapper.ERROR_SKIP_TO_INDEX,
                "spotifyUri or trackIndex are not set",
                callback,
            )
        ) {
            return
        }
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_SKIP_TO_INDEX,
            "error when skipping to index",
            callback,
        ) { it.playerApi.skipToIndex(spotifyUri, trackIndex.toInt()) }
    }

    fun toggleShuffle(callback: (Result<Unit>) -> Unit) =
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_TOGGLE_SHUFFLE,
            "error when toggling shuffle",
            callback,
        ) { it.playerApi.toggleShuffle() }

    fun setShuffle(shuffle: Boolean, callback: (Result<Unit>) -> Unit) =
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_SET_SHUFFLE,
            "error when setting shuffle",
            callback,
        ) { it.playerApi.setShuffle(shuffle) }

    fun toggleRepeat(callback: (Result<Unit>) -> Unit) =
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_TOGGLE_REPEAT,
            "error when toggling repeat",
            callback,
        ) { it.playerApi.toggleRepeat() }

    fun setRepeatMode(repeatMode: RepeatModeDto, callback: (Result<Unit>) -> Unit) {
        val sdkRepeatMode = SpotifyDtoMapper.toSdkRepeatMode(repeatMode)
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_SET_REPEAT_MODE,
            "error when setting repeat mode",
            callback,
        ) { it.playerApi.setRepeat(sdkRepeatMode) }
    }
}
