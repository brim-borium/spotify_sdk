import Flutter
import SpotifyiOS

class PlayerHandler: NSObject {
    private unowned let remoteManager: RemoteManager

    init(remoteManager: RemoteManager) {
        self.remoteManager = remoteManager
        super.init()
    }

    private func voidCallback(_ completion: @escaping (Result<Void, Error>) -> Void) -> SPTAppRemoteCallback {
        return { _, error in
            if let error = error {
                completion(.failure(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: error.localizedDescription)))
            } else {
                completion(.success(()))
            }
        }
    }

    func getPlayerState(completion: @escaping (Result<PlayerStateDto?, Error>) -> Void) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.playerAPI?.getPlayerState({ (playerState, error) in
            guard error == nil else {
                completion(.failure(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: error?.localizedDescription ?? "")))
                return
            }
            guard let playerState = playerState as? SPTAppRemotePlayerState else {
                completion(.failure(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: "PlayerState is empty")))
                return
            }
            completion(.success(SpotifyDtoMapper.playerStateDto(playerState)))
        })
    }

    func play(
        spotifyUri: String,
        asRadio: Bool,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.playerAPI?.play(spotifyUri, asRadio: asRadio, callback: voidCallback(completion))
    }

    func pause(completion: @escaping (Result<Void, Error>) -> Void) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.playerAPI?.pause(voidCallback(completion))
    }

    func resume(completion: @escaping (Result<Void, Error>) -> Void) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.playerAPI?.resume(voidCallback(completion))
    }

    func queueTrack(
        spotifyUri: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.playerAPI?.enqueueTrackUri(spotifyUri, callback: voidCallback(completion))
    }

    func skipNext(completion: @escaping (Result<Void, Error>) -> Void) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.playerAPI?.skip(toNext: voidCallback(completion))
    }

    func skipPrevious(completion: @escaping (Result<Void, Error>) -> Void) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.playerAPI?.skip(toPrevious: voidCallback(completion))
    }

    func skipToIndex(
        spotifyUri: String,
        trackIndex: Int64,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        let index = Int(trackIndex)
        appRemote.contentAPI?.fetchContentItem(forURI: spotifyUri, callback: { [weak self] (contentItemResult, error) in
            guard let self = self else { return }
            guard error == nil else {
                completion(.failure(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: error?.localizedDescription ?? "")))
                return
            }
            guard let contentItem = contentItemResult as? SPTAppRemoteContentItem else {
                completion(.failure(SpotifyErrorMapper.argumentError("No URI was specified")))
                return
            }
            appRemote.playerAPI?.play(contentItem, skipToTrackIndex: index, callback: self.voidCallback(completion))
        })
    }

    func seekTo(
        positionedMilliseconds: Int64,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.playerAPI?.seek(toPosition: Int(positionedMilliseconds), callback: voidCallback(completion))
    }

    func seekToRelativePosition(
        relativeMilliseconds: Int64,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.playerAPI?.getPlayerState({ [weak self] (playerState, error) in
            guard let self = self else { return }
            guard error == nil else {
                completion(.failure(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: error?.localizedDescription ?? "")))
                return
            }
            guard let playerState = playerState as? SPTAppRemotePlayerState else {
                completion(.failure(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: "PlayerState is empty")))
                return
            }
            let targetPos = max(0, playerState.playbackPosition + Int(relativeMilliseconds))
            appRemote.playerAPI?.seek(toPosition: targetPos, callback: self.voidCallback(completion))
        })
    }

    func getCrossfadeState(completion: @escaping (Result<CrossfadeStateDto?, Error>) -> Void) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.playerAPI?.getCrossfadeState({ (crossfadeState, error) in
            guard error == nil else {
                completion(.failure(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: error?.localizedDescription ?? "")))
                return
            }
            guard let crossfadeState = crossfadeState as? SPTAppRemoteCrossfadeState else {
                completion(.failure(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: "CrossfadeState is empty")))
                return
            }
            completion(.success(SpotifyDtoMapper.crossfadeStateDto(crossfadeState)))
        })
    }

    func setShuffle(
        shuffle: Bool,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.playerAPI?.setShuffle(shuffle, callback: voidCallback(completion))
    }

    func toggleShuffle(completion: @escaping (Result<Void, Error>) -> Void) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.playerAPI?.getPlayerState({ [weak self] (playerState, error) in
            guard let self = self else { return }
            guard error == nil else {
                completion(.failure(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: error?.localizedDescription ?? "")))
                return
            }
            guard let playerState = playerState as? SPTAppRemotePlayerState else {
                completion(.failure(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: "PlayerState is empty")))
                return
            }
            let currentShuffle = playerState.playbackOptions.isShuffling
            appRemote.playerAPI?.setShuffle(!currentShuffle, callback: self.voidCallback(completion))
        })
    }

    func setRepeatMode(
        repeatMode: RepeatModeDto,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.playerAPI?.setRepeatMode(SpotifyDtoMapper.sdkRepeatMode(repeatMode), callback: voidCallback(completion))
    }

    func toggleRepeat(completion: @escaping (Result<Void, Error>) -> Void) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        appRemote.playerAPI?.getPlayerState({ [weak self] (playerState, error) in
            guard let self = self else { return }
            guard error == nil else {
                completion(.failure(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: error?.localizedDescription ?? "")))
                return
            }
            guard let playerState = playerState as? SPTAppRemotePlayerState else {
                completion(.failure(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: "PlayerState is empty")))
                return
            }
            let nextMode: SPTAppRemotePlaybackOptionsRepeatMode
            switch playerState.playbackOptions.repeatMode {
            case .off: nextMode = .context
            case .context: nextMode = .track
            case .track: nextMode = .off
            @unknown default: nextMode = .off
            }
            appRemote.playerAPI?.setRepeatMode(nextMode, callback: self.voidCallback(completion))
        })
    }

    func setPodcastPlaybackSpeed(
        speed: PodcastPlaybackSpeedDto,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        let sdkSpeed = SpotifyDtoMapper.podcastPlaybackSpeed(speed)
        appRemote.playerAPI?.setPodcastPlaybackSpeed(sdkSpeed) { _, error in
            if let error = error {
                completion(
                    .failure(
                        SpotifyErrorMapper.makeError(
                            code: SpotifyErrorCode.setPodcastPlaybackSpeedError,
                            message: error.localizedDescription
                        )
                    )
                )
            } else {
                completion(.success(()))
            }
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
