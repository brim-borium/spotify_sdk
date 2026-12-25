import SpotifyiOS

class PlayerSubscriptionHandler<Dto>: NSObject {
    private weak var appRemote: SPTAppRemote?
    private weak var subscribedAppRemote: SPTAppRemote?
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
        if let previous = self.appRemote, previous !== appRemote {
            if previous.playerAPI?.delegate === playerDelegate {
                previous.playerAPI?.delegate = nil
            }
            if subscribedAppRemote === previous {
                subscribedAppRemote = nil
            }
        }
        self.appRemote = appRemote
        if appRemote == nil {
            subscribedAppRemote = nil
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
                self.subscribedAppRemote = nil
            }
        }
    }

    private func subscribeIfListening() {
        guard eventSink != nil, let currentRemote = appRemote, let playerAPI = currentRemote.playerAPI else {
            return
        }
        if subscribedAppRemote === currentRemote {
            return
        }
        subscribedAppRemote = currentRemote
        playerAPI.delegate = playerDelegate
        playerAPI.subscribe { [weak self, weak currentRemote] (_, error) in
            if error != nil, self?.subscribedAppRemote === currentRemote {
                self?.subscribedAppRemote = nil
            }
        }
    }
}
