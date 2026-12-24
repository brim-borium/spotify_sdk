import Flutter
import SpotifyiOS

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

class AuthHandler: NSObject, SPTSessionManagerDelegate {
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

    private unowned let remoteManager: RemoteManager
    private var swapTokenCompletion: ((Result<String, Error>) -> Void)?
    private var pendingSwapTokenRedirectURL: URL?

    var hasPendingSwapToken: Bool {
        return swapTokenCompletion != nil
    }

    init(remoteManager: RemoteManager) {
        self.remoteManager = remoteManager
        super.init()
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

    func getAccessToken(
        request: AccessTokenRequestDto,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        let clientID = request.clientId
        let url = request.redirectUrl
        if clientID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
           url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            completion(
                .failure(
                    SpotifyErrorMapper.authenticationError(
                        "Client id or redirectUrl are not set or have invalid format"
                    )
                )
            )
            return
        }
        remoteManager.connectionStatusHandler.tokenCompletion = completion

        do {
            try connectToSpotifyInternal(
                clientId: clientID,
                redirectURL: url,
                spotifyUri: request.spotifyUri,
                asRadio: request.asRadio,
                additionalScopes: request.scope
            )
        } catch {
            remoteManager.connectionStatusHandler.tokenCompletion = nil
            completion(.failure(mapConnectionInitError(error)))
        }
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
        remoteManager.appRemote?.disconnect()
        remoteManager.detachAppRemote()
        remoteManager.userStatusHandler.updateConnectionStatus(isConnected: false)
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
        remoteManager.attachAppRemote(appRemote)

        var scopes: [String]?
        if let additionalScopes = additionalScopes {
            scopes = additionalScopes.components(separatedBy: ",")
        }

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
