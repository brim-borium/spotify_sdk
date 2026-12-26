import Flutter
import SpotifyiOS

class RemoteManager: NSObject {
    static let shared = RemoteManager()

    var isRegistered: Bool = false
    var appRemote: SPTAppRemote?
    var sessionManager: SPTSessionManager?
    let playerDelegate = PlayerDelegate()
    lazy var connectionStatusHandler = ConnectionStatusHandler(remoteManager: self)
    lazy var playerStateHandler = PlayerSubscriptionHandler<PlayerStateDto>(
        playerDelegate: playerDelegate,
        sinkKeyPath: \.playerStateSink
    )
    lazy var playerContextHandler = PlayerSubscriptionHandler<PlayerContextDto>(
        playerDelegate: playerDelegate,
        sinkKeyPath: \.playerContextSink
    )
    let capabilitiesHandler = CapabilitiesHandler()
    let userStatusHandler = UserStatusHandler()
    private var detachHooks: [() -> Void] = []

    override init() {
        super.init()
    }

    func addDetachHook(_ hook: @escaping () -> Void) {
        detachHooks.append(hook)
    }

    /// Replaces any existing `SPTAppRemote` cleanly before starting a new
    /// connection attempt without prematurely subscribing stream handlers.
    func prepareAppRemote(_ appRemote: SPTAppRemote) {
        if let existing = self.appRemote, existing !== appRemote {
            teardownAppRemote()
        }
        self.appRemote = appRemote
    }

    /// Disconnects any active `SPTAppRemote` session and detaches all stream
    /// handlers and delegates.
    func teardownAppRemote() {
        if let existing = appRemote {
            existing.delegate = nil
            if existing.isConnected {
                existing.disconnect()
            }
        }
        detachAppRemote()
    }

    func attachAppRemote(_ appRemote: SPTAppRemote) {
        self.appRemote = appRemote
        playerStateHandler.setAppRemote(appRemote)
        playerContextHandler.setAppRemote(appRemote)
        capabilitiesHandler.setAppRemote(appRemote)
    }

    func detachAppRemote() {
        playerStateHandler.setAppRemote(nil)
        playerContextHandler.setAppRemote(nil)
        capabilitiesHandler.setAppRemote(nil)
        detachHooks.forEach { $0() }
        appRemote?.delegate = nil
        appRemote = nil
    }
}

/// Shared weak-reference tracker that deduplicates `SPTAppRemote` native
/// subscriptions across reconnects and clears delegates when the active
/// `SPTAppRemote` instance changes.
final class RemoteSubscriptionTracker {
    private(set) weak var appRemote: SPTAppRemote?
    private weak var subscribedAppRemote: SPTAppRemote?

    func setAppRemote(
        _ newRemote: SPTAppRemote?,
        clearDelegate: (SPTAppRemote) -> Void
    ) {
        if let previous = appRemote, previous !== newRemote {
            clearDelegate(previous)
            if subscribedAppRemote === previous {
                subscribedAppRemote = nil
            }
        }
        appRemote = newRemote
        if newRemote == nil {
            subscribedAppRemote = nil
        }
    }

    func resetSubscription() {
        subscribedAppRemote = nil
    }

    /// Runs `subscribe` at most once per `currentRemote` instance, resetting
    /// the subscription marker if the callback reports an error so a later
    /// retry can re-subscribe cleanly.
    func subscribeIfNeeded(
        for currentRemote: SPTAppRemote,
        subscribe: (_ onError: @escaping (Error) -> Void) -> Void
    ) {
        if subscribedAppRemote === currentRemote {
            return
        }
        subscribedAppRemote = currentRemote
        subscribe { [weak self, weak currentRemote] _ in
            if self?.subscribedAppRemote === currentRemote {
                self?.subscribedAppRemote = nil
            }
        }
    }
}
