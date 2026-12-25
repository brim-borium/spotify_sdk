import Flutter
import SpotifyiOS

class ConnectionStatusHandler: NSObject, SPTAppRemoteDelegate {
    private unowned let remoteManager: RemoteManager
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
        connectionCompletion = nil
    }

    func emitDisconnected(message: String) {
        eventSink?.success(
            ConnectionStatusDto(
                connected: false,
                message: message,
                errorCode: nil,
                errorDetails: nil
            )
        )
    }

    func appRemoteDidEstablishConnection(_ appRemote: SPTAppRemote) {
        if let active = remoteManager.appRemote, active !== appRemote {
            return
        }
        remoteManager.attachAppRemote(appRemote)
        remoteManager.userStatusHandler.updateConnectionStatus(isConnected: true)

        connectionCompletion?(.success(true))
        eventSink?.success(
            ConnectionStatusDto(
                connected: true,
                message: "Successfully connected to Spotify.",
                errorCode: nil,
                errorDetails: nil
            )
        )

        connectionCompletion = nil
    }

    func appRemote(_ appRemote: SPTAppRemote, didFailConnectionAttemptWithError error: Error?) {
        if let active = remoteManager.appRemote, active !== appRemote {
            return
        }
        if remoteManager.appRemote === appRemote {
            remoteManager.detachAppRemote()
        }
        remoteManager.userStatusHandler.updateConnectionStatus(isConnected: false)
        defer {
            connectionCompletion = nil
        }

        let mapped = SpotifyErrorMapper.mapConnectionError(error)
        eventSink?.success(makeDisconnectedStatus(mapped: mapped))
        connectionCompletion?(.failure(SpotifyErrorMapper.connectionPigeonError(error)))
    }

    func appRemote(_ appRemote: SPTAppRemote, didDisconnectWithError error: Error?) {
        if let active = remoteManager.appRemote, active !== appRemote {
            return
        }
        if remoteManager.appRemote === appRemote {
            remoteManager.detachAppRemote()
        }
        remoteManager.userStatusHandler.updateConnectionStatus(isConnected: false)
        let mapped = SpotifyErrorMapper.mapConnectionError(error)
        eventSink?.success(makeDisconnectedStatus(mapped: mapped))
    }

    private func makeDisconnectedStatus(mapped: MappedConnectionError) -> ConnectionStatusDto {
        return ConnectionStatusDto(
            connected: false,
            message: mapped.message,
            errorCode: mapped.code,
            errorDetails: mapped.details
        )
    }
}
