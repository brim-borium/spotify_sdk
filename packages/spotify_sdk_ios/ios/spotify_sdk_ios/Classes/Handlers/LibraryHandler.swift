import Flutter
import SpotifyiOS

class LibraryHandler: NSObject {
    private unowned let remoteManager: RemoteManager

    init(remoteManager: RemoteManager) {
        self.remoteManager = remoteManager
        super.init()
    }

    private func voidCallback(_ completion: @escaping (Result<Void, Error>) -> Void) -> SPTAppRemoteCallback {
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
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.userAPI?.addItemToLibrary(withURI: spotifyUri, callback: voidCallback(completion))
    }

    func removeFromLibrary(
        spotifyUri: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.userAPI?.removeItemFromLibrary(withURI: spotifyUri, callback: voidCallback(completion))
    }

    func getCapabilities(completion: @escaping (Result<CapabilitiesDto?, Error>) -> Void) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.userAPI?.fetchCapabilities(callback: { (capabilitiesResult, error) in
            guard error == nil else {
                completion(.failure(SpotifyErrorMapper.makeError(code: "getCapabilitiesError", message: error?.localizedDescription ?? "")))
                return
            }
            guard let userCapabilities = capabilitiesResult as? SPTAppRemoteUserCapabilities else {
                completion(.failure(SpotifyErrorMapper.makeError(code: "getCapabilitiesError", message: "Capabilities result is empty")))
                return
            }
            completion(.success(SpotifyDtoMapper.capabilitiesDto(userCapabilities)))
        })
    }

    func getLibraryState(
        spotifyUri: String,
        completion: @escaping (Result<LibraryStateDto?, Error>) -> Void
    ) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.userAPI?.fetchLibraryState(forURI: spotifyUri, callback: { libraryStateResult, error in
            guard error == nil else {
                completion(.failure(SpotifyErrorMapper.makeError(code: "fetchLibraryStateError", message: error?.localizedDescription ?? "")))
                return
            }
            guard let libraryState = libraryStateResult as? SPTAppRemoteLibraryState else {
                completion(.failure(SpotifyErrorMapper.makeError(code: "fetchLibraryStateError", message: "LibraryState result is empty")))
                return
            }
            completion(.success(SpotifyDtoMapper.libraryStateDto(libraryState)))
        })
    }
}
