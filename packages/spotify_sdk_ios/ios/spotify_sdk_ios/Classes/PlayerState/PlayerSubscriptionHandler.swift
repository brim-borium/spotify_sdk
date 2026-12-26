import SpotifyiOS

class PlayerSubscriptionHandler<Dto>: NSObject {
    private let subscriptionTracker = RemoteSubscriptionTracker()
    private let playerDelegate: PlayerDelegate
    private let sinkKeyPath: ReferenceWritableKeyPath<PlayerDelegate, SpotifySdkApiPigeonEventSink<Dto>?>
    private var eventSink: SpotifySdkApiPigeonEventSink<Dto>?
    private var isListeningForTesting = false

    init(
        playerDelegate: PlayerDelegate,
        sinkKeyPath: ReferenceWritableKeyPath<PlayerDelegate, SpotifySdkApiPigeonEventSink<Dto>?>
    ) {
        self.playerDelegate = playerDelegate
        self.sinkKeyPath = sinkKeyPath
        super.init()
    }

    func setAppRemote(_ appRemote: SPTAppRemote?) {
        subscriptionTracker.setAppRemote(appRemote) { [playerDelegate] previous in
            if previous.playerAPI?.delegate === playerDelegate {
                previous.playerAPI?.delegate = nil
            }
        }
        if appRemote == nil {
            return
        }
        subscribeIfListening()
    }

    func listen(sink: SpotifySdkApiPigeonEventSink<Dto>) -> () -> Void {
        eventSink = sink
        playerDelegate[keyPath: sinkKeyPath] = sink
        subscribeIfListening()
        return { [weak self, weak sink] in
            guard let self = self, let sink = sink else { return }
            if self.eventSink === sink {
                self.eventSink = nil
                self.playerDelegate[keyPath: self.sinkKeyPath] = nil
                self.subscriptionTracker.resetSubscription()
            }
        }
    }

    /// Test seam enabling subscription lifecycle unit tests without constructing
    /// a `fileprivate` Pigeon event sink.
    internal func startListeningForTesting() -> () -> Void {
        isListeningForTesting = true
        subscribeIfListening()
        return { [weak self] in
            guard let self = self else { return }
            self.isListeningForTesting = false
            self.subscriptionTracker.resetSubscription()
        }
    }

    private func subscribeIfListening() {
        guard (eventSink != nil || isListeningForTesting),
              let currentRemote = subscriptionTracker.appRemote,
              let playerAPI = currentRemote.playerAPI else {
            return
        }
        subscriptionTracker.subscribeIfNeeded(for: currentRemote) { onError in
            playerAPI.delegate = playerDelegate
            playerAPI.subscribe { (_, error) in
                if let error = error {
                    onError(error)
                }
            }
        }
    }
}
