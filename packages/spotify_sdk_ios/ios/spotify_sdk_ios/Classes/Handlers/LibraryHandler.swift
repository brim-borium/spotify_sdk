import Flutter
import SpotifyiOS

class LibraryHandler: NSObject {
    private unowned let remoteManager: RemoteManager

    init(remoteManager: RemoteManager) {
        self.remoteManager = remoteManager
        super.init()
    }

    private static func voidCallback(_ completion: @escaping (Result<Void, Error>) -> Void) -> SPTAppRemoteCallback {
        return { _, error in
            if let error = error {
                completion(.failure(SpotifyErrorMapper.makeError(code: SpotifyErrorCode.libraryError, message: error.localizedDescription)))
            } else {
                completion(.success(()))
            }
        }
    }

    func addToLibrary(
        spotifyUri: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        remoteManager.withUserAPI(completion: completion) { userAPI in
            userAPI.addItemToLibrary(withURI: spotifyUri, callback: LibraryHandler.voidCallback(completion))
        }
    }

    func removeFromLibrary(
        spotifyUri: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        remoteManager.withUserAPI(completion: completion) { userAPI in
            userAPI.removeItemFromLibrary(withURI: spotifyUri, callback: LibraryHandler.voidCallback(completion))
        }
    }

    func getCapabilities(completion: @escaping (Result<CapabilitiesDto?, Error>) -> Void) {
        remoteManager.withUserAPI(
            errorCode: SpotifyErrorCode.getCapabilitiesError,
            completion: completion
        ) { userAPI in
            userAPI.fetchCapabilities { capabilitiesResult, error in
                guard error == nil else {
                    completion(
                        .failure(
                            SpotifyErrorMapper.makeError(
                                code: SpotifyErrorCode.getCapabilitiesError,
                                message: error?.localizedDescription ?? ""
                            )
                        )
                    )
                    return
                }
                guard let userCapabilities = capabilitiesResult as? SPTAppRemoteUserCapabilities else {
                    completion(
                        .failure(
                            SpotifyErrorMapper.makeError(
                                code: SpotifyErrorCode.getCapabilitiesError,
                                message: "Capabilities result is empty"
                            )
                        )
                    )
                    return
                }
                completion(.success(SpotifyDtoMapper.capabilitiesDto(userCapabilities)))
            }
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
            userAPI.fetchLibraryState(forURI: spotifyUri) { libraryStateResult, error in
                guard error == nil else {
                    completion(
                        .failure(
                            SpotifyErrorMapper.makeError(
                                code: SpotifyErrorCode.fetchLibraryStateError,
                                message: error?.localizedDescription ?? ""
                            )
                        )
                    )
                    return
                }
                guard let libraryState = libraryStateResult as? SPTAppRemoteLibraryState else {
                    completion(
                        .failure(
                            SpotifyErrorMapper.makeError(
                                code: SpotifyErrorCode.fetchLibraryStateError,
                                message: "LibraryState result is empty"
                            )
                        )
                    )
                    return
                }
                completion(.success(SpotifyDtoMapper.libraryStateDto(libraryState)))
            }
        }
    }
}
