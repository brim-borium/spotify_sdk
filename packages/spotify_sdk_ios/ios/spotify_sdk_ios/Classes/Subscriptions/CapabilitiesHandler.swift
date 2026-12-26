import os.log
import SpotifyiOS

/// Lazily subscribes to `SPTAppRemoteUserAPI` capability changes while a Dart
/// listener is active and unsubscribes on cancel or remote detach/swap.
class CapabilitiesHandler: NSObject, SPTAppRemoteUserAPIDelegate {
    private static let log = RemoteSubscriptionTracker.makeLog(
        category: "CapabilitiesHandler"
    )

    private let subscriptionTracker = RemoteSubscriptionTracker()
    private let emitter = SingleEventStreamEmitter<CapabilitiesDto>()

    func setAppRemote(_ appRemote: SPTAppRemote?) {
        subscriptionTracker.setAppRemote(appRemote) { [weak self] previous, wasSubscribed in
            guard let self = self else { return }
            self.teardownSubscription(on: previous, wasSubscribed: wasSubscribed)
        }
        guard appRemote != nil else {
            return
        }
        subscribeIfListening(forceFetch: false)
    }

    func listen(sink: SpotifySdkApiPigeonEventSink<CapabilitiesDto>) -> () -> Void {
        return listen { dto in
            sink.success(dto)
        }
    }

    func listen(onEvent: @escaping (CapabilitiesDto) -> Void) -> () -> Void {
        let cancel = emitter.listen(onEvent: onEvent)
        subscribeIfListening(forceFetch: true)
        return { [weak self] in
            cancel()
            self?.unsubscribeIfNoListeners()
        }
    }

    private func subscribeIfListening(forceFetch: Bool) {
        guard emitter.isListening,
              let currentRemote = subscriptionTracker.appRemote,
              let userAPI = currentRemote.userAPI else {
            return
        }
        var shouldFetch = forceFetch
        subscriptionTracker.subscribeIfNeeded(for: currentRemote) { onError in
            shouldFetch = true
            userAPI.delegate = self
            userAPI.subscribe(toCapabilityChanges: { [weak self, weak currentRemote] _, error in
                if let error = error {
                    onError(error)
                    if let self = self, currentRemote?.userAPI?.delegate === self {
                        currentRemote?.userAPI?.delegate = nil
                    }
                    os_log(
                        "Failed to subscribe to capability changes: %{public}@",
                        log: Self.log,
                        type: .error,
                        error.localizedDescription
                    )
                }
            })
        }
        if shouldFetch {
            userAPI.fetchCapabilities { [weak self, weak currentRemote] capabilitiesResult, error in
                guard let self = self,
                      let targetRemote = currentRemote,
                      self.subscriptionTracker.appRemote === targetRemote,
                      self.emitter.isListening,
                      error == nil,
                      let userCapabilities = capabilitiesResult as? SPTAppRemoteUserCapabilities else {
                    return
                }
                self.userAPI(userAPI, didReceive: userCapabilities)
            }
        }
    }

    private func unsubscribeIfNoListeners() {
        guard !emitter.isListening else {
            return
        }
        subscriptionTracker.unsubscribeIfNeeded { [weak self] currentRemote, wasSubscribed in
            guard let self = self else { return }
            self.teardownSubscription(on: currentRemote, wasSubscribed: wasSubscribed)
        }
    }

    private func teardownSubscription(on remote: SPTAppRemote, wasSubscribed: Bool) {
        if wasSubscribed {
            remote.userAPI?.unsubscribe(toCapabilityChanges: nil)
        }
        if remote.userAPI?.delegate === self {
            remote.userAPI?.delegate = nil
        }
    }

    func userAPI(_ userAPI: SPTAppRemoteUserAPI, didReceive capabilities: SPTAppRemoteUserCapabilities) {
        emitter.emit(SpotifyDtoMapper.capabilitiesDto(capabilities))
    }
}
