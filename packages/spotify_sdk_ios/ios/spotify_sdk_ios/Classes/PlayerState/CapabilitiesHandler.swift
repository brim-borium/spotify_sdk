import SpotifyiOS

class CapabilitiesHandler: NSObject, SPTAppRemoteUserAPIDelegate {
    private weak var appRemote: SPTAppRemote?
    private weak var subscribedAppRemote: SPTAppRemote?
    private var eventSink: SpotifySdkApiPigeonEventSink<CapabilitiesDto>?

    func setAppRemote(_ appRemote: SPTAppRemote?) {
        if let previous = self.appRemote, previous !== appRemote {
            if previous.userAPI?.delegate === self {
                previous.userAPI?.delegate = nil
            }
            if subscribedAppRemote === previous {
                subscribedAppRemote = nil
            }
        }
        self.appRemote = appRemote
        guard let currentRemote = appRemote, let userAPI = currentRemote.userAPI else {
            subscribedAppRemote = nil
            return
        }
        subscribeIfNeeded(for: currentRemote, userAPI: userAPI)
    }

    func listen(sink: SpotifySdkApiPigeonEventSink<CapabilitiesDto>) -> () -> Void {
        eventSink = sink
        if let currentRemote = appRemote, let userAPI = currentRemote.userAPI {
            userAPI.delegate = self
            userAPI.fetchCapabilities { [weak self] (capabilitiesResult, error) in
                guard error == nil, let userCapabilities = capabilitiesResult as? SPTAppRemoteUserCapabilities else { return }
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
        if subscribedAppRemote === currentRemote {
            return
        }
        subscribedAppRemote = currentRemote
        userAPI.delegate = self
        userAPI.subscribe(toCapabilityChanges: { [weak self, weak currentRemote] (_, error) in
            if let error = error {
                if self?.subscribedAppRemote === currentRemote {
                    self?.subscribedAppRemote = nil
                }
                print("Failed to subscribe to capability changes: \(error.localizedDescription)")
            }
        })
    }

    func userAPI(_ userAPI: SPTAppRemoteUserAPI, didReceive capabilities: SPTAppRemoteUserCapabilities) {
        eventSink?.success(State.capabilitiesDto(capabilities))
    }
}
