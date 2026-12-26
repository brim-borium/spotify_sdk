import Foundation

class UserStatusHandler: NSObject {
    private var isConnected: Bool = false
    private var listenerToken: UUID?
    private var eventEmitter: ((UserStatusDto) -> Void)?

    func updateConnectionStatus(isConnected: Bool) {
        self.isConnected = isConnected
        emitStatus()
    }

    func listen(sink: SpotifySdkApiPigeonEventSink<UserStatusDto>) -> () -> Void {
        return listen { dto in
            sink.success(dto)
        }
    }

    func listen(onEvent: @escaping (UserStatusDto) -> Void) -> () -> Void {
        let token = UUID()
        listenerToken = token
        eventEmitter = onEvent
        emitStatus()
        return { [weak self] in
            guard let self = self, self.listenerToken == token else { return }
            self.listenerToken = nil
            self.eventEmitter = nil
        }
    }

    private func emitStatus() {
        eventEmitter?(
            UserStatusDto(
                code: isConnected ? 0 : 1,
                shortMessage: isConnected ? "OK" : "NOT_LOGGED_IN",
                longMessage: isConnected ? "User logged in" : "User not logged in or disconnected"
            )
        )
    }
}
