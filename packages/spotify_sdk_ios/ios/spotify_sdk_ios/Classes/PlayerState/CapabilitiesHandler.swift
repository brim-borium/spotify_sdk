import SpotifyiOS

class CapabilitiesHandler: NSObject, SPTAppRemoteUserAPIDelegate {
    private let subscriptionTracker = RemoteSubscriptionTracker()
    private var eventSink: SpotifySdkApiPigeonEventSink<CapabilitiesDto>?

    func setAppRemote(_ appRemote: SPTAppRemote?) {
        subscriptionTracker.setAppRemote(appRemote) { [weak self] previous in
            guard let self = self else { return }
            if previous.userAPI?.delegate === self {
                previous.userAPI?.delegate = nil
            }
        }
        guard let currentRemote = appRemote, let userAPI = currentRemote.userAPI else {
            subscriptionTracker.resetSubscription()
            return
        }
        subscribeIfNeeded(for: currentRemote, userAPI: userAPI)
    }

    func listen(sink: SpotifySdkApiPigeonEventSink<CapabilitiesDto>) -> () -> Void {
        eventSink = sink
        if let currentRemote = subscriptionTracker.appRemote,
           let userAPI = currentRemote.userAPI {
            userAPI.delegate = self
            userAPI.fetchCapabilities { [weak self] (capabilitiesResult, error) in
                guard error == nil,
                      let userCapabilities = capabilitiesResult as? SPTAppRemoteUserCapabilities else {
                    return
                }
                self?.userAPI(userAPI, didReceive: userCapabilities)
            }
            subscribeIfNeeded(for: currentRemote, userAPI: userAPI)
        }
        return { [weak self, weak sink] in
            guard let self = self, let sink = sink else { return }
            if self.eventSink === sink {
                self.eventSink = nil
            }
        }
    }

    private func subscribeIfNeeded(
        for currentRemote: SPTAppRemote,
        userAPI: SPTAppRemoteUserAPI
    ) {
        subscriptionTracker.subscribeIfNeeded(for: currentRemote) { onError in
            userAPI.delegate = self
            userAPI.subscribe(toCapabilityChanges: { (_, error) in
                if let error = error {
                    onError(error)
                    print("Failed to subscribe to capability changes: \(error.localizedDescription)")
                }
            })
        }
    }

    func userAPI(_ userAPI: SPTAppRemoteUserAPI, didReceive capabilities: SPTAppRemoteUserCapabilities) {
        eventSink?.success(State.capabilitiesDto(capabilities))
    }
}
