import UIKit

/// Injectable coordinator routing iOS `UIApplicationDelegate` and
/// `UIWindowSceneDelegate` incoming URLs and Universal Links between
/// `OAuthHandler` (Swap Token flows) and `RemoteManager` (App Remote access
/// token callbacks) without global singletons.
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
        return remoteManager.setAccessTokenFromURL(url)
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
        return remoteManager.setAccessTokenFromURL(url)
    }

    /// Routes `UIWindowSceneDelegate.scene(_:openURLContexts:)` URL contexts
    /// into `handleIncomingURL`.
    @available(iOS 13.0, *)
    @discardableResult
    func handleOpenURLContexts(
        _ urlContexts: Set<UIOpenURLContext>,
        application: UIApplication = UIApplication.shared
    ) -> Bool {
        for context in urlContexts {
            var options: [UIApplication.OpenURLOptionsKey: Any] = [:]
            if let sourceApp = context.options.sourceApplication {
                options[.sourceApplication] = sourceApp
            }
            if let annotation = context.options.annotation {
                options[.annotation] = annotation
            }
            options[.openInPlace] = context.options.openInPlace
            if handleIncomingURL(context.url, application: application, options: options) {
                return true
            }
        }
        return false
    }
}
