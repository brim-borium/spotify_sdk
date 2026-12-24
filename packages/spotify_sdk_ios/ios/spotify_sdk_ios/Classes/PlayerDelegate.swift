import SpotifyiOS

class PlayerDelegate: NSObject, SPTAppRemotePlayerStateDelegate {
    var playerStateSink: SpotifySdkApiPigeonEventSink<PlayerStateDto>?
    var playerContextSink: SpotifySdkApiPigeonEventSink<PlayerContextDto>?

    func playerStateDidChange(_ playerState: SPTAppRemotePlayerState) {
        playerStateSink?.success(State.playerStateDto(playerState))
        playerContextSink?.success(State.playerContextDto(playerState))
    }
}
