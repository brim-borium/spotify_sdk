import Foundation

class UserStatusHandler: NSObject {
    private var isConnected: Bool = false
    private var eventSink: SpotifySdkApiPigeonEventSink<UserStatusDto>?

    func updateConnectionStatus(isConnected: Bool) {
        self.isConnected = isConnected
        emitStatus()
    }

    func listen(sink: SpotifySdkApiPigeonEventSink<UserStatusDto>) -> () -> Void {
        eventSink = sink
        emitStatus()
        return { [weak self, weak sink] in
            guard let self = self, let sink = sink else { return }
            if self.eventSink === sink {
                self.eventSink = nil
            }
        }
    }

    private func emitStatus() {
        guard let sink = eventSink else { return }
        sink.success(
            UserStatusDto(
                code: isConnected ? 0 : 1,
                shortMessage: isConnected ? "OK" : "NOT_LOGGED_IN",
                longMessage: isConnected ? "User logged in" : "User not logged in or disconnected"
            )
        )
    }
}
