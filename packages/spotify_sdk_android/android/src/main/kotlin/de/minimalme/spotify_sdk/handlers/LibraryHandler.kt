package de.minimalme.spotify_sdk.handlers

import de.minimalme.spotify_sdk.CapabilitiesDto
import de.minimalme.spotify_sdk.LibraryStateDto
import de.minimalme.spotify_sdk.RemoteManager
import de.minimalme.spotify_sdk.SpotifyDtoMapper
import de.minimalme.spotify_sdk.SpotifyErrorMapper

class LibraryHandler(private val remoteManager: RemoteManager) {

    fun addToUserLibrary(spotifyUri: String, callback: (Result<Unit>) -> Unit) {
        if (!remoteManager.requireNonBlank(
                spotifyUri,
                SpotifyErrorMapper.ERROR_ADD_TO_LIBRARY,
                "spotifyUri has invalid format or is not set",
                callback,
            )
        ) {
            return
        }
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_ADD_TO_LIBRARY,
            "error when adding to user library: $spotifyUri",
            callback,
        ) { it.userApi.addToLibrary(spotifyUri) }
    }

    fun removeFromUserLibrary(spotifyUri: String, callback: (Result<Unit>) -> Unit) {
        if (!remoteManager.requireNonBlank(
                spotifyUri,
                SpotifyErrorMapper.ERROR_REMOVE_FROM_LIBRARY,
                "spotifyUri has invalid format or is not set",
                callback,
            )
        ) {
            return
        }
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_REMOVE_FROM_LIBRARY,
            "error when removing from user library: $spotifyUri",
            callback,
        ) { it.userApi.removeFromLibrary(spotifyUri) }
    }

    fun getCapabilities(callback: (Result<CapabilitiesDto?>) -> Unit) =
        remoteManager.executeQuery(
            SpotifyErrorMapper.ERROR_GET_CAPABILITIES,
            "error when getting user capabilities",
            callback,
            { it.userApi.capabilities },
        ) { capabilities -> capabilities?.let(SpotifyDtoMapper::toCapabilitiesDto) }

    fun getLibraryState(spotifyUri: String, callback: (Result<LibraryStateDto?>) -> Unit) {
        if (!remoteManager.requireNonBlank(
                spotifyUri,
                SpotifyErrorMapper.ERROR_GET_LIBRARY_STATE,
                "spotifyUri has invalid format or is not set",
                callback,
            )
        ) {
            return
        }
        remoteManager.executeQuery(
            SpotifyErrorMapper.ERROR_GET_LIBRARY_STATE,
            "error when getting library state for uri: $spotifyUri",
            callback,
            { it.userApi.getLibraryState(spotifyUri) },
        ) { libraryState -> libraryState?.let(SpotifyDtoMapper::toLibraryStateDto) }
    }
}
