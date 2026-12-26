import Flutter
import SpotifyiOS

class PlayerHandler: NSObject {
    private unowned let remoteManager: RemoteManager

    init(remoteManager: RemoteManager) {
        self.remoteManager = remoteManager
        super.init()
    }

    private func withPlayerState<T>(
        completion: @escaping (Result<T, Error>) -> Void,
        _ block: @escaping (SPTAppRemotePlayerState, SPTAppRemotePlayerAPI) -> Void
    ) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.getPlayerState(
                RemoteManager.resultCallback(
                    errorCode: SpotifyErrorCode.playerApiError,
                    emptyMessage: "PlayerState is empty",
                    completion: completion
                ) { (playerState: SPTAppRemotePlayerState) in
                    block(playerState, playerAPI)
                }
            )
        }
    }

    func getPlayerState(completion: @escaping (Result<PlayerStateDto?, Error>) -> Void) {
        withPlayerState(completion: completion) { playerState, _ in
            completion(.success(SpotifyDtoMapper.playerStateDto(playerState)))
        }
    }

    func play(
        spotifyUri: String,
        asRadio: Bool,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.play(
                spotifyUri,
                asRadio: asRadio,
                callback: RemoteManager.voidCallback(
                    errorCode: SpotifyErrorCode.playerApiError,
                    completion: completion
                )
            )
        }
    }

    func pause(completion: @escaping (Result<Void, Error>) -> Void) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.pause(
                RemoteManager.voidCallback(
                    errorCode: SpotifyErrorCode.playerApiError,
                    completion: completion
                )
            )
        }
    }

    func resume(completion: @escaping (Result<Void, Error>) -> Void) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.resume(
                RemoteManager.voidCallback(
                    errorCode: SpotifyErrorCode.playerApiError,
                    completion: completion
                )
            )
        }
    }

    func queueTrack(
        spotifyUri: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.enqueueTrackUri(
                spotifyUri,
                callback: RemoteManager.voidCallback(
                    errorCode: SpotifyErrorCode.playerApiError,
                    completion: completion
                )
            )
        }
    }

    func skipNext(completion: @escaping (Result<Void, Error>) -> Void) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.skip(
                toNext: RemoteManager.voidCallback(
                    errorCode: SpotifyErrorCode.playerApiError,
                    completion: completion
                )
            )
        }
    }

    func skipPrevious(completion: @escaping (Result<Void, Error>) -> Void) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.skip(
                toPrevious: RemoteManager.voidCallback(
                    errorCode: SpotifyErrorCode.playerApiError,
                    completion: completion
                )
            )
        }
    }

    func skipToIndex(
        spotifyUri: String,
        trackIndex: Int64,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        remoteManager.withContentAPI(
            errorCode: SpotifyErrorCode.playerApiError,
            completion: completion
        ) { contentAPI in
            remoteManager.withPlayerAPI(
                errorCode: SpotifyErrorCode.playerApiError,
                completion: completion
            ) { playerAPI in
                let index = Int(trackIndex)
                contentAPI.fetchContentItem(
                    forURI: spotifyUri,
                    callback: RemoteManager.resultCallback(
                        errorCode: SpotifyErrorCode.playerApiError,
                        emptyError: { SpotifyErrorMapper.argumentError("No URI was specified") },
                        completion: completion
                    ) { (contentItem: SPTAppRemoteContentItem) in
                        playerAPI.play(
                            contentItem,
                            skipToTrackIndex: index,
                            callback: RemoteManager.voidCallback(
                                errorCode: SpotifyErrorCode.playerApiError,
                                completion: completion
                            )
                        )
                    }
                )
            }
        }
    }

    func seekTo(
        positionedMilliseconds: Int64,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.seek(
                toPosition: Int(positionedMilliseconds),
                callback: RemoteManager.voidCallback(
                    errorCode: SpotifyErrorCode.playerApiError,
                    completion: completion
                )
            )
        }
    }

    func seekToRelativePosition(
        relativeMilliseconds: Int64,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        withPlayerState(completion: completion) { playerState, playerAPI in
            let targetPos = max(0, playerState.playbackPosition + Int(relativeMilliseconds))
            playerAPI.seek(
                toPosition: targetPos,
                callback: RemoteManager.voidCallback(
                    errorCode: SpotifyErrorCode.playerApiError,
                    completion: completion
                )
            )
        }
    }

    func getCrossfadeState(completion: @escaping (Result<CrossfadeStateDto?, Error>) -> Void) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.getCrossfadeState(
                RemoteManager.resultCallback(
                    errorCode: SpotifyErrorCode.playerApiError,
                    emptyMessage: "CrossfadeState is empty",
                    completion: completion
                ) { (crossfadeState: SPTAppRemoteCrossfadeState) in
                    completion(.success(SpotifyDtoMapper.crossfadeStateDto(crossfadeState)))
                }
            )
        }
    }

    func setShuffle(
        shuffle: Bool,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.setShuffle(
                shuffle,
                callback: RemoteManager.voidCallback(
                    errorCode: SpotifyErrorCode.playerApiError,
                    completion: completion
                )
            )
        }
    }

    func toggleShuffle(completion: @escaping (Result<Void, Error>) -> Void) {
        withPlayerState(completion: completion) { playerState, playerAPI in
            let currentShuffle = playerState.playbackOptions.isShuffling
            playerAPI.setShuffle(
                !currentShuffle,
                callback: RemoteManager.voidCallback(
                    errorCode: SpotifyErrorCode.playerApiError,
                    completion: completion
                )
            )
        }
    }

    func setRepeatMode(
        repeatMode: RepeatModeDto,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.setRepeatMode(
                SpotifyDtoMapper.sdkRepeatMode(repeatMode),
                callback: RemoteManager.voidCallback(
                    errorCode: SpotifyErrorCode.playerApiError,
                    completion: completion
                )
            )
        }
    }

    func toggleRepeat(completion: @escaping (Result<Void, Error>) -> Void) {
        withPlayerState(completion: completion) { playerState, playerAPI in
            let nextMode: SPTAppRemotePlaybackOptionsRepeatMode
            switch playerState.playbackOptions.repeatMode {
            case .off: nextMode = .context
            case .context: nextMode = .track
            case .track: nextMode = .off
            @unknown default: nextMode = .off
            }
            playerAPI.setRepeatMode(
                nextMode,
                callback: RemoteManager.voidCallback(
                    errorCode: SpotifyErrorCode.playerApiError,
                    completion: completion
                )
            )
        }
    }

    func setPodcastPlaybackSpeed(
        speed: PodcastPlaybackSpeedDto,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        let sdkSpeed = SpotifyDtoMapper.podcastPlaybackSpeed(speed)
        remoteManager.withPlayerAPI(
            errorCode: SpotifyErrorCode.setPodcastPlaybackSpeedError,
            completion: completion
        ) { playerAPI in
            playerAPI.setPodcastPlaybackSpeed(
                sdkSpeed,
                callback: RemoteManager.voidCallback(
                    errorCode: SpotifyErrorCode.setPodcastPlaybackSpeedError,
                    completion: completion
                )
            )
        }
    }

    func switchToLocalDevice(completion: @escaping (Result<Void, Error>) -> Void) {
        completion(
            .failure(
                SpotifyErrorMapper.makeError(
                    code: SpotifyErrorCode.unimplemented,
                    message: "switchToLocalDevice is not implemented on iOS"
                )
            )
        )
    }
}
