import Flutter
import SpotifyiOS

class PlayerHandler: NSObject {
    private unowned let remoteManager: RemoteManager

    init(remoteManager: RemoteManager) {
        self.remoteManager = remoteManager
        super.init()
    }

    private static func voidCallback(
        errorCode: String = SpotifyErrorCode.playerApiError,
        _ completion: @escaping (Result<Void, Error>) -> Void
    ) -> SPTAppRemoteCallback {
        return { _, error in
            if let error = error {
                completion(.failure(SpotifyErrorMapper.makeError(code: errorCode, message: error.localizedDescription)))
            } else {
                completion(.success(()))
            }
        }
    }

    private func withPlayerState<T>(
        completion: @escaping (Result<T, Error>) -> Void,
        _ block: @escaping (SPTAppRemotePlayerState, SPTAppRemotePlayerAPI) -> Void
    ) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.getPlayerState { playerState, error in
                guard error == nil else {
                    completion(
                        .failure(
                            SpotifyErrorMapper.makeError(
                                code: SpotifyErrorCode.playerApiError,
                                message: error?.localizedDescription ?? ""
                            )
                        )
                    )
                    return
                }
                guard let playerState = playerState as? SPTAppRemotePlayerState else {
                    completion(
                        .failure(
                            SpotifyErrorMapper.makeError(
                                code: SpotifyErrorCode.playerApiError,
                                message: "PlayerState is empty"
                            )
                        )
                    )
                    return
                }
                block(playerState, playerAPI)
            }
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
            playerAPI.play(spotifyUri, asRadio: asRadio, callback: PlayerHandler.voidCallback(completion))
        }
    }

    func pause(completion: @escaping (Result<Void, Error>) -> Void) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.pause(PlayerHandler.voidCallback(completion))
        }
    }

    func resume(completion: @escaping (Result<Void, Error>) -> Void) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.resume(PlayerHandler.voidCallback(completion))
        }
    }

    func queueTrack(
        spotifyUri: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.enqueueTrackUri(spotifyUri, callback: PlayerHandler.voidCallback(completion))
        }
    }

    func skipNext(completion: @escaping (Result<Void, Error>) -> Void) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.skip(toNext: PlayerHandler.voidCallback(completion))
        }
    }

    func skipPrevious(completion: @escaping (Result<Void, Error>) -> Void) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.skip(toPrevious: PlayerHandler.voidCallback(completion))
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
                contentAPI.fetchContentItem(forURI: spotifyUri) { contentItemResult, error in
                    guard error == nil else {
                        completion(
                            .failure(
                                SpotifyErrorMapper.makeError(
                                    code: SpotifyErrorCode.playerApiError,
                                    message: error?.localizedDescription ?? ""
                                )
                            )
                        )
                        return
                    }
                    guard let contentItem = contentItemResult as? SPTAppRemoteContentItem else {
                        completion(.failure(SpotifyErrorMapper.argumentError("No URI was specified")))
                        return
                    }
                    playerAPI.play(
                        contentItem,
                        skipToTrackIndex: index,
                        callback: PlayerHandler.voidCallback(completion)
                    )
                }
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
                callback: PlayerHandler.voidCallback(completion)
            )
        }
    }

    func seekToRelativePosition(
        relativeMilliseconds: Int64,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        withPlayerState(completion: completion) { playerState, playerAPI in
            let targetPos = max(0, playerState.playbackPosition + Int(relativeMilliseconds))
            playerAPI.seek(toPosition: targetPos, callback: PlayerHandler.voidCallback(completion))
        }
    }

    func getCrossfadeState(completion: @escaping (Result<CrossfadeStateDto?, Error>) -> Void) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.getCrossfadeState { crossfadeState, error in
                guard error == nil else {
                    completion(
                        .failure(
                            SpotifyErrorMapper.makeError(
                                code: SpotifyErrorCode.playerApiError,
                                message: error?.localizedDescription ?? ""
                            )
                        )
                    )
                    return
                }
                guard let crossfadeState = crossfadeState as? SPTAppRemoteCrossfadeState else {
                    completion(
                        .failure(
                            SpotifyErrorMapper.makeError(
                                code: SpotifyErrorCode.playerApiError,
                                message: "CrossfadeState is empty"
                            )
                        )
                    )
                    return
                }
                completion(.success(SpotifyDtoMapper.crossfadeStateDto(crossfadeState)))
            }
        }
    }

    func setShuffle(
        shuffle: Bool,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.setShuffle(shuffle, callback: PlayerHandler.voidCallback(completion))
        }
    }

    func toggleShuffle(completion: @escaping (Result<Void, Error>) -> Void) {
        withPlayerState(completion: completion) { playerState, playerAPI in
            let currentShuffle = playerState.playbackOptions.isShuffling
            playerAPI.setShuffle(!currentShuffle, callback: PlayerHandler.voidCallback(completion))
        }
    }

    func setRepeatMode(
        repeatMode: RepeatModeDto,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        remoteManager.withPlayerAPI(completion: completion) { playerAPI in
            playerAPI.setRepeatMode(
                SpotifyDtoMapper.sdkRepeatMode(repeatMode),
                callback: PlayerHandler.voidCallback(completion)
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
            playerAPI.setRepeatMode(nextMode, callback: PlayerHandler.voidCallback(completion))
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
                callback: PlayerHandler.voidCallback(
                    errorCode: SpotifyErrorCode.setPodcastPlaybackSpeedError,
                    completion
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
