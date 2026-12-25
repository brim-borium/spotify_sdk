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
            existing.delegate = nil
            if existing.isConnected {
                existing.disconnect()
            }
            detachAppRemote()
        }
        self.appRemote = appRemote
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
