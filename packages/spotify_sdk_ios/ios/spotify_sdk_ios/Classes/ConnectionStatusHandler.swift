import Flutter
import SpotifyiOS

class ConnectionStatusHandler: NSObject, SPTAppRemoteDelegate {
    var tokenCompletion: ((Result<String, Error>) -> Void)?
    var connectionCompletion: ((Result<Bool, Error>) -> Void)?
    private var eventSink: SpotifySdkApiPigeonEventSink<ConnectionStatusDto>?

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
        RemoteManager.shared.attachAppRemote(appRemote)
        RemoteManager.shared.userStatusHandler.updateConnectionStatus(isConnected: true)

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
        RemoteManager.shared.userStatusHandler.updateConnectionStatus(isConnected: false)
        defer {
            connectionCompletion = nil
            tokenCompletion = nil
        }

        if let error = error {
            let code = String(error._code)
            let message = error.localizedDescription
            eventSink?.success(
                ConnectionStatusDto(
                    connected: false,
                    message: nil,
                    errorCode: code,
                    errorDetails: message
                )
            )
            let pigeonError = SpotifyErrorMapper.makeError(code: code, message: message)
            connectionCompletion?(.failure(pigeonError))
            tokenCompletion?(.failure(pigeonError))
        } else {
            eventSink?.success(
                ConnectionStatusDto(
                    connected: false,
                    message: nil,
                    errorCode: nil,
                    errorDetails: nil
                )
            )
            let pigeonError = SpotifyErrorMapper.makeError(
                code: SpotifyErrorCode.errorConnection,
                message: "Failed Connection Attempt"
            )
            connectionCompletion?(.failure(pigeonError))
            tokenCompletion?(.failure(pigeonError))
        }
    }

    func appRemote(_ appRemote: SPTAppRemote, didDisconnectWithError error: Error?) {
        RemoteManager.shared.userStatusHandler.updateConnectionStatus(isConnected: false)
        if let error = error {
            eventSink?.success(
                ConnectionStatusDto(
                    connected: false,
                    message: nil,
                    errorCode: String(error._code),
                    errorDetails: error.localizedDescription
                )
            )
        } else {
            eventSink?.success(
                ConnectionStatusDto(
                    connected: false,
                    message: nil,
                    errorCode: nil,
                    errorDetails: nil
                )
            )
        }
    }
}
