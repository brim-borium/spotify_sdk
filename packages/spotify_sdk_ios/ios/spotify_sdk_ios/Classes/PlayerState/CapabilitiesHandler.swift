import SpotifyiOS

class CapabilitiesHandler: NSObject, SPTAppRemoteUserAPIDelegate {
    private weak var appRemote: SPTAppRemote?
    private var eventSink: SpotifySdkApiPigeonEventSink<CapabilitiesDto>?

    func setAppRemote(_ appRemote: SPTAppRemote?) {
        self.appRemote = appRemote
        guard let userAPI = appRemote?.userAPI else { return }
        userAPI.delegate = self
        userAPI.subscribe(toCapabilityChanges: { (_, error) in
            if let error = error {
                print("Failed to subscribe to capability changes: \(error.localizedDescription)")
            }
        })
    }

    func listen(sink: SpotifySdkApiPigeonEventSink<CapabilitiesDto>) -> () -> Void {
        eventSink = sink
        if let userAPI = appRemote?.userAPI {
            userAPI.delegate = self
            userAPI.fetchCapabilities { [weak self] (capabilitiesResult, error) in
                guard error == nil, let userCapabilities = capabilitiesResult as? SPTAppRemoteUserCapabilities else { return }
                self?.userAPI(userAPI, didReceive: userCapabilities)
            }
            userAPI.subscribe(toCapabilityChanges: { (_, error) in
                if let error = error {
                    print("Failed to subscribe to capability changes: \(error.localizedDescription)")
                }
            })
        }
        return { [weak self, weak sink] in
            guard let self = self, let sink = sink else { return }
            if self.eventSink === sink {
                self.eventSink = nil
            }
        }
    }

    func userAPI(_ userAPI: SPTAppRemoteUserAPI, didReceive capabilities: SPTAppRemoteUserCapabilities) {
        eventSink?.success(State.capabilitiesDto(capabilities))
    }
}
