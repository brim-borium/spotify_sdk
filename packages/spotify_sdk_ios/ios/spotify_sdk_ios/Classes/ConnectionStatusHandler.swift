import Flutter
import SpotifyiOS

class ConnectionStatusHandler: NSObject, SPTAppRemoteDelegate {
    private unowned let remoteManager: RemoteManager
    var tokenCompletion: ((Result<String, Error>) -> Void)?
    var connectionCompletion: ((Result<Bool, Error>) -> Void)?
    private var eventSink: SpotifySdkApiPigeonEventSink<ConnectionStatusDto>?

    init(remoteManager: RemoteManager) {
        self.remoteManager = remoteManager
        super.init()
    }

    func listen(sink: SpotifySdkApiPigeonEventSink<ConnectionStatusDto>) -> () -> Void {
        eventSink = sink
        return { [weak self, weak sink] in
            guard let self = self, let sink = sink else { return }
            if self.eventSink === sink {
                self.eventSink = nil
            }
        }
    }

    func completePendingResults(with error: PigeonError) {
        connectionCompletion?(.failure(error))
        tokenCompletion?(.failure(error))
        connectionCompletion = nil
        tokenCompletion = nil
    }

    func appRemoteDidEstablishConnection(_ appRemote: SPTAppRemote) {
        remoteManager.attachAppRemote(appRemote)
        remoteManager.userStatusHandler.updateConnectionStatus(isConnected: true)

        connectionCompletion?(.success(true))
        tokenCompletion?(.success(appRemote.connectionParameters.accessToken ?? ""))
        eventSink?.success(
            ConnectionStatusDto(
                connected: true,
                message: nil,
                errorCode: nil,
                errorDetails: nil
            )
        )

        connectionCompletion = nil
        tokenCompletion = nil
    }

    func appRemote(_ appRemote: SPTAppRemote, didFailConnectionAttemptWithError error: Error?) {
        if remoteManager.appRemote === appRemote {
            remoteManager.detachAppRemote()
        }
        remoteManager.userStatusHandler.updateConnectionStatus(isConnected: false)
        defer {
            connectionCompletion = nil
            tokenCompletion = nil
        }

        eventSink?.success(makeDisconnectedStatus(error: error))

        if let error = error {
            let code = String(error._code)
            let message = error.localizedDescription
            let pigeonError = SpotifyErrorMapper.makeError(code: code, message: message)
            connectionCompletion?(.failure(pigeonError))
            tokenCompletion?(.failure(pigeonError))
        } else {
            let pigeonError = SpotifyErrorMapper.makeError(
                code: SpotifyErrorCode.errorConnection,
                message: "Failed Connection Attempt"
            )
            connectionCompletion?(.failure(pigeonError))
            tokenCompletion?(.failure(pigeonError))
        }
    }

    func appRemote(_ appRemote: SPTAppRemote, didDisconnectWithError error: Error?) {
        if remoteManager.appRemote === appRemote {
            remoteManager.detachAppRemote()
        }
        remoteManager.userStatusHandler.updateConnectionStatus(isConnected: false)
        eventSink?.success(makeDisconnectedStatus(error: error))
    }

    private func makeDisconnectedStatus(error: Error?) -> ConnectionStatusDto {
        return ConnectionStatusDto(
            connected: false,
            message: nil,
            errorCode: error.map { String($0._code) },
            errorDetails: error?.localizedDescription
        )
    }
}
