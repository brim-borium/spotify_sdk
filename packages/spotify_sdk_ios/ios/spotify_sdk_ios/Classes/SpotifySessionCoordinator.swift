import UIKit

/// Matches an incoming callback URL against a configured OAuth / App Remote
/// redirect URL by scheme, host (when present), and normalized path (when
/// non-empty, distinguishing Universal Link routes on the same domain).
enum RedirectURLMatcher {
    static func matches(_ url: URL, expected: URL) -> Bool {
        guard url.scheme?.lowercased() == expected.scheme?.lowercased() else {
            return false
        }
        let expectedHost = expected.host?.lowercased() ?? ""
        if !expectedHost.isEmpty && url.host?.lowercased() != expectedHost {
            return false
        }
        let expectedPath = normalizedPath(expected.path)
        if !expectedPath.isEmpty && normalizedPath(url.path) != expectedPath {
            return false
        }
        return true
    }

    private static func normalizedPath(_ path: String) -> String {
        return path
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            .lowercased()
    }
}

/// Value representation of `UIOpenURLContext` enabling direct unit testing of
/// `UIWindowSceneDelegate` URL-context routing without unavailable UIKit initializers.
struct IncomingURLContext {
    let url: URL
    let sourceApplication: String?
    let annotation: Any?
    let openInPlace: Bool

    @available(iOS 13.0, *)
    init(_ context: UIOpenURLContext) {
        self.url = context.url
        self.sourceApplication = context.options.sourceApplication
        self.annotation = context.options.annotation
        self.openInPlace = context.options.openInPlace
    }

    init(
        url: URL,
        sourceApplication: String? = nil,
        annotation: Any? = nil,
        openInPlace: Bool = false
    ) {
        self.url = url
        self.sourceApplication = sourceApplication
        self.annotation = annotation
        self.openInPlace = openInPlace
    }
}

/// Injectable coordinator routing iOS `UIApplicationDelegate` and
/// `UIWindowSceneDelegate` incoming URLs and Universal Links, session commands,
/// OAuth flows, and event streams across `OAuthHandler` and `RemoteManager`
/// without global singletons.
final class SpotifySessionCoordinator {
    let remoteManager: RemoteManager
    let oauthHandler: OAuthHandler

    init(
        remoteManager: RemoteManager = RemoteManager(),
        oauthHandler: OAuthHandler = OAuthHandler()
    ) {
        self.remoteManager = remoteManager
        self.oauthHandler = oauthHandler
    }

    // MARK: - Session & OAuth Facade

    func connectToSpotifyRemote(
        request: ConnectRequestDto,
        completion: @escaping (Result<Bool, Error>) -> Void
    ) {
        remoteManager.connect(request: request, completion: completion)
    }

    func authorizePkce(
        request: PkceAuthRequestDto,
        completion: @escaping (Result<PkceAuthResultDto, Error>) -> Void
    ) {
        oauthHandler.authorizePkce(request: request, completion: completion)
    }

    func getSwapToken(
        request: SwapTokenRequestDto,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        oauthHandler.getSwapToken(request: request, completion: completion)
    }

    func isSpotifyInstalled() -> Bool {
        return remoteManager.isSpotifyInstalled()
    }

    func disconnect(completion: @escaping (Result<Bool, Error>) -> Void) {
        remoteManager.disconnect(completion: completion)
    }

    // MARK: - Event Streams

    func subscribePlayerContext(
        sink: SpotifySdkApiPigeonEventSink<PlayerContextDto>
    ) -> () -> Void {
        return remoteManager.listenPlayerContext(sink: sink)
    }

    func subscribePlayerState(
        sink: SpotifySdkApiPigeonEventSink<PlayerStateDto>
    ) -> () -> Void {
        return remoteManager.listenPlayerState(sink: sink)
    }

    func subscribeConnectionStatus(
        sink: SpotifySdkApiPigeonEventSink<ConnectionStatusDto>
    ) -> () -> Void {
        return remoteManager.listenConnectionStatus(sink: sink)
    }

    func subscribeCapabilities(
        sink: SpotifySdkApiPigeonEventSink<CapabilitiesDto>
    ) -> () -> Void {
        return remoteManager.listenCapabilities(sink: sink)
    }

    func subscribeUserStatus(
        sink: SpotifySdkApiPigeonEventSink<UserStatusDto>
    ) -> () -> Void {
        return remoteManager.listenUserStatus(sink: sink)
    }

    // MARK: - URL & Scene Routing

    /// Routes an incoming custom-scheme or redirect URL to a pending OAuth
    /// swap-token flow first, falling back to App Remote access-token handling.
    @discardableResult
    func handleIncomingURL(
        _ url: URL,
        application: UIApplication = UIApplication.shared,
        options: [UIApplication.OpenURLOptionsKey: Any] = [:]
    ) -> Bool {
        if oauthHandler.handleIncomingURL(url, application: application, options: options) {
            return true
        }
        return remoteManager.handleIncomingURL(url)
    }

    /// Routes an incoming `NSUserActivity` (Universal Link) to a pending OAuth
    /// swap-token flow first, falling back to App Remote access-token handling
    /// for web-browsing activities.
    @discardableResult
    func handleIncomingUserActivity(
        _ userActivity: NSUserActivity,
        application: UIApplication = UIApplication.shared
    ) -> Bool {
        if oauthHandler.handleIncomingUserActivity(userActivity, application: application) {
            return true
        }
        guard userActivity.activityType == NSUserActivityTypeBrowsingWeb,
              let url = userActivity.webpageURL else {
            return false
        }
        return remoteManager.handleIncomingURL(url)
    }

    /// Routes `UIWindowSceneDelegate.scene(_:openURLContexts:)` URL contexts
    /// into `handleIncomingURL`.
    @available(iOS 13.0, *)
    @discardableResult
    func handleOpenURLContexts(
        _ urlContexts: Set<UIOpenURLContext>,
        application: UIApplication = UIApplication.shared
    ) -> Bool {
        return handleOpenURLContexts(
            urlContexts.map(IncomingURLContext.init),
            application: application
        )
    }

    /// Routes normalized scene URL contexts into `handleIncomingURL`, stopping
    /// at the first context claimed by an active OAuth or App Remote flow.
    @discardableResult
    func handleOpenURLContexts(
        _ urlContexts: [IncomingURLContext],
        application: UIApplication = UIApplication.shared
    ) -> Bool {
        for context in urlContexts {
            var options: [UIApplication.OpenURLOptionsKey: Any] = [:]
            if let sourceApp = context.sourceApplication {
                options[.sourceApplication] = sourceApp
            }
            if let annotation = context.annotation {
                options[.annotation] = annotation
            }
            options[.openInPlace] = context.openInPlace
            if handleIncomingURL(context.url, application: application, options: options) {
                return true
            }
        }
        return false
    }
}
