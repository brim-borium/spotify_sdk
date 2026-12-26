import Flutter
import UIKit

/// Thin Pigeon `@HostApi`, `UIApplicationDelegate`, and `UIWindowSceneDelegate`
/// adapter delegating session lifecycle, OAuth, and incoming URL/Scene routing
/// to an injected `SpotifySessionCoordinator`.
public class SpotifySdkPlugin: NSObject, FlutterPlugin, SpotifyHostApi {
    private let coordinator: SpotifySessionCoordinator
    private let playerHandler: PlayerHandler
    private let libraryHandler: LibraryHandler
    private let imageHandler: ImageHandler
    private let contentHandler: ContentHandler

    public convenience override init() {
        self.init(coordinator: SpotifySessionCoordinator())
    }

    init(coordinator: SpotifySessionCoordinator) {
        self.coordinator = coordinator
        self.playerHandler = PlayerHandler(remoteManager: coordinator.remoteManager)
        self.libraryHandler = LibraryHandler(remoteManager: coordinator.remoteManager)
        self.imageHandler = ImageHandler(remoteManager: coordinator.remoteManager)
        self.contentHandler = ContentHandler(remoteManager: coordinator.remoteManager)
        super.init()
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = SpotifySdkPlugin()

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
        coordinator.remoteManager.connect(request: request, completion: completion)
    }

    func authorizePkce(
        request: PkceAuthRequestDto,
        completion: @escaping (Result<PkceAuthResultDto, Error>) -> Void
    ) {
        coordinator.oauthHandler.authorizePkce(request: request, completion: completion)
    }

    func getSwapToken(
        request: SwapTokenRequestDto,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        coordinator.oauthHandler.getSwapToken(request: request, completion: completion)
    }

    func isSpotifyInstalled() throws -> Bool {
        return coordinator.remoteManager.isSpotifyInstalled()
    }

    func disconnect(completion: @escaping (Result<Bool, Error>) -> Void) {
        coordinator.remoteManager.disconnect(completion: completion)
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
        return coordinator.remoteManager.playerContextHandler.listen(sink: sink)
    }

    func subscribePlayerState(
        sink: SpotifySdkApiPigeonEventSink<PlayerStateDto>
    ) -> (() -> Void)? {
        return coordinator.remoteManager.playerStateHandler.listen(sink: sink)
    }

    func subscribeConnectionStatus(
        sink: SpotifySdkApiPigeonEventSink<ConnectionStatusDto>
    ) -> (() -> Void)? {
        return coordinator.remoteManager.listenConnectionStatus(sink: sink)
    }

    func subscribeCapabilities(
        sink: SpotifySdkApiPigeonEventSink<CapabilitiesDto>
    ) -> (() -> Void)? {
        return coordinator.remoteManager.capabilitiesHandler.listen(sink: sink)
    }

    func subscribeUserStatus(
        sink: SpotifySdkApiPigeonEventSink<UserStatusDto>
    ) -> (() -> Void)? {
        return coordinator.remoteManager.userStatusHandler.listen(sink: sink)
    }

    // MARK: - UIApplicationDelegate (URL & Universal Link Callbacks)

    public func application(
        _ application: UIApplication,
        open url: URL,
        options: [UIApplication.OpenURLOptionsKey: Any] = [:]
    ) -> Bool {
        return coordinator.handleIncomingURL(url, application: application, options: options)
    }

    public func application(
        _ application: UIApplication,
        continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([Any]) -> Void
    ) -> Bool {
        return coordinator.handleIncomingUserActivity(userActivity, application: application)
    }
}

@available(iOS 13.0, *)
extension SpotifySdkPlugin: UIWindowSceneDelegate {
    public func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        coordinator.handleOpenURLContexts(URLContexts, application: UIApplication.shared)
    }

    public func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
        coordinator.handleIncomingUserActivity(userActivity, application: UIApplication.shared)
    }
}
