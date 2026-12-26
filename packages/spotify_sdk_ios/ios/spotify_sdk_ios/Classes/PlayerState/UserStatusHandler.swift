import Foundation

class UserStatusHandler: NSObject {
    private var isConnected: Bool = false
    private let emitter = SingleEventStreamEmitter<UserStatusDto>()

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
        let cancel = emitter.listen(onEvent: onEvent)
        emitStatus()
        return cancel
    }

    private func emitStatus() {
        emitter.emit(
            UserStatusDto(
                code: isConnected ? 0 : 1,
                shortMessage: isConnected ? "OK" : "NOT_LOGGED_IN",
                longMessage: isConnected ? "User logged in" : "User not logged in or disconnected"
            )
        )
    }
}
