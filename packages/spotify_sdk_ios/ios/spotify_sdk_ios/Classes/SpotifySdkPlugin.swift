import Flutter
import SpotifyiOS

public class SpotifySdkPlugin: NSObject, FlutterPlugin, SpotifyHostApi {
    private static var instance = SpotifySdkPlugin()

    private let remoteManager = RemoteManager.shared
    private lazy var authHandler = AuthHandler(remoteManager: remoteManager)
    private lazy var playerHandler = PlayerHandler(remoteManager: remoteManager)
    private lazy var libraryHandler = LibraryHandler(remoteManager: remoteManager)
    private lazy var imageHandler = ImageHandler(remoteManager: remoteManager)
    private lazy var contentHandler = ContentHandler(remoteManager: remoteManager)

    public static func register(with registrar: FlutterPluginRegistrar) {
        guard !instance.remoteManager.isRegistered else {
            return
        }
        instance.remoteManager.isRegistered = true

        SpotifyHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: instance)

        registrar.addApplicationDelegate(instance)

        if #available(iOS 13.0, *) {
            let selector = NSSelectorFromString("addSceneDelegate:")
            if (registrar as AnyObject).responds(to: selector) {
                _ = (registrar as AnyObject).perform(selector, with: instance)
            }
        }
    }

    // MARK: - SpotifyHostApi (Auth & Session)

    func connectToSpotifyRemote(
        request: ConnectRequestDto,
        completion: @escaping (Result<Bool, Error>) -> Void
    ) {
        authHandler.connectToSpotify(request: request, completion: completion)
    }

    func authorizePkce(
        request: PkceAuthRequestDto,
        completion: @escaping (Result<PkceAuthResultDto, Error>) -> Void
    ) {
        authHandler.authorizePkce(request: request, completion: completion)
    }

    func getSwapToken(
        request: SwapTokenRequestDto,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        authHandler.getSwapToken(request: request, completion: completion)
    }

    func isSpotifyInstalled() throws -> Bool {
        return authHandler.isSpotifyInstalled()
    }

    func disconnect(completion: @escaping (Result<Bool, Error>) -> Void) {
        authHandler.disconnect(completion: completion)
    }

    // MARK: - SpotifyHostApi (Playback & Controls)

    func getCrossFadeState(completion: @escaping (Result<CrossfadeStateDto?, Error>) -> Void) {
        playerHandler.getCrossfadeState(completion: completion)
    }

    func getPlayerState(completion: @escaping (Result<PlayerStateDto?, Error>) -> Void) {
        playerHandler.getPlayerState(completion: completion)
    }

    func queue(spotifyUri: String, completion: @escaping (Result<Void, Error>) -> Void) {
        playerHandler.queueTrack(spotifyUri: spotifyUri, completion: completion)
    }

    func play(
        spotifyUri: String,
        asRadio: Bool,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        playerHandler.play(spotifyUri: spotifyUri, asRadio: asRadio, completion: completion)
    }

    func pause(completion: @escaping (Result<Void, Error>) -> Void) {
        playerHandler.pause(completion: completion)
    }

    func resume(completion: @escaping (Result<Void, Error>) -> Void) {
        playerHandler.resume(completion: completion)
    }

    func setPodcastPlaybackSpeed(
        speed: PodcastPlaybackSpeedDto,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        playerHandler.setPodcastPlaybackSpeed(speed: speed, completion: completion)
    }

    func skipNext(completion: @escaping (Result<Void, Error>) -> Void) {
        playerHandler.skipNext(completion: completion)
    }

    func skipPrevious(completion: @escaping (Result<Void, Error>) -> Void) {
        playerHandler.skipPrevious(completion: completion)
    }

    func skipToIndex(
        spotifyUri: String,
        trackIndex: Int64,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        playerHandler.skipToIndex(spotifyUri: spotifyUri, trackIndex: trackIndex, completion: completion)
    }

    func seekTo(
        positionedMilliseconds: Int64,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        playerHandler.seekTo(positionedMilliseconds: positionedMilliseconds, completion: completion)
    }

    func seekToRelativePosition(
        relativeMilliseconds: Int64,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        playerHandler.seekToRelativePosition(relativeMilliseconds: relativeMilliseconds, completion: completion)
    }

    func switchToLocalDevice(completion: @escaping (Result<Void, Error>) -> Void) {
        playerHandler.switchToLocalDevice(completion: completion)
    }

    func toggleShuffle(completion: @escaping (Result<Void, Error>) -> Void) {
        playerHandler.toggleShuffle(completion: completion)
    }

    func toggleRepeat(completion: @escaping (Result<Void, Error>) -> Void) {
        playerHandler.toggleRepeat(completion: completion)
    }

    func setShuffle(shuffle: Bool, completion: @escaping (Result<Void, Error>) -> Void) {
        playerHandler.setShuffle(shuffle: shuffle, completion: completion)
    }

    func setRepeatMode(
        repeatMode: RepeatModeDto,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        playerHandler.setRepeatMode(repeatMode: repeatMode, completion: completion)
    }

    // MARK: - SpotifyHostApi (Library & Cover Art)

    func addToLibrary(spotifyUri: String, completion: @escaping (Result<Void, Error>) -> Void) {
        libraryHandler.addToLibrary(spotifyUri: spotifyUri, completion: completion)
    }

    func removeFromLibrary(spotifyUri: String, completion: @escaping (Result<Void, Error>) -> Void) {
        libraryHandler.removeFromLibrary(spotifyUri: spotifyUri, completion: completion)
    }

    func getCapabilities(completion: @escaping (Result<CapabilitiesDto?, Error>) -> Void) {
        libraryHandler.getCapabilities(completion: completion)
    }

    func getLibraryState(
        spotifyUri: String,
        completion: @escaping (Result<LibraryStateDto?, Error>) -> Void
    ) {
        libraryHandler.getLibraryState(spotifyUri: spotifyUri, completion: completion)
    }

    func getImage(
        imageUri: String,
        dimension: ImageDimensionDto,
        completion: @escaping (Result<FlutterStandardTypedData?, Error>) -> Void
    ) {
        imageHandler.getImage(imageUri: imageUri, dimension: dimension, completion: completion)
    }

    // MARK: - SpotifyHostApi (Content API)

    func getRecommendedContentItems(
        contentType: ContentTypeDto,
        completion: @escaping (Result<[ContentItemDto], Error>) -> Void
    ) {
        contentHandler.getRecommendedContentItems(contentType: contentType, completion: completion)
    }

    func getChildrenOfContentItem(
        item: ContentItemDto,
        limit: Int64,
        offset: Int64,
        completion: @escaping (Result<[ContentItemDto], Error>) -> Void
    ) {
        contentHandler.getChildrenOfContentItem(
            item: item,
            limit: limit,
            offset: offset,
            completion: completion
        )
    }

    func playContentItem(
        item: ContentItemDto,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        contentHandler.playContentItem(item: item, completion: completion)
    }

    // MARK: - SpotifyHostApi (Event Streams)

    func subscribePlayerContext(
        sink: SpotifySdkApiPigeonEventSink<PlayerContextDto>
    ) -> (() -> Void)? {
        return remoteManager.playerContextHandler.listen(sink: sink)
    }

    func subscribePlayerState(
        sink: SpotifySdkApiPigeonEventSink<PlayerStateDto>
    ) -> (() -> Void)? {
        return remoteManager.playerStateHandler.listen(sink: sink)
    }

    func subscribeConnectionStatus(
        sink: SpotifySdkApiPigeonEventSink<ConnectionStatusDto>
    ) -> (() -> Void)? {
        return remoteManager.connectionStatusHandler.listen(sink: sink)
    }

    func subscribeCapabilities(
        sink: SpotifySdkApiPigeonEventSink<CapabilitiesDto>
    ) -> (() -> Void)? {
        return remoteManager.capabilitiesHandler.listen(sink: sink)
    }

    func subscribeUserStatus(
        sink: SpotifySdkApiPigeonEventSink<UserStatusDto>
    ) -> (() -> Void)? {
        return remoteManager.userStatusHandler.listen(sink: sink)
    }

    // MARK: - URL & Universal Link Callbacks

    public func application(
        _ application: UIApplication,
        open url: URL,
        options: [UIApplication.OpenURLOptionsKey: Any] = [:]
    ) -> Bool {
        return handleIncomingURL(url, application: application, options: options)
    }

    public func application(
        _ application: UIApplication,
        continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([Any]) -> Void
    ) -> Bool {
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
            remoteManager.connectionStatusHandler.completePendingResults(
                with: SpotifyErrorMapper.makeError(
                    code: SpotifyErrorCode.errorConnection,
                    message: "AppRemote is null"
                )
            )
            return
        }

        guard let token = appRemote.authorizationParameters(from: url)?[SPTAppRemoteAccessTokenKey] else {
            let errorDescription = appRemote.authorizationParameters(from: url)?[SPTAppRemoteErrorDescriptionKey] ?? "Failed to retrieve access token"
            remoteManager.connectionStatusHandler.completePendingResults(
                with: SpotifyErrorMapper.makeError(
                    code: SpotifyErrorCode.authenticationTokenError,
                    message: errorDescription
                )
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
