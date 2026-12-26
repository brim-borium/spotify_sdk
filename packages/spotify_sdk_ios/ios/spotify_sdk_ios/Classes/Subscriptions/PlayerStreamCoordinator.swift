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
    private static let log = RemoteSubscriptionTracker.makeLog(
        category: "PlayerStreamCoordinator"
    )

    private let subscriptionTracker = RemoteSubscriptionTracker()
    private let playerStateEmitter = SingleEventStreamEmitter<PlayerStateDto>()
    private let playerContextEmitter = SingleEventStreamEmitter<PlayerContextDto>()
    private var latestPlayerState: SPTAppRemotePlayerState?
    private var isSubscribeConfirmed = false

    private var hasActiveListeners: Bool {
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
        return listen(
            emitter: playerStateEmitter,
            mapState: SpotifyDtoMapper.playerStateDto,
            onEvent: onEvent
        )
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
        return listen(
            emitter: playerContextEmitter,
            mapState: SpotifyDtoMapper.playerContextDto,
            onEvent: onEvent
        )
    }

    // MARK: - SPTAppRemotePlayerStateDelegate

    func playerStateDidChange(_ playerState: SPTAppRemotePlayerState) {
        latestPlayerState = playerState
        if playerStateEmitter.isListening {
            playerStateEmitter.emit(SpotifyDtoMapper.playerStateDto(playerState))
        }
        if playerContextEmitter.isListening {
            playerContextEmitter.emit(SpotifyDtoMapper.playerContextDto(playerState))
        }
    }

    // MARK: - Private Helpers

    private func listen<Event>(
        emitter: SingleEventStreamEmitter<Event>,
        mapState: @escaping (SPTAppRemotePlayerState) -> Event,
        onEvent: @escaping (Event) -> Void
    ) -> () -> Void {
        let cancel = emitter.listen(onEvent: onEvent)
        let startedNewSubscription = subscribeIfListening()
        if !startedNewSubscription, let currentRemote = subscriptionTracker.appRemote {
            deliverCurrentStateIfAvailable(
                to: emitter,
                for: currentRemote,
                mapState: mapState
            )
        }
        return { [weak self] in
            cancel()
            self?.unsubscribeIfNoListeners()
        }
    }

    @discardableResult
    private func subscribeIfListening() -> Bool {
        guard hasActiveListeners,
              let currentRemote = subscriptionTracker.appRemote,
              let playerAPI = currentRemote.playerAPI else {
            return false
        }
        return subscriptionTracker.subscribeIfNeeded(for: currentRemote) { onError in
            isSubscribeConfirmed = false
            playerAPI.delegate = self
            playerAPI.subscribe { [weak self, weak currentRemote] _, error in
                if let error = error {
                    onError(error)
                    if let self = self, currentRemote?.playerAPI?.delegate === self {
                        currentRemote?.playerAPI?.delegate = nil
                    }
                    os_log(
                        "Failed to subscribe to player state: %{public}@",
                        log: Self.log,
                        type: .error,
                        error.localizedDescription
                    )
                    return
                }
                if let self = self,
                   let targetRemote = currentRemote,
                   self.subscriptionTracker.isSubscribed(to: targetRemote) {
                    self.isSubscribeConfirmed = true
                }
            }
        }
    }

    private func deliverCurrentStateIfAvailable<Event>(
        to emitter: SingleEventStreamEmitter<Event>,
        for currentRemote: SPTAppRemote,
        mapState: @escaping (SPTAppRemotePlayerState) -> Event
    ) {
        guard subscriptionTracker.isSubscribed(to: currentRemote) else {
            return
        }
        if let cachedState = latestPlayerState {
            emitter.emit(mapState(cachedState))
            return
        }
        guard isSubscribeConfirmed, let playerAPI = currentRemote.playerAPI else {
            return
        }
        playerAPI.getPlayerState { [weak self, weak currentRemote] result, error in
            guard let self = self,
                  let targetRemote = currentRemote,
                  self.subscriptionTracker.isSubscribed(to: targetRemote),
                  error == nil,
                  let state = result as? SPTAppRemotePlayerState else {
                return
            }
            self.latestPlayerState = state
            if emitter.isListening {
                emitter.emit(mapState(state))
            }
        }
    }

    private func unsubscribeIfNoListeners() {
        guard !hasActiveListeners else {
            return
        }
        subscriptionTracker.unsubscribeIfNeeded { [weak self] currentRemote, wasSubscribed in
            guard let self = self else { return }
            self.teardownSubscription(on: currentRemote, wasSubscribed: wasSubscribed)
        }
    }

    private func teardownSubscription(on remote: SPTAppRemote, wasSubscribed: Bool) {
        latestPlayerState = nil
        isSubscribeConfirmed = false
        if wasSubscribed {
            remote.playerAPI?.unsubscribe(toPlayerState: nil)
        }
        if remote.playerAPI?.delegate === self {
            remote.playerAPI?.delegate = nil
        }
    }
}
