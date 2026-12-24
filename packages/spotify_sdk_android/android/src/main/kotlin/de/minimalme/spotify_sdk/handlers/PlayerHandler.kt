package de.minimalme.spotify_sdk.handlers

import de.minimalme.spotify_sdk.CrossfadeStateDto
import de.minimalme.spotify_sdk.FlutterError
import de.minimalme.spotify_sdk.PlayerStateDto
import de.minimalme.spotify_sdk.PodcastPlaybackSpeedDto
import de.minimalme.spotify_sdk.RemoteManager
import de.minimalme.spotify_sdk.RepeatModeDto
import de.minimalme.spotify_sdk.SpotifyDtoMapper
import de.minimalme.spotify_sdk.SpotifyErrorMapper

class PlayerHandler(private val remoteManager: RemoteManager) {

    fun switchToLocalDevice(callback: (Result<Unit>) -> Unit) {
        remoteManager.withAppRemote(callback) { remote ->
            remote.connectApi.connectSwitchToLocalDevice()
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_CONNECT_SWITCH_TO_LOCAL_DEVICE,
                                "error when switching to local device",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun getCrossfadeState(callback: (Result<CrossfadeStateDto?>) -> Unit) {
        remoteManager.withAppRemote(callback) { remote ->
            remote.playerApi.crossfadeState
                .setResultCallback { state ->
                    callback(Result.success(state?.let { SpotifyDtoMapper.toCrossfadeStateDto(it) }))
                }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_CROSSFADE_STATE,
                                "error when getting current crossfade setting",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun getPlayerState(callback: (Result<PlayerStateDto?>) -> Unit) {
        remoteManager.withAppRemote(callback) { remote ->
            remote.playerApi.playerState
                .setResultCallback { state ->
                    callback(Result.success(state?.let { SpotifyDtoMapper.toPlayerStateDto(it) }))
                }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_PLAYER_STATE,
                                "error when getting current player state",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun play(spotifyUri: String, callback: (Result<Unit>) -> Unit) {
        if (spotifyUri.isBlank()) {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_PLAY,
                        "spotifyUri has invalid format or is not set",
                        "",
                    ),
                ),
            )
            return
        }
        remoteManager.withAppRemote(callback) { remote ->
            remote.playerApi.play(spotifyUri)
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_PLAY,
                                "error when playing uri: $spotifyUri",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun pause(callback: (Result<Unit>) -> Unit) {
        remoteManager.withAppRemote(callback) { remote ->
            remote.playerApi.pause()
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_PAUSE,
                                "error when pausing",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun queue(spotifyUri: String, callback: (Result<Unit>) -> Unit) {
        if (spotifyUri.isBlank()) {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_QUEUE,
                        "spotifyUri has invalid format or is not set",
                        "",
                    ),
                ),
            )
            return
        }
        remoteManager.withAppRemote(callback) { remote ->
            remote.playerApi.queue(spotifyUri)
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_QUEUE,
                                "error when queueing uri: $spotifyUri",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun resume(callback: (Result<Unit>) -> Unit) {
        remoteManager.withAppRemote(callback) { remote ->
            remote.playerApi.resume()
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_RESUME,
                                "error when resuming",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun seekTo(positionedMilliseconds: Long, callback: (Result<Unit>) -> Unit) {
        remoteManager.withAppRemote(callback) { remote ->
            remote.playerApi.seekTo(positionedMilliseconds)
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_SEEK_TO,
                                "error when seeking to position",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun seekToRelativePosition(relativeMilliseconds: Long, callback: (Result<Unit>) -> Unit) {
        remoteManager.withAppRemote(callback) { remote ->
            remote.playerApi.seekToRelativePosition(relativeMilliseconds)
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_SEEK_TO_RELATIVE_POSITION,
                                "error when seeking to relative position",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun setPodcastPlaybackSpeed(speed: PodcastPlaybackSpeedDto, callback: (Result<Unit>) -> Unit) {
        val speedValue = SpotifyDtoMapper.toSdkPodcastSpeed(speed)
        remoteManager.withAppRemote(callback) { remote ->
            remote.playerApi.setPodcastPlaybackSpeed(speedValue)
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_SET_PODCAST_PLAYBACK_SPEED,
                                "error when setting podcast playback speed",
                                throwable?.toString() ?: "",
                            ),
                        ),
                    )
                }
        }
    }

    fun skipNext(callback: (Result<Unit>) -> Unit) {
        remoteManager.withAppRemote(callback) { remote ->
            remote.playerApi.skipNext()
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_SKIP_NEXT,
                                "error when skipping to next",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun skipPrevious(callback: (Result<Unit>) -> Unit) {
        remoteManager.withAppRemote(callback) { remote ->
            remote.playerApi.skipPrevious()
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_SKIP_PREVIOUS,
                                "error when skipping to previous",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun skipToIndex(spotifyUri: String, trackIndex: Long, callback: (Result<Unit>) -> Unit) {
        if (spotifyUri.isBlank()) {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_SKIP_TO_INDEX,
                        "spotifyUri or trackIndex are not set",
                        "",
                    ),
                ),
            )
            return
        }
        remoteManager.withAppRemote(callback) { remote ->
            remote.playerApi.skipToIndex(spotifyUri, trackIndex.toInt())
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_SKIP_TO_INDEX,
                                "error when skipping to index",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun toggleShuffle(callback: (Result<Unit>) -> Unit) {
        remoteManager.withAppRemote(callback) { remote ->
            remote.playerApi.toggleShuffle()
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_TOGGLE_SHUFFLE,
                                "error when toggling shuffle",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun setShuffle(shuffle: Boolean, callback: (Result<Unit>) -> Unit) {
        remoteManager.withAppRemote(callback) { remote ->
            remote.playerApi.setShuffle(shuffle)
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_SET_SHUFFLE,
                                "error when setting shuffle",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun toggleRepeat(callback: (Result<Unit>) -> Unit) {
        remoteManager.withAppRemote(callback) { remote ->
            remote.playerApi.toggleRepeat()
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_TOGGLE_REPEAT,
                                "error when toggling repeat",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun setRepeatMode(repeatMode: RepeatModeDto, callback: (Result<Unit>) -> Unit) {
        val sdkRepeatMode = SpotifyDtoMapper.toSdkRepeatMode(repeatMode)
        remoteManager.withAppRemote(callback) { remote ->
            remote.playerApi.setRepeat(sdkRepeatMode)
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_SET_REPEAT_MODE,
                                "error when setting repeat mode",
                                throwable?.toString() ?: "",
                            ),
                        ),
                    )
                }
        }
    }
}
