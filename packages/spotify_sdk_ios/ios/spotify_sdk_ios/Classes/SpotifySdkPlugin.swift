import Flutter
import SpotifyiOS

public class SpotifySdkPlugin: NSObject, FlutterPlugin {
    private static var instance = SpotifySdkPlugin()

    private let remoteManager = RemoteManager.shared
    private lazy var authHandler = AuthHandler(remoteManager: remoteManager)
    private lazy var playerHandler = PlayerHandler(remoteManager: remoteManager)
    private lazy var libraryHandler = LibraryHandler(remoteManager: remoteManager)
    private lazy var imageHandler = ImageHandler(remoteManager: remoteManager)

    public static func register(with registrar: FlutterPluginRegistrar) {
        guard RemoteManager.playerStateChannel == nil else {
            return
        }
        let spotifySDKChannel = FlutterMethodChannel(name: SpotifySdkConstants.channelSpotifySdk, binaryMessenger: registrar.messenger())
        let connectionStatusChannel = FlutterEventChannel(name: SpotifySdkConstants.channelConnectionStatus, binaryMessenger: registrar.messenger())
        RemoteManager.connectionStatusChannel = connectionStatusChannel
        RemoteManager.playerStateChannel = FlutterEventChannel(name: SpotifySdkConstants.channelPlayerState, binaryMessenger: registrar.messenger())
        RemoteManager.playerContextChannel = FlutterEventChannel(name: SpotifySdkConstants.channelPlayerContext, binaryMessenger: registrar.messenger())
        RemoteManager.capabilitiesChannel = FlutterEventChannel(name: SpotifySdkConstants.channelCapabilities, binaryMessenger: registrar.messenger())
        RemoteManager.userStatusChannel = FlutterEventChannel(name: SpotifySdkConstants.channelUserStatus, binaryMessenger: registrar.messenger())

        registrar.addApplicationDelegate(instance)

        if #available(iOS 13.0, *) {
            let selector = NSSelectorFromString("addSceneDelegate:")
            if (registrar as AnyObject).responds(to: selector) {
                (registrar as AnyObject).perform(selector, with: instance)
            }
        }
        registrar.addMethodCallDelegate(instance, channel: spotifySDKChannel)

        instance.remoteManager.connectionStatusHandler = ConnectionStatusHandler()
        connectionStatusChannel.setStreamHandler(instance.remoteManager.connectionStatusHandler)

        instance.remoteManager.playerStateHandler = PlayerStateHandler(playerDelegate: instance.remoteManager.playerDelegate)
        RemoteManager.playerStateChannel?.setStreamHandler(instance.remoteManager.playerStateHandler)

        instance.remoteManager.playerContextHandler = PlayerContextHandler(playerDelegate: instance.remoteManager.playerDelegate)
        RemoteManager.playerContextChannel?.setStreamHandler(instance.remoteManager.playerContextHandler)

        instance.remoteManager.capabilitiesHandler = CapabilitiesHandler()
        RemoteManager.capabilitiesChannel?.setStreamHandler(instance.remoteManager.capabilitiesHandler)

        instance.remoteManager.userStatusHandler = UserStatusHandler()
        RemoteManager.userStatusChannel?.setStreamHandler(instance.remoteManager.userStatusHandler)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        // Auth & Session
        case SpotifySdkConstants.methodConnectToSpotify:
            authHandler.connectToSpotify(call: call, result: result)
        case SpotifySdkConstants.methodGetAccessToken:
            authHandler.getAccessToken(call: call, result: result)
        case SpotifySdkConstants.methodGetSwapToken:
            authHandler.getSwapToken(call: call, result: result)
        case SpotifySdkConstants.methodIsSpotifyInstalled:
            authHandler.isSpotifyInstalled(result: result)
        case SpotifySdkConstants.methodDisconnectFromSpotify:
            authHandler.disconnect(result: result)

        // Playback & Controls
        case SpotifySdkConstants.methodGetPlayerState:
            playerHandler.getPlayerState(result: result)
        case SpotifySdkConstants.methodPlay:
            playerHandler.play(call: call, result: result)
        case SpotifySdkConstants.methodPause:
            playerHandler.pause(result: result)
        case SpotifySdkConstants.methodResume:
            playerHandler.resume(result: result)
        case SpotifySdkConstants.methodQueueTrack:
            playerHandler.queueTrack(call: call, result: result)
        case SpotifySdkConstants.methodSkipNext:
            playerHandler.skipNext(result: result)
        case SpotifySdkConstants.methodSkipPrevious:
            playerHandler.skipPrevious(result: result)
        case SpotifySdkConstants.methodSkipToIndex:
            playerHandler.skipToIndex(call: call, result: result)
        case SpotifySdkConstants.methodSeekTo:
            playerHandler.seekTo(call: call, result: result)
        case SpotifySdkConstants.methodSeekToRelativePosition:
            playerHandler.seekToRelativePosition(call: call, result: result)
        case SpotifySdkConstants.methodSetPodcastPlaybackSpeed:
            playerHandler.setPodcastPlaybackSpeed(call: call, result: result)
        case SpotifySdkConstants.methodGetCrossfadeState:
            playerHandler.getCrossfadeState(result: result)
        case SpotifySdkConstants.methodSetShuffle:
            playerHandler.setShuffle(call: call, result: result)
        case SpotifySdkConstants.methodToggleShuffle:
            playerHandler.toggleShuffle(result: result)
        case SpotifySdkConstants.methodSetRepeatMode:
            playerHandler.setRepeatMode(call: call, result: result)
        case SpotifySdkConstants.methodToggleRepeat:
            playerHandler.toggleRepeat(result: result)
        case SpotifySdkConstants.methodSwitchToLocalDevice:
            playerHandler.switchToLocalDevice(result: result)

        // User Library & Capabilities
        case SpotifySdkConstants.methodAddToLibrary:
            libraryHandler.addToLibrary(call: call, result: result)
        case SpotifySdkConstants.methodRemoveFromLibrary:
            libraryHandler.removeFromLibrary(call: call, result: result)
        case SpotifySdkConstants.methodGetCapabilities:
            libraryHandler.getCapabilities(result: result)
        case SpotifySdkConstants.methodGetLibraryState, SpotifySdkConstants.getLibraryState:
            libraryHandler.getLibraryState(call: call, result: result)

        // Cover Art Images
        case SpotifySdkConstants.methodGetImage:
            imageHandler.getImage(call: call, result: result)

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    public func application(_ application: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        return handleIncomingURL(url, application: application, options: options)
    }

    public func application(_ application: UIApplication, continue userActivity: NSUserActivity, restorationHandler: @escaping ([Any]) -> Void) -> Bool {
        return handleIncomingUserActivity(userActivity, application: application)
    }

    @discardableResult
    private func handleIncomingURL(
        _ url: URL,
        application: UIApplication,
        options: [UIApplication.OpenURLOptionsKey: Any]
    ) -> Bool {
        if authHandler.hasPendingSwapToken {
            if let sessionManager = remoteManager.sessionManager,
               sessionManager.application(application, open: url, options: options) {
                return true
            }
            if authHandler.handleSwapTokenCallbackURL(url) {
                return true
            }
        }
        setAccessTokenFromURL(url: url)
        return true
    }

    @discardableResult
    private func handleIncomingUserActivity(
        _ userActivity: NSUserActivity,
        application: UIApplication
    ) -> Bool {
        if authHandler.hasPendingSwapToken {
            if let sessionManager = remoteManager.sessionManager,
               sessionManager.application(
                   application,
                   continue: userActivity,
                   restorationHandler: { _ in }
               ) {
                return true
            }
            if userActivity.activityType == NSUserActivityTypeBrowsingWeb,
               let url = userActivity.webpageURL,
               authHandler.handleSwapTokenCallbackURL(url) {
                return true
            }
        }
        guard userActivity.activityType == NSUserActivityTypeBrowsingWeb,
              let url = userActivity.webpageURL else {
            return false
        }
        setAccessTokenFromURL(url: url)
        return false
    }

    private func setAccessTokenFromURL(url: URL) {
        guard let appRemote = remoteManager.appRemote else {
            remoteManager.connectionStatusHandler?.completePendingResults(
                with: SpotifyErrorMapper.makeError(code: SpotifyErrorCode.errorConnection, message: "AppRemote is null")
            )
            return
        }

        guard let token = appRemote.authorizationParameters(from: url)?[SPTAppRemoteAccessTokenKey] else {
            let errorDescription = appRemote.authorizationParameters(from: url)?[SPTAppRemoteErrorDescriptionKey] ?? "Failed to retrieve access token"
            remoteManager.connectionStatusHandler?.completePendingResults(
                with: SpotifyErrorMapper.makeError(code: SpotifyErrorCode.authenticationTokenError, message: errorDescription)
            )
            return
        }

        appRemote.connectionParameters.accessToken = token
        appRemote.connect()
    }
}

@available(iOS 13.0, *)
extension SpotifySdkPlugin: UIWindowSceneDelegate {
    public func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let context = URLContexts.first else { return }
        var options: [UIApplication.OpenURLOptionsKey: Any] = [:]
        if let sourceApp = context.options.sourceApplication {
            options[.sourceApplication] = sourceApp
        }
        if let annotation = context.options.annotation {
            options[.annotation] = annotation
        }
        options[.openInPlace] = context.options.openInPlace
        handleIncomingURL(context.url, application: UIApplication.shared, options: options)
    }

    public func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
        handleIncomingUserActivity(userActivity, application: UIApplication.shared)
    }
}
