import Flutter
import SpotifyiOS

class LibraryHandler: NSObject {
    private unowned let remoteManager: RemoteManager

    init(remoteManager: RemoteManager) {
        self.remoteManager = remoteManager
        super.init()
    }

    func addToLibrary(
        spotifyUri: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        remoteManager.withUserAPI(completion: completion) { userAPI in
            userAPI.addItemToLibrary(
                withURI: spotifyUri,
                callback: RemoteManager.voidCallback(
                    errorCode: SpotifyErrorCode.libraryError,
                    completion: completion
                )
            )
        }
    }

    func removeFromLibrary(
        spotifyUri: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        remoteManager.withUserAPI(completion: completion) { userAPI in
            userAPI.removeItemFromLibrary(
                withURI: spotifyUri,
                callback: RemoteManager.voidCallback(
                    errorCode: SpotifyErrorCode.libraryError,
                    completion: completion
                )
            )
        }
    }

    func getCapabilities(completion: @escaping (Result<CapabilitiesDto?, Error>) -> Void) {
        remoteManager.withUserAPI(
            errorCode: SpotifyErrorCode.getCapabilitiesError,
            completion: completion
        ) { userAPI in
            userAPI.fetchCapabilities(
                callback: RemoteManager.resultCallback(
                    errorCode: SpotifyErrorCode.getCapabilitiesError,
                    emptyMessage: "Capabilities result is empty",
                    completion: completion
                ) { (userCapabilities: SPTAppRemoteUserCapabilities) in
                    completion(.success(SpotifyDtoMapper.capabilitiesDto(userCapabilities)))
                }
            )
        }
    }

    func getLibraryState(
        spotifyUri: String,
        completion: @escaping (Result<LibraryStateDto?, Error>) -> Void
    ) {
        remoteManager.withUserAPI(
            errorCode: SpotifyErrorCode.fetchLibraryStateError,
            completion: completion
        ) { userAPI in
            userAPI.fetchLibraryState(
                forURI: spotifyUri,
                callback: RemoteManager.resultCallback(
                    errorCode: SpotifyErrorCode.fetchLibraryStateError,
                    emptyMessage: "LibraryState result is empty",
                    completion: completion
                ) { (libraryState: SPTAppRemoteLibraryState) in
                    completion(.success(SpotifyDtoMapper.libraryStateDto(libraryState)))
                }
            )
        }
    }
}
