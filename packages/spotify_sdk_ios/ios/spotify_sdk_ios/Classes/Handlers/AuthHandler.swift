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

class AuthHandler: NSObject, SPTSessionManagerDelegate, ASWebAuthenticationPresentationContextProviding {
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

    private unowned let remoteManager: RemoteManager
    private var swapTokenCompletion: ((Result<String, Error>) -> Void)?
    private var pendingSwapTokenRedirectURL: URL?

    private var pkceAuthCompletion: ((Result<PkceAuthResultDto, Error>) -> Void)?
    private var activeWebAuthSession: ASWebAuthenticationSession?
    private var activeWebAuthCancel: (() -> Void)?
    private var activePresentationAnchor: UIWindow?
    private let webAuthSessionLauncher: WebAuthSessionLauncher?

    var hasPendingSwapToken: Bool {
        return swapTokenCompletion != nil
    }

    var hasPendingPkceAuth: Bool {
        return pkceAuthCompletion != nil
    }

    init(
        remoteManager: RemoteManager,
        webAuthSessionLauncher: WebAuthSessionLauncher? = nil
    ) {
        self.remoteManager = remoteManager
        self.webAuthSessionLauncher = webAuthSessionLauncher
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

    func connectToSpotify(
        request: ConnectRequestDto,
        completion: @escaping (Result<Bool, Error>) -> Void
    ) {
        let clientID = request.clientId
        if clientID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            completion(.failure(SpotifyErrorMapper.authenticationError("Client ID is not set")))
            return
        }

        let url = request.redirectUrl
        if url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            completion(.failure(SpotifyErrorMapper.authenticationError("Redirect URL is not set")))
            return
        }

        remoteManager.connectionStatusHandler.connectionCompletion = completion

        do {
            try connectToSpotifyInternal(
                clientId: clientID,
                redirectURL: url,
                accessToken: request.accessToken,
                spotifyUri: request.spotifyUri,
                asRadio: request.asRadio,
                additionalScopes: request.scope
            )
        } catch {
            remoteManager.connectionStatusHandler.connectionCompletion = nil
            completion(.failure(mapConnectionInitError(error)))
        }
    }

    /// Initiates silent browser OAuth 2.0 PKCE authentication via
    /// `ASWebAuthenticationSession` without triggering App Remote playback
    /// (`authorizeAndPlayURI`), returning the callback URL to Dart for
    /// `spotify_sdk_auth` state verification and client-side code exchange.
    func authorizePkce(
        request: PkceAuthRequestDto,
        completion: @escaping (Result<PkceAuthResultDto, Error>) -> Void
    ) {
        switch AuthHandler.validatePkceAuthRequest(request) {
        case .invalid(let error):
            completion(.failure(error))
            return
        case .valid(let validated):
            let startFlow = { [weak self] in
                guard let self = self else {
                    completion(
                        .failure(
                            SpotifyErrorMapper.authenticationError(
                                "Spotify AuthHandler was released before authentication started"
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
                pending(AuthHandler.mapWebAuthSessionCompletion(callbackURL: callbackURL, error: error))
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

        guard let anchor = AuthHandler.activeForegroundWindow() else {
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

    private var activeWebAuthToken: UUID?

    static func validatePkceAuthRequest(
        _ request: PkceAuthRequestDto,
        supportsHttpsCallback: Bool = AuthHandler.supportsHttpsWebAuthCallback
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
        return activePresentationAnchor ?? AuthHandler.activeForegroundWindow() ?? ASPresentationAnchor()
    }

    /// Initiates OAuth authorization via `SPTSessionManager` and returns the
    /// raw authorization code without triggering App Remote playback.
    func getSwapToken(
        request: SwapTokenRequestDto,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        switch AuthHandler.validateSwapTokenRequest(request) {
        case .invalid(let error):
            completion(.failure(error))
            return
        case .valid(let validated):
            if let existing = swapTokenCompletion {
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

            let configuration = AuthHandler.makeSessionConfiguration(for: validated)
            let sessionManager = SPTSessionManager(
                configuration: configuration,
                delegate: self
            )
            remoteManager.sessionManager = sessionManager

            if validated.rawScope.isEmpty {
                sessionManager.initiateSession(
                    with: SPTScope(rawValue: 0),
                    options: .default,
                    campaign: nil
                )
            } else {
                sessionManager.initiateSession(
                    withRawScope: validated.rawScope,
                    options: .default,
                    campaign: nil
                )
            }
        }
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
            request.tokenSwapURL ?? AuthHandler.defaultTokenSwapPlaceholderURL
        return configuration
    }

    static func validateSwapTokenRequest(_ request: SwapTokenRequestDto) -> SwapTokenValidationResult {
        if request.clientId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .invalid(SpotifyErrorMapper.authenticationError("Client ID is not set"))
        }

        if request.redirectUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .invalid(SpotifyErrorMapper.authenticationError("Redirect URL is not set"))
        }

        guard let redirectURL = URL(string: request.redirectUrl), redirectURL.scheme != nil else {
            return .invalid(
                SpotifyErrorMapper.authenticationError(
                    "Redirect URL is not set or has invalid format"
                )
            )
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

    static func parseAdditionalScopes(_ additionalScopes: String?) -> [String]? {
        let normalized = normalizeRawScope(additionalScopes)
        guard !normalized.isEmpty else {
            return nil
        }
        return normalized.components(separatedBy: " ")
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

        if let expected = pendingSwapTokenRedirectURL {
            let schemesMatch = url.scheme?.lowercased() == expected.scheme?.lowercased()
            let expectedHost = expected.host?.lowercased() ?? ""
            let hostsMatch = expectedHost.isEmpty || url.host?.lowercased() == expectedHost
            if !schemesMatch || !hostsMatch {
                return false
            }
        }

        let params = AuthHandler.extractOAuthParameters(from: url)
        if let oauthError = params["error"], !oauthError.isEmpty {
            swapTokenCompletion = nil
            pendingSwapTokenRedirectURL = nil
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
            swapTokenCompletion = nil
            pendingSwapTokenRedirectURL = nil
            pending(.success(code))
            return true
        }

        if pendingSwapTokenRedirectURL != nil {
            swapTokenCompletion = nil
            pendingSwapTokenRedirectURL = nil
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
            swapTokenCompletion = nil
            pendingSwapTokenRedirectURL = nil
            pending(.success(code))
            return false
        }
        return false
    }

    public func sessionManager(manager: SPTSessionManager, didInitiate session: SPTSession) {
        if let pending = swapTokenCompletion {
            swapTokenCompletion = nil
            pendingSwapTokenRedirectURL = nil
            pending(.success(session.accessToken))
        }
    }

    public func sessionManager(manager: SPTSessionManager, didFailWith error: Error) {
        if let pending = swapTokenCompletion {
            swapTokenCompletion = nil
            pendingSwapTokenRedirectURL = nil
            pending(.failure(SpotifyErrorMapper.sessionManagerError(error)))
        }
    }

    /// Test seam for verifying delegate and callback behavior without launching system auth UI.
    internal func setPendingSwapTokenCompletionForTesting(
        redirectURL: URL? = nil,
        _ completion: @escaping (Result<String, Error>) -> Void
    ) {
        pendingSwapTokenRedirectURL = redirectURL
        swapTokenCompletion = completion
    }

    func isSpotifyInstalled() -> Bool {
        return SpotifyInstallChecker.currentInstallState() == .installed
    }

    func disconnect(completion: @escaping (Result<Bool, Error>) -> Void) {
        remoteManager.teardownAppRemote()
        remoteManager.userStatusHandler.updateConnectionStatus(isConnected: false)
        remoteManager.connectionStatusHandler.emitDisconnected(
            message: "Successfully disconnected from Spotify."
        )
        completion(.success(true))
    }

    private func connectToSpotifyInternal(
        clientId: String,
        redirectURL: String,
        accessToken: String? = nil,
        spotifyUri: String = "",
        asRadio: Bool = false,
        additionalScopes: String? = nil
    ) throws {
        guard let redirectURL = URL(string: redirectURL) else {
            throw SpotifyError.redirectURLInvalid
        }

        let configuration = SPTConfiguration(clientID: clientId, redirectURL: redirectURL)
        let appRemote = SPTAppRemote(configuration: configuration, logLevel: .none)

        appRemote.delegate = remoteManager.connectionStatusHandler
        appRemote.connectionParameters.accessToken = accessToken
        remoteManager.prepareAppRemote(appRemote)

        let scopes = AuthHandler.parseAdditionalScopes(additionalScopes)

        if accessToken != nil {
            appRemote.connect()
        } else {
            appRemote.authorizeAndPlayURI(spotifyUri, asRadio: asRadio, additionalScopes: scopes) { [weak self] success in
                guard !success else {
                    return
                }
                let reportFailure = { [weak self] in
                    guard let self = self else {
                        return
                    }
                    let installState = SpotifyInstallChecker.currentInstallState()
                    let error = SpotifyErrorMapper.authorizationLaunchError(for: installState)
                    self.remoteManager.connectionStatusHandler.completePendingResults(with: error)
                }
                if Thread.isMainThread {
                    reportFailure()
                } else {
                    DispatchQueue.main.async(execute: reportFailure)
                }
            }
        }
    }

    private func mapConnectionInitError(_ error: Error) -> PigeonError {
        switch error {
        case SpotifyError.redirectURLInvalid:
            return SpotifyErrorMapper.makeError(
                code: SpotifyErrorCode.errorConnecting,
                message: "Redirect URL is not set or has invalid format"
            )
        default:
            return SpotifyErrorMapper.makeError(
                code: SpotifyErrorCode.errorConnecting,
                message: "Failed to initiate Spotify connection",
                details: error.localizedDescription
            )
        }
    }
}
