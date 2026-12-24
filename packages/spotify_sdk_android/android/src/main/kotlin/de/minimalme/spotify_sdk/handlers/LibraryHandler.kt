package de.minimalme.spotify_sdk.handlers

import de.minimalme.spotify_sdk.CapabilitiesDto
import de.minimalme.spotify_sdk.FlutterError
import de.minimalme.spotify_sdk.LibraryStateDto
import de.minimalme.spotify_sdk.RemoteManager
import de.minimalme.spotify_sdk.SpotifyDtoMapper
import de.minimalme.spotify_sdk.SpotifyErrorMapper

class LibraryHandler(private val remoteManager: RemoteManager) {

    fun addToUserLibrary(spotifyUri: String, callback: (Result<Unit>) -> Unit) {
        if (spotifyUri.isBlank()) {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_ADD_TO_LIBRARY,
                        "spotifyUri has invalid format or is not set",
                        "",
                    ),
                ),
            )
            return
        }
        remoteManager.withAppRemote(callback) { remote ->
            remote.userApi.addToLibrary(spotifyUri)
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_ADD_TO_LIBRARY,
                                "error when adding to user library: $spotifyUri",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun removeFromUserLibrary(spotifyUri: String, callback: (Result<Unit>) -> Unit) {
        if (spotifyUri.isBlank()) {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_REMOVE_FROM_LIBRARY,
                        "spotifyUri has invalid format or is not set",
                        "",
                    ),
                ),
            )
            return
        }
        remoteManager.withAppRemote(callback) { remote ->
            remote.userApi.removeFromLibrary(spotifyUri)
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_REMOVE_FROM_LIBRARY,
                                "error when removing from user library: $spotifyUri",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun getCapabilities(callback: (Result<CapabilitiesDto?>) -> Unit) {
        remoteManager.withAppRemote(callback) { remote ->
            remote.userApi.capabilities
                .setResultCallback { capabilities ->
                    callback(Result.success(capabilities?.let { SpotifyDtoMapper.toCapabilitiesDto(it) }))
                }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_GET_CAPABILITIES,
                                "error when getting user capabilities",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun getLibraryState(spotifyUri: String, callback: (Result<LibraryStateDto?>) -> Unit) {
        if (spotifyUri.isBlank()) {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_GET_LIBRARY_STATE,
                        "spotifyUri has invalid format or is not set",
                        "",
                    ),
                ),
            )
            return
        }
        remoteManager.withAppRemote(callback) { remote ->
            remote.userApi.getLibraryState(spotifyUri)
                .setResultCallback { libraryState ->
                    callback(Result.success(libraryState?.let { SpotifyDtoMapper.toLibraryStateDto(it) }))
                }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_GET_LIBRARY_STATE,
                                "error when getting library state for uri: $spotifyUri",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }
}
