import Flutter
import SpotifyiOS

/// Concrete `SPTAppRemotePodcastPlaybackSpeed` wrapper holding a validated
/// podcast speed multiplier (e.g. `0.5`, `1.0`, `1.5`, `2.0`, `3.0`).
final class SpotifyPodcastPlaybackSpeed: NSObject, SPTAppRemotePodcastPlaybackSpeed {
    let value: NSNumber

    init(multiplier: Double) {
        self.value = NSNumber(value: multiplier)
        super.init()
    }
}

/// Maps Dart `PodcastPlaybackSpeed` percentage values (`50`..`300`) into
/// `SpotifyPodcastPlaybackSpeed` multipliers (`0.5`..`3.0`).
enum PodcastPlaybackSpeedMapper {
    static let supportedMultipliers: [Int: Double] = [
        50: 0.5,
        80: 0.8,
        100: 1.0,
        120: 1.2,
        150: 1.5,
        200: 2.0,
        300: 3.0,
    ]

    static func resolve(from rawValue: Any?) -> SpotifyPodcastPlaybackSpeed? {
        guard let rawValue = rawValue else { return nil }
        let intValue: Int?
        if let value = rawValue as? Int {
            intValue = value
        } else if let number = rawValue as? NSNumber {
            // Reject booleans bridged as NSNumber
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                return nil
            }
            let doubleValue = number.doubleValue
            if doubleValue.rounded() == doubleValue {
                intValue = Int(doubleValue)
            } else {
                intValue = nil
            }
        } else {
            intValue = nil
        }

        guard let percentage = intValue,
              let multiplier = supportedMultipliers[percentage] else {
            return nil
        }
        return SpotifyPodcastPlaybackSpeed(multiplier: multiplier)
    }
}

class PlayerHandler: NSObject {
    private unowned let remoteManager: RemoteManager

    init(remoteManager: RemoteManager) {
        self.remoteManager = remoteManager
        super.init()
    }

    private var defaultPlayCallback: (_ result: @escaping FlutterResult) -> SPTAppRemoteCallback {
        return { result in
            return { _, error in
                if let error = error {
                    result(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: error.localizedDescription))
                } else {
                    result(true)
                }
            }
        }
    }

    public func getPlayerState(result: @escaping FlutterResult) {
        guard let appRemote = remoteManager.appRemote else {
            result(SpotifyErrorMapper.notConnectedError())
            return
        }
        appRemote.playerAPI?.getPlayerState({ (playerState, error) in
            guard error == nil else {
                result(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: error?.localizedDescription ?? ""))
                return
            }
            guard let playerState = playerState as? SPTAppRemotePlayerState else {
                result(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: "PlayerState is empty"))
                return
            }
            result(State.playerStateDictionary(playerState).json)
        })
    }

    public func play(call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let appRemote = remoteManager.appRemote else {
            result(SpotifyErrorMapper.notConnectedError())
            return
        }
        guard let swiftArguments = call.arguments as? [String: Any],
              let uri = swiftArguments[SpotifySdkConstants.paramSpotifyUri] as? String else {
            result(SpotifyErrorMapper.argumentError("No URI was specified"))
            return
        }
        let asRadio: Bool = (swiftArguments[SpotifySdkConstants.paramAsRadio] as? Bool) ?? false
        appRemote.playerAPI?.play(uri, asRadio: asRadio, callback: defaultPlayCallback(result))
    }

    public func pause(result: @escaping FlutterResult) {
        guard let appRemote = remoteManager.appRemote else {
            result(SpotifyErrorMapper.notConnectedError())
            return
        }
        appRemote.playerAPI?.pause(defaultPlayCallback(result))
    }

    public func resume(result: @escaping FlutterResult) {
        guard let appRemote = remoteManager.appRemote else {
            result(SpotifyErrorMapper.notConnectedError())
            return
        }
        appRemote.playerAPI?.resume(defaultPlayCallback(result))
    }

    public func queueTrack(call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let appRemote = remoteManager.appRemote else {
            result(SpotifyErrorMapper.notConnectedError())
            return
        }
        guard let swiftArguments = call.arguments as? [String: Any],
              let uri = swiftArguments[SpotifySdkConstants.paramSpotifyUri] as? String else {
            result(SpotifyErrorMapper.argumentError("No URI was specified"))
            return
        }
        appRemote.playerAPI?.enqueueTrackUri(uri, callback: defaultPlayCallback(result))
    }

    public func skipNext(result: @escaping FlutterResult) {
        guard let appRemote = remoteManager.appRemote else {
            result(SpotifyErrorMapper.notConnectedError())
            return
        }
        appRemote.playerAPI?.skip(toNext: defaultPlayCallback(result))
    }

    public func skipPrevious(result: @escaping FlutterResult) {
        guard let appRemote = remoteManager.appRemote else {
            result(SpotifyErrorMapper.notConnectedError())
            return
        }
        appRemote.playerAPI?.skip(toPrevious: { (_, error) in
            if let error = error {
                result(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: error.localizedDescription))
                return
            }
            result(true)
        })
    }

    public func skipToIndex(call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let appRemote = remoteManager.appRemote else {
            result(SpotifyErrorMapper.notConnectedError())
            return
        }
        guard let swiftArguments = call.arguments as? [String: Any],
              let uri = swiftArguments[SpotifySdkConstants.paramSpotifyUri] as? String else {
            result(SpotifyErrorMapper.argumentError("No URI was specified"))
            return
        }
        let index = (swiftArguments[SpotifySdkConstants.paramTrackIndex] as? Int) ?? 0

        appRemote.contentAPI?.fetchContentItem(forURI: uri, callback: { (contentItemResult, error) in
            guard error == nil else {
                result(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: error?.localizedDescription ?? ""))
                return
            }
            guard let contentItem = contentItemResult as? SPTAppRemoteContentItem else {
                result(SpotifyErrorMapper.argumentError("No URI was specified"))
                return
            }
            appRemote.playerAPI?.play(contentItem, skipToTrackIndex: index, callback: self.defaultPlayCallback(result))
        })
    }

    public func seekTo(call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let appRemote = remoteManager.appRemote else {
            result(SpotifyErrorMapper.notConnectedError())
            return
        }
        guard let swiftArguments = call.arguments as? [String: Any],
              let position = swiftArguments[SpotifySdkConstants.paramPositionedMilliseconds] as? Int else {
            result(SpotifyErrorMapper.argumentError("No position was specified"))
            return
        }
        appRemote.playerAPI?.seek(toPosition: position, callback: defaultPlayCallback(result))
    }

    public func seekToRelativePosition(call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let appRemote = remoteManager.appRemote else {
            result(SpotifyErrorMapper.notConnectedError())
            return
        }
        guard let swiftArguments = call.arguments as? [String: Any],
              let relativeMilliseconds = swiftArguments[SpotifySdkConstants.paramRelativeMilliseconds] as? Int else {
            result(SpotifyErrorMapper.argumentError("No relative position was specified"))
            return
        }
        appRemote.playerAPI?.getPlayerState({ (playerState, error) in
            guard error == nil else {
                result(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: error?.localizedDescription ?? ""))
                return
            }
            guard let playerState = playerState as? SPTAppRemotePlayerState else {
                result(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: "PlayerState is empty"))
                return
            }
            let targetPos = max(0, playerState.playbackPosition + relativeMilliseconds)
            appRemote.playerAPI?.seek(toPosition: targetPos, callback: self.defaultPlayCallback(result))
        })
    }

    public func getCrossfadeState(result: @escaping FlutterResult) {
        guard let appRemote = remoteManager.appRemote else {
            result(SpotifyErrorMapper.notConnectedError())
            return
        }
        appRemote.playerAPI?.getCrossfadeState({ (crossfadeState, error) in
            guard error == nil else {
                result(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: error?.localizedDescription ?? ""))
                return
            }
            guard let crossfadeState = crossfadeState as? SPTAppRemoteCrossfadeState else {
                result(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: "PlayerState is empty"))
                return
            }
            result(State.crossfadeStateDictionary(crossfadeState).json)
        })
    }

    public func setShuffle(call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let appRemote = remoteManager.appRemote else {
            result(SpotifyErrorMapper.notConnectedError())
            return
        }
        guard let swiftArguments = call.arguments as? [String: Any],
              let shuffle = swiftArguments[SpotifySdkConstants.paramShuffle] as? Bool else {
            result(SpotifyErrorMapper.argumentError("No ShuffleMode was specified"))
            return
        }
        appRemote.playerAPI?.setShuffle(shuffle, callback: defaultPlayCallback(result))
    }

    public func toggleShuffle(result: @escaping FlutterResult) {
        guard let appRemote = remoteManager.appRemote else {
            result(SpotifyErrorMapper.notConnectedError())
            return
        }
        appRemote.playerAPI?.getPlayerState({ (playerState, error) in
            guard error == nil else {
                result(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: error?.localizedDescription ?? ""))
                return
            }
            guard let playerState = playerState as? SPTAppRemotePlayerState else {
                result(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: "PlayerState is empty"))
                return
            }
            let currentShuffle = playerState.playbackOptions.isShuffling
            appRemote.playerAPI?.setShuffle(!currentShuffle, callback: self.defaultPlayCallback(result))
        })
    }

    public func setRepeatMode(call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let appRemote = remoteManager.appRemote else {
            result(SpotifyErrorMapper.notConnectedError())
            return
        }
        guard let swiftArguments = call.arguments as? [String: Any],
              let repeatModeIndex = swiftArguments[SpotifySdkConstants.paramRepeatMode] as? UInt,
              let repeatMode = SPTAppRemotePlaybackOptionsRepeatMode(rawValue: repeatModeIndex) else {
            result(SpotifyErrorMapper.argumentError("No RepeatMode was specified"))
            return
        }
        appRemote.playerAPI?.setRepeatMode(repeatMode, callback: defaultPlayCallback(result))
    }

    public func toggleRepeat(result: @escaping FlutterResult) {
        guard let appRemote = remoteManager.appRemote else {
            result(SpotifyErrorMapper.notConnectedError())
            return
        }
        appRemote.playerAPI?.getPlayerState({ (playerState, error) in
            guard error == nil else {
                result(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: error?.localizedDescription ?? ""))
                return
            }
            guard let playerState = playerState as? SPTAppRemotePlayerState else {
                result(SpotifyErrorMapper.makeError(code: "PlayerAPI Error", message: "PlayerState is empty"))
                return
            }
            let nextMode: SPTAppRemotePlaybackOptionsRepeatMode
            switch playerState.playbackOptions.repeatMode {
            case .off: nextMode = .context
            case .context: nextMode = .track
            case .track: nextMode = .off
            @unknown default: nextMode = .off
            }
            appRemote.playerAPI?.setRepeatMode(nextMode, callback: self.defaultPlayCallback(result))
        })
    }

    public func setPodcastPlaybackSpeed(call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let swiftArguments = call.arguments as? [String: Any],
              let rawSpeed = swiftArguments[SpotifySdkConstants.paramPodcastPlaybackSpeed] else {
            result(
                SpotifyErrorMapper.makeError(
                    code: SpotifyErrorCode.setPodcastPlaybackSpeedError,
                    message: "podcastPlaybackSpeed is not set"
                )
            )
            return
        }
        guard let speed = PodcastPlaybackSpeedMapper.resolve(from: rawSpeed) else {
            result(
                SpotifyErrorMapper.makeError(
                    code: SpotifyErrorCode.setPodcastPlaybackSpeedError,
                    message: "podcastPlaybackSpeed value is invalid"
                )
            )
            return
        }
        guard let appRemote = remoteManager.appRemote else {
            result(SpotifyErrorMapper.notConnectedError())
            return
        }
        appRemote.playerAPI?.setPodcastPlaybackSpeed(speed) { _, error in
            if let error = error {
                result(
                    SpotifyErrorMapper.makeError(
                        code: SpotifyErrorCode.setPodcastPlaybackSpeedError,
                        message: error.localizedDescription
                    )
                )
            } else {
                result(true)
            }
        }
    }

    public func switchToLocalDevice(result: @escaping FlutterResult) {
        result(FlutterMethodNotImplemented)
    }
}
