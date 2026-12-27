import AuthenticationServices
import Flutter
import SpotifyiOS
import UIKit

struct SwapTokenRequest: Equatable {
    let clientId: String
    let redirectURL: URL
    let tokenSwapURL: URL?
    let rawScope: String
}

enum SwapTokenValidationResult {
    case valid(SwapTokenRequest)
    case invalid(PigeonError)
}

enum PkceCallbackMode: Equatable {
    case customScheme(String)
    case https(host: String, path: String)
}

struct PkceAuthRequest: Equatable {
    let authorizationURL: URL
    let redirectURL: URL
    let callbackMode: PkceCallbackMode
    let prefersEphemeralSession: Bool
}

enum PkceAuthValidationResult {
    case valid(PkceAuthRequest)
    case invalid(PigeonError)
}

/// Focused iOS OAuth handler owning silent PKCE (`ASWebAuthenticationSession`)
/// and backend token-swap (`SPTSessionManager`) flows without reaching into
/// App Remote session or stream handlers.
class OAuthHandler: NSObject, SPTSessionManagerDelegate, ASWebAuthenticationPresentationContextProviding {
    /// Non-routable RFC 2606 placeholder used when callers omit `tokenSwapUrl`.
    ///
    /// `SPTSessionManager` automatically attaches an internal PKCE
    /// `code_challenge` whenever `configuration.tokenSwapURL` is `nil`, which
    /// binds the returned OAuth code to an SDK-private `code_verifier` that a
    /// backend token-swap server cannot supply. Because `getSwapToken` always
    /// intercepts the raw code in
    /// `sessionManager(manager:shouldRequestAccessTokenWith:)` and returns
    /// `false`, `SPTSessionManager` never sends a network request to this URL.
    static let defaultTokenSwapPlaceholderURL = URL(
        string: "https://token-swap.spotify-sdk.invalid"
    )!

    /// Returns `true` when the runtime iOS version supports
    /// `ASWebAuthenticationSession.Callback.https(host:path:)` (iOS 17.4+).
    static var supportsHttpsWebAuthCallback: Bool {
        if #available(iOS 17.4, *) {
            return true
        }
        return false
    }

    typealias WebAuthSessionLauncher = (
        _ request: PkceAuthRequest,
        _ completion: @escaping (URL?, Error?) -> Void
    ) -> (() -> Void)?

    typealias SessionManagerFactory = (
        _ configuration: SPTConfiguration,
        _ delegate: SPTSessionManagerDelegate
    ) -> SPTSessionManager

    private let webAuthSessionLauncher: WebAuthSessionLauncher?
    private let sessionManagerFactory: SessionManagerFactory

    private var sessionManager: SPTSessionManager?
    private var swapTokenCompletion: ((Result<String, Error>) -> Void)?
    private var pendingSwapTokenRedirectURL: URL?

    private var pkceAuthCompletion: ((Result<PkceAuthResultDto, Error>) -> Void)?
    private var activeWebAuthToken: UUID?
    private var activeWebAuthSession: ASWebAuthenticationSession?
    private var activeWebAuthCancel: (() -> Void)?
    private var activePresentationAnchor: UIWindow?

    var hasPendingSwapToken: Bool {
        return swapTokenCompletion != nil
    }

    var hasPendingPkceAuth: Bool {
        return pkceAuthCompletion != nil
    }

    init(
        webAuthSessionLauncher: WebAuthSessionLauncher? = nil,
        sessionManagerFactory: @escaping SessionManagerFactory = { configuration, delegate in
            SPTSessionManager(configuration: configuration, delegate: delegate)
        }
    ) {
        self.webAuthSessionLauncher = webAuthSessionLauncher
        self.sessionManagerFactory = sessionManagerFactory
        super.init()
    }

    deinit {
        resetWebAuthState(cancelActiveSession: true)
    }

    private func resetWebAuthState(cancelActiveSession: Bool = false) {
        let cancel = activeWebAuthCancel
        let session = activeWebAuthSession
        activeWebAuthToken = nil
        activeWebAuthCancel = nil
        activeWebAuthSession = nil
        activePresentationAnchor = nil
        pkceAuthCompletion = nil
        if cancelActiveSession {
            // Keep `session` strongly retained across `cancel()` so closures
            // capturing `[weak session]` still invoke `session?.cancel()`.
            if let cancel = cancel {
                cancel()
            } else {
                session?.cancel()
            }
        }
    }

    private func clearSwapTokenState() {
        swapTokenCompletion = nil
        pendingSwapTokenRedirectURL = nil
        sessionManager?.delegate = nil
        sessionManager = nil
    }

    func setActiveWebAuthSessionForTesting(
        _ session: ASWebAuthenticationSession,
        completion: @escaping (Result<PkceAuthResultDto, Error>) -> Void
    ) {
        activeWebAuthToken = UUID()
        activeWebAuthSession = session
        activeWebAuthCancel = { [weak session] in
            session?.cancel()
        }
        pkceAuthCompletion = completion
    }

    // MARK: - Silent PKCE (ASWebAuthenticationSession)

    /// Initiates silent browser OAuth 2.0 PKCE authentication via
    /// `ASWebAuthenticationSession` without triggering App Remote playback
    /// (`authorizeAndPlayURI`), returning the callback URL to Dart for
    /// `spotify_sdk_auth` state verification and client-side code exchange.
    func authorizePkce(
        request: PkceAuthRequestDto,
        completion: @escaping (Result<PkceAuthResultDto, Error>) -> Void
    ) {
        switch OAuthHandler.validatePkceAuthRequest(request) {
        case .invalid(let error):
            completion(.failure(error))
            return
        case .valid(let validated):
            let startFlow = { [weak self] in
                guard let self = self else {
                    completion(
                        .failure(
                            SpotifyErrorMapper.authenticationError(
                                "Spotify OAuthHandler was released before authentication started"
                            )
                        )
                    )
                    return
                }
                self.startValidatedPkceAuth(validated, completion: completion)
            }

            if Thread.isMainThread {
                startFlow()
            } else {
                DispatchQueue.main.async(execute: startFlow)
            }
        }
    }

    private func startValidatedPkceAuth(
        _ request: PkceAuthRequest,
        completion: @escaping (Result<PkceAuthResultDto, Error>) -> Void
    ) {
        if let existing = pkceAuthCompletion {
            resetWebAuthState(cancelActiveSession: true)
            existing(
                .failure(
                    SpotifyErrorMapper.makeError(
                        code: SpotifyErrorCode.authenticationCancelled,
                        message: "Previous authorizePkce request was superseded by a new request"
                    )
                )
            )
        }

        pkceAuthCompletion = completion
        let token = UUID()
        let handleCompletion: (URL?, Error?) -> Void = { [weak self] callbackURL, error in
            let finish = { [weak self] in
                guard let self = self else { return }
                guard self.activeWebAuthToken == token else { return }
                guard let pending = self.pkceAuthCompletion else {
                    self.resetWebAuthState()
                    return
                }
                self.resetWebAuthState()
                pending(OAuthHandler.mapWebAuthSessionCompletion(callbackURL: callbackURL, error: error))
            }
            if Thread.isMainThread {
                finish()
            } else {
                DispatchQueue.main.async(execute: finish)
            }
        }
        activeWebAuthToken = token

        if let customLauncher = webAuthSessionLauncher {
            if let cancel = customLauncher(request, handleCompletion) {
                if activeWebAuthToken == token {
                    activeWebAuthCancel = cancel
                }
            } else if activeWebAuthToken == token {
                resetWebAuthState()
                completion(
                    .failure(
                        SpotifyErrorMapper.authenticationError(
                            "Failed to start ASWebAuthenticationSession"
                        )
                    )
                )
            }
            return
        }

        guard let anchor = OAuthHandler.activeForegroundWindow() else {
            resetWebAuthState()
            completion(
                .failure(
                    SpotifyErrorMapper.authenticationError(
                        "No active foreground window available to present Spotify authentication"
                    )
                )
            )
            return
        }
        activePresentationAnchor = anchor

        let session: ASWebAuthenticationSession
        if #available(iOS 17.4, *) {
            let callback: ASWebAuthenticationSession.Callback
            switch request.callbackMode {
            case .https(let host, let path):
                callback = .https(host: host, path: path)
            case .customScheme(let scheme):
                callback = .customScheme(scheme)
            }
            session = ASWebAuthenticationSession(
                url: request.authorizationURL,
                callback: callback,
                completionHandler: handleCompletion
            )
        } else {
            switch request.callbackMode {
            case .customScheme(let scheme):
                session = ASWebAuthenticationSession(
                    url: request.authorizationURL,
                    callbackURLScheme: scheme,
                    completionHandler: handleCompletion
                )
            case .https:
                // Already rejected by validatePkceAuthRequest on iOS < 17.4.
                resetWebAuthState()
                completion(
                    .failure(
                        SpotifyErrorMapper.authenticationError(
                            "HTTPS Universal Link callbacks in ASWebAuthenticationSession require iOS 17.4 or newer"
                        )
                    )
                )
                return
            }
        }

        session.presentationContextProvider = self
        session.prefersEphemeralWebBrowserSession = request.prefersEphemeralSession
        activeWebAuthSession = session
        activeWebAuthCancel = { [weak session] in
            session?.cancel()
        }

        if !session.start() {
            if activeWebAuthToken == token {
                resetWebAuthState()
                completion(
                    .failure(
                        SpotifyErrorMapper.authenticationError(
                            "Failed to start ASWebAuthenticationSession"
                        )
                    )
                )
            }
        }
    }

    static func validatePkceAuthRequest(
        _ request: PkceAuthRequestDto,
        supportsHttpsCallback: Bool = OAuthHandler.supportsHttpsWebAuthCallback
    ) -> PkceAuthValidationResult {
        if request.clientId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .invalid(SpotifyErrorMapper.authenticationError("Client ID is not set"))
        }

        let trimmedAuthUrl = request.authorizationUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            !trimmedAuthUrl.isEmpty,
            let authURL = URL(string: trimmedAuthUrl),
            authURL.scheme?.lowercased() == "https",
            let authHost = authURL.host,
            !authHost.isEmpty
        else {
            return .invalid(
                SpotifyErrorMapper.authenticationError(
                    "Authorization URL is not set or has invalid format"
                )
            )
        }

        let trimmedRedirect = request.redirectUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            !trimmedRedirect.isEmpty,
            let redirectURL = URL(string: trimmedRedirect),
            let scheme = redirectURL.scheme,
            !scheme.isEmpty
        else {
            return .invalid(
                SpotifyErrorMapper.authenticationError(
                    "Redirect URL is not set or has invalid format"
                )
            )
        }

        let schemeLower = scheme.lowercased()
        let callbackMode: PkceCallbackMode
        if schemeLower == "https" {
            guard let host = redirectURL.host, !host.isEmpty else {
                return .invalid(
                    SpotifyErrorMapper.authenticationError(
                        "HTTPS redirect URL must include a host"
                    )
                )
            }
            guard supportsHttpsCallback else {
                return .invalid(
                    SpotifyErrorMapper.authenticationError(
                        "HTTPS Universal Link callbacks in ASWebAuthenticationSession require iOS 17.4 or newer. Use a custom URL scheme (e.g. spotify-sdk://auth) on older iOS versions."
                    )
                )
            }
            callbackMode = .https(host: host, path: redirectURL.path)
        } else if schemeLower == "http" {
            return .invalid(
                SpotifyErrorMapper.authenticationError(
                    "ASWebAuthenticationSession does not support insecure http:// redirect URIs on iOS. Use a custom URL scheme or an HTTPS Universal Link."
                )
            )
        } else {
            callbackMode = .customScheme(scheme)
        }

        return .valid(
            PkceAuthRequest(
                authorizationURL: authURL,
                redirectURL: redirectURL,
                callbackMode: callbackMode,
                prefersEphemeralSession: request.prefersEphemeralSession
            )
        )
    }

    static func mapWebAuthSessionCompletion(
        callbackURL: URL?,
        error: Error?
    ) -> Result<PkceAuthResultDto, Error> {
        if let error = error {
            return .failure(SpotifyErrorMapper.sessionManagerError(error))
        }
        guard let callbackURL = callbackURL else {
            return .failure(
                SpotifyErrorMapper.makeError(
                    code: SpotifyErrorCode.authenticationTokenError,
                    message: "Spotify authentication completed without a callback URL"
                )
            )
        }
        return .success(
            PkceAuthResultDto(
                code: nil,
                state: nil,
                callbackUrl: callbackURL.absoluteString
            )
        )
    }

    private static func activeForegroundWindow() -> UIWindow? {
        let windowScenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let preferredScene =
            windowScenes.first(where: { $0.activationState == .foregroundActive }) ??
            windowScenes.first(where: { $0.activationState == .foregroundInactive })
        guard let scene = preferredScene else {
            return nil
        }
        if #available(iOS 15.0, *) {
            return scene.keyWindow ?? scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first
        } else {
            return scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first
        }
    }

    // MARK: - ASWebAuthenticationPresentationContextProviding

    public func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        return activePresentationAnchor ?? OAuthHandler.activeForegroundWindow() ?? ASPresentationAnchor()
    }

    // MARK: - Swap Token (SPTSessionManager)

    /// Initiates OAuth authorization via `SPTSessionManager` and returns the
    /// raw authorization code without triggering App Remote playback.
    func getSwapToken(
        request: SwapTokenRequestDto,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        switch OAuthHandler.validateSwapTokenRequest(request) {
        case .invalid(let error):
            completion(.failure(error))
            return
        case .valid(let validated):
            if let existing = swapTokenCompletion {
                clearSwapTokenState()
                existing(
                    .failure(
                        SpotifyErrorMapper.makeError(
                            code: SpotifyErrorCode.authenticationCancelled,
                            message: "Previous getSwapToken request was superseded by a new request"
                        )
                    )
                )
            }
            swapTokenCompletion = completion
            pendingSwapTokenRedirectURL = validated.redirectURL

            let configuration = OAuthHandler.makeSessionConfiguration(for: validated)
            let manager = sessionManagerFactory(configuration, self)
            sessionManager = manager

            if validated.rawScope.isEmpty {
                manager.initiateSession(
                    with: SPTScope(rawValue: 0),
                    options: .default,
                    campaign: nil
                )
            } else {
                manager.initiateSession(
                    withRawScope: validated.rawScope,
                    options: .default,
                    campaign: nil
                )
            }
        }
    }

    /// Routes an incoming URL to a pending `getSwapToken` flow if one is active.
    func handleIncomingURL(
        _ url: URL,
        application: UIApplication,
        options: [UIApplication.OpenURLOptionsKey: Any]
    ) -> Bool {
        guard hasPendingSwapToken else {
            return false
        }
        if let manager = sessionManager,
           manager.application(application, open: url, options: options) {
            return true
        }
        return handleSwapTokenCallbackURL(url)
    }

    /// Routes an incoming `NSUserActivity` (Universal Link) to a pending
    /// `getSwapToken` flow if one is active.
    func handleIncomingUserActivity(
        _ userActivity: NSUserActivity,
        application: UIApplication
    ) -> Bool {
        guard hasPendingSwapToken else {
            return false
        }
        if let manager = sessionManager,
           manager.application(
               application,
               continue: userActivity,
               restorationHandler: { _ in }
           ) {
            return true
        }
        if userActivity.activityType == NSUserActivityTypeBrowsingWeb,
           let url = userActivity.webpageURL,
           handleSwapTokenCallbackURL(url) {
            return true
        }
        return false
    }

    /// Returns the lowercased set of custom URL schemes declared under
    /// `CFBundleURLTypes` -> `CFBundleURLSchemes` when running inside an iOS
    /// application bundle (`CFBundlePackageType == "APPL"`), or `nil` in test
    /// host bundles where app `Info.plist` entries are absent.
    static func registeredAppURLSchemes(bundle: Bundle = .main) -> Set<String>? {
        guard (bundle.object(forInfoDictionaryKey: "CFBundlePackageType") as? String) == "APPL" else {
            return nil
        }
        guard let urlTypes = bundle.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]] else {
            return []
        }
        var schemes = Set<String>()
        for entry in urlTypes {
            if let list = entry["CFBundleURLSchemes"] as? [String] {
                for item in list {
                    let trimmed = item.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    if !trimmed.isEmpty {
                        schemes.insert(trimmed)
                    }
                }
            }
        }
        return schemes
    }

    /// Validates that a redirect URL used for app-switch callbacks (`SPTAppRemote`
    /// or `SPTSessionManager`) is not an insecure `http://` URL and, for custom
    /// URL schemes, is declared in `Info.plist` when app schemes are inspectable.
    static func validateAppSwitchRedirectURL(
        _ redirectURL: URL,
        rawRedirectURL: String,
        registeredURLSchemes: Set<String>? = OAuthHandler.registeredAppURLSchemes()
    ) -> PigeonError? {
        guard let scheme = redirectURL.scheme, !scheme.isEmpty else {
            return SpotifyErrorMapper.authenticationError(
                "Redirect URL is not set or has invalid format"
            )
        }
        let schemeLower = scheme.lowercased()
        if schemeLower == "http" {
            return SpotifyErrorMapper.authenticationError(
                "iOS does not support insecure http:// redirect URIs ('\(rawRedirectURL)'). Use a custom URL scheme (e.g. spotify-sdk://auth) or an HTTPS Universal Link."
            )
        }
        if schemeLower != "https",
           let registered = registeredURLSchemes,
           !registered.contains(schemeLower) {
            return SpotifyErrorMapper.authenticationError(
                "Custom URL scheme '\(scheme)' for redirect URI '\(rawRedirectURL)' is not declared in Info.plist. Add '\(scheme)' under CFBundleURLTypes -> CFBundleURLSchemes."
            )
        }
        return nil
    }

    /// Builds an `SPTConfiguration` for `getSwapToken`, always assigning a
    /// non-nil `tokenSwapURL` so `SPTSessionManager` issues a standard OAuth
    /// authorization code rather than an SDK-internal PKCE code.
    static func makeSessionConfiguration(for request: SwapTokenRequest) -> SPTConfiguration {
        let configuration = SPTConfiguration(
            clientID: request.clientId,
            redirectURL: request.redirectURL
        )
        configuration.tokenSwapURL =
            request.tokenSwapURL ?? OAuthHandler.defaultTokenSwapPlaceholderURL
        return configuration
    }

    static func validateSwapTokenRequest(
        _ request: SwapTokenRequestDto,
        registeredURLSchemes: Set<String>? = OAuthHandler.registeredAppURLSchemes()
    ) -> SwapTokenValidationResult {
        if request.clientId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .invalid(SpotifyErrorMapper.authenticationError("Client ID is not set"))
        }

        let trimmedRedirect = request.redirectUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedRedirect.isEmpty {
            return .invalid(SpotifyErrorMapper.authenticationError("Redirect URL is not set"))
        }

        guard let redirectURL = URL(string: trimmedRedirect), redirectURL.scheme != nil else {
            return .invalid(
                SpotifyErrorMapper.authenticationError(
                    "Redirect URL is not set or has invalid format"
                )
            )
        }

        if let redirectError = validateAppSwitchRedirectURL(
            redirectURL,
            rawRedirectURL: trimmedRedirect,
            registeredURLSchemes: registeredURLSchemes
        ) {
            return .invalid(redirectError)
        }

        var parsedTokenSwapURL: URL?
        if let tokenSwapString = request.tokenSwapUrl {
            let trimmedSwap = tokenSwapString.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedSwap.isEmpty {
                guard let swapURL = URL(string: trimmedSwap), swapURL.scheme != nil else {
                    return .invalid(
                        SpotifyErrorMapper.authenticationError("Token swap URL has invalid format")
                    )
                }
                parsedTokenSwapURL = swapURL
            }
        }

        let scope = normalizeRawScope(request.scope)
        return .valid(
            SwapTokenRequest(
                clientId: request.clientId,
                redirectURL: redirectURL,
                tokenSwapURL: parsedTokenSwapURL,
                rawScope: scope
            )
        )
    }

    static func normalizeRawScope(_ scope: String?) -> String {
        guard let scope = scope else { return "" }
        let delimiters = CharacterSet(charactersIn: ", ").union(.whitespacesAndNewlines)
        return scope
            .components(separatedBy: delimiters)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// Fallback callback handler for `getSwapToken` when
    /// `SPTSessionManager.application(_:open:options:)` returns `false`
    /// (for example, when Spotify redirects back with `error=access_denied`
    /// after app-switch cancellation without invoking `didFailWith:`).
    ///
    /// Returns `true` if the URL belonged to the pending `getSwapToken` flow
    /// and completed its pending result.
    @discardableResult
    func handleSwapTokenCallbackURL(_ url: URL) -> Bool {
        guard let pending = swapTokenCompletion else {
            return false
        }

        if let expected = pendingSwapTokenRedirectURL,
           !RedirectURLMatcher.matches(url, expected: expected) {
            return false
        }

        let params = OAuthHandler.extractOAuthParameters(from: url)
        if let oauthError = params["error"], !oauthError.isEmpty {
            clearSwapTokenState()
            let errorLower = oauthError.lowercased()
            let description = params["error_description"]
            if errorLower == "access_denied" || errorLower.contains("cancel") {
                pending(
                    .failure(
                        SpotifyErrorMapper.makeError(
                            code: SpotifyErrorCode.authenticationCancelled,
                            message: "User cancelled Spotify authentication",
                            details: description ?? oauthError
                        )
                    )
                )
            } else {
                pending(
                    .failure(
                        SpotifyErrorMapper.makeError(
                            code: SpotifyErrorCode.authenticationTokenError,
                            message: (description != nil && !description!.isEmpty)
                                ? description!
                                : oauthError,
                            details: oauthError
                        )
                    )
                )
            }
            return true
        }

        if let code = params["code"], !code.isEmpty {
            clearSwapTokenState()
            pending(.success(code))
            return true
        }

        if pendingSwapTokenRedirectURL != nil {
            clearSwapTokenState()
            pending(
                .failure(
                    SpotifyErrorMapper.makeError(
                        code: SpotifyErrorCode.authenticationTokenError,
                        message: "Failed to retrieve Spotify authorization code"
                    )
                )
            )
            return true
        }

        return false
    }

    private static func extractOAuthParameters(from url: URL) -> [String: String] {
        var params: [String: String] = [:]
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return params
        }
        if let queryItems = components.queryItems {
            for item in queryItems {
                if let value = item.value {
                    params[item.name] = value
                }
            }
        }
        if params["error"] == nil && params["code"] == nil, let fragment = components.fragment {
            var fragmentComponents = URLComponents()
            fragmentComponents.query = fragment
            if let fragmentItems = fragmentComponents.queryItems {
                for item in fragmentItems {
                    if let value = item.value {
                        params[item.name] = value
                    }
                }
            }
        }
        return params
    }

    // MARK: - SPTSessionManagerDelegate

    public func sessionManager(
        manager: SPTSessionManager,
        shouldRequestAccessTokenWith code: String
    ) -> Bool {
        if let pending = swapTokenCompletion {
            clearSwapTokenState()
            pending(.success(code))
            return false
        }
        return false
    }

    public func sessionManager(manager: SPTSessionManager, didInitiate session: SPTSession) {
        if let pending = swapTokenCompletion {
            clearSwapTokenState()
            pending(.success(session.accessToken))
        }
    }

    public func sessionManager(manager: SPTSessionManager, didFailWith error: Error) {
        if let pending = swapTokenCompletion {
            clearSwapTokenState()
            pending(.failure(SpotifyErrorMapper.sessionManagerError(error)))
        }
    }

    /// Test seam for verifying delegate and callback behavior without launching system auth UI.
    internal func setPendingSwapTokenCompletionForTesting(
        redirectURL: URL? = nil,
        sessionManager: SPTSessionManager? = nil,
        _ completion: @escaping (Result<String, Error>) -> Void
    ) {
        pendingSwapTokenRedirectURL = redirectURL
        self.sessionManager = sessionManager
        swapTokenCompletion = completion
    }
}
