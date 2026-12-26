import os.log
import SpotifyiOS

/// Coordinates both `PlayerStateDto` and `PlayerContextDto` streams behind a
/// single `SPTAppRemotePlayerStateDelegate` and `RemoteSubscriptionTracker`.
///
/// Guarantees at most one `playerAPI.subscribe(toPlayerState:)` IPC call per
/// `SPTAppRemote` even when both streams are active, and automatically
/// unsubscribes when the last active listener cancels or when the remote is
/// detached/swapped.
class PlayerStreamCoordinator: NSObject, SPTAppRemotePlayerStateDelegate {
    private static let log = OSLog(
        subsystem: "de.minimalme.spotify_sdk",
        category: "PlayerStreamCoordinator"
    )

    private let subscriptionTracker = RemoteSubscriptionTracker()
    private let playerStateEmitter = SingleEventStreamEmitter<PlayerStateDto>()
    private let playerContextEmitter = SingleEventStreamEmitter<PlayerContextDto>()

    var hasActiveListeners: Bool {
        return playerStateEmitter.isListening || playerContextEmitter.isListening
    }

    func setAppRemote(_ appRemote: SPTAppRemote?) {
        subscriptionTracker.setAppRemote(appRemote) { [weak self] previous, wasSubscribed in
            guard let self = self else { return }
            self.teardownSubscription(on: previous, wasSubscribed: wasSubscribed)
        }
        guard appRemote != nil else {
            return
        }
        subscribeIfListening()
    }

    func listenPlayerState(
        sink: SpotifySdkApiPigeonEventSink<PlayerStateDto>
    ) -> () -> Void {
        return listenPlayerState { dto in
            sink.success(dto)
        }
    }

    func listenPlayerState(
        onEvent: @escaping (PlayerStateDto) -> Void
    ) -> () -> Void {
        let cancel = playerStateEmitter.listen(onEvent: onEvent)
        subscribeIfListening()
        return { [weak self] in
            cancel()
            self?.unsubscribeIfNoListeners()
        }
    }

    func listenPlayerContext(
        sink: SpotifySdkApiPigeonEventSink<PlayerContextDto>
    ) -> () -> Void {
        return listenPlayerContext { dto in
            sink.success(dto)
        }
    }

    func listenPlayerContext(
        onEvent: @escaping (PlayerContextDto) -> Void
    ) -> () -> Void {
        let cancel = playerContextEmitter.listen(onEvent: onEvent)
        subscribeIfListening()
        return { [weak self] in
            cancel()
            self?.unsubscribeIfNoListeners()
        }
    }

    // MARK: - SPTAppRemotePlayerStateDelegate

    func playerStateDidChange(_ playerState: SPTAppRemotePlayerState) {
        if playerStateEmitter.isListening {
            playerStateEmitter.emit(SpotifyDtoMapper.playerStateDto(playerState))
        }
        if playerContextEmitter.isListening {
            playerContextEmitter.emit(SpotifyDtoMapper.playerContextDto(playerState))
        }
    }

    // MARK: - Private Helpers

    private func subscribeIfListening() {
        guard hasActiveListeners,
              let currentRemote = subscriptionTracker.appRemote,
              let playerAPI = currentRemote.playerAPI else {
            return
        }
        subscriptionTracker.subscribeIfNeeded(for: currentRemote) { onError in
            playerAPI.delegate = self
            playerAPI.subscribe { _, error in
                if let error = error {
                    onError(error)
                    os_log(
                        "Failed to subscribe to player state: %{public}@",
                        log: Self.log,
                        type: .error,
                        error.localizedDescription
                    )
                }
            }
        }
    }

    private func unsubscribeIfNoListeners() {
        guard !hasActiveListeners else {
            return
        }
        subscriptionTracker.unsubscribeIfNeeded { [weak self] currentRemote in
            guard let self = self else { return }
            self.teardownSubscription(on: currentRemote, wasSubscribed: true)
        }
    }

    private func teardownSubscription(on remote: SPTAppRemote, wasSubscribed: Bool) {
        if wasSubscribed {
            remote.playerAPI?.unsubscribe(toPlayerState: nil)
        }
        if remote.playerAPI?.delegate === self {
            remote.playerAPI?.delegate = nil
        }
    }
}
