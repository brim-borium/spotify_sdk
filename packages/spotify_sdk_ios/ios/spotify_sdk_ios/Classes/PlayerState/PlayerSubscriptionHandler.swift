import SpotifyiOS

class PlayerSubscriptionHandler<Dto>: NSObject {
    private weak var appRemote: SPTAppRemote?
    private let playerDelegate: PlayerDelegate
    private let sinkKeyPath: ReferenceWritableKeyPath<PlayerDelegate, SpotifySdkApiPigeonEventSink<Dto>?>
    private var eventSink: SpotifySdkApiPigeonEventSink<Dto>?

    init(
        playerDelegate: PlayerDelegate,
        sinkKeyPath: ReferenceWritableKeyPath<PlayerDelegate, SpotifySdkApiPigeonEventSink<Dto>?>
    ) {
        self.playerDelegate = playerDelegate
        self.sinkKeyPath = sinkKeyPath
        super.init()
    }

    func setAppRemote(_ appRemote: SPTAppRemote?) {
        self.appRemote = appRemote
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
            }
        }
    }

    private func subscribeIfListening() {
        guard eventSink != nil, let playerAPI = appRemote?.playerAPI else { return }
        playerAPI.delegate = playerDelegate
        playerAPI.subscribe { (_, error) in
            guard error == nil else { return }
        }
    }
}
