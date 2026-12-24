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
    case invalid(FlutterError)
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
    private var swapTokenResult: FlutterResult?
    private var pendingSwapTokenRedirectURL: URL?

    var hasPendingSwapToken: Bool {
        return swapTokenResult != nil
    }

    init(remoteManager: RemoteManager) {
        self.remoteManager = remoteManager
        super.init()
    }

    public func connectToSpotify(call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let swiftArguments = call.arguments as? [String: Any],
              let clientID = swiftArguments[SpotifySdkConstants.paramClientId] as? String,
              !clientID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            result(SpotifyErrorMapper.authenticationError("Client ID is not set"))
            return
        }

        guard let url = swiftArguments[SpotifySdkConstants.paramRedirectUrl] as? String,
              !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            result(SpotifyErrorMapper.authenticationError("Redirect URL is not set"))
            return
        }

        remoteManager.connectionStatusHandler?.connectionResult = result
        let accessToken: String? = swiftArguments[SpotifySdkConstants.paramAccessToken] as? String
        let spotifyUri: String = swiftArguments[SpotifySdkConstants.paramSpotifyUri] as? String ?? ""

        do {
            try connectToSpotifyInternal(clientId: clientID, redirectURL: url, accessToken: accessToken, spotifyUri: spotifyUri, asRadio: swiftArguments[SpotifySdkConstants.paramAsRadio] as? Bool, additionalScopes: swiftArguments[SpotifySdkConstants.scope] as? String)
        } catch {
            remoteManager.connectionStatusHandler?.connectionResult = nil
            result(mapConnectionInitError(error))
        }
    }

    public func getAccessToken(call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let swiftArguments = call.arguments as? [String: Any],
              let clientID = swiftArguments[SpotifySdkConstants.paramClientId] as? String,
              !clientID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let url = swiftArguments[SpotifySdkConstants.paramRedirectUrl] as? String,
              !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            result(SpotifyErrorMapper.authenticationError("Client id or redirectUrl are not set or have invalid format"))
            return
        }
        remoteManager.connectionStatusHandler?.tokenResult = result
        let spotifyUri: String = swiftArguments[SpotifySdkConstants.paramSpotifyUri] as? String ?? ""

        do {
            try connectToSpotifyInternal(clientId: clientID, redirectURL: url, spotifyUri: spotifyUri, asRadio: swiftArguments[SpotifySdkConstants.paramAsRadio] as? Bool, additionalScopes: swiftArguments[SpotifySdkConstants.scope] as? String)
        } catch {
            remoteManager.connectionStatusHandler?.tokenResult = nil
            result(mapConnectionInitError(error))
        }
    }

    /// Initiates OAuth authorization via `SPTSessionManager` and returns the
    /// raw authorization code without triggering App Remote playback.
    public func getSwapToken(call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch AuthHandler.validateSwapTokenArguments(call.arguments) {
        case .invalid(let error):
            result(error)
            return
        case .valid(let request):
            if let existing = swapTokenResult {
                existing(
                    SpotifyErrorMapper.makeError(
                        code: SpotifyErrorCode.authenticationCancelled,
                        message: "Previous getSwapToken request was superseded by a new request"
                    )
                )
            }
            swapTokenResult = result
            pendingSwapTokenRedirectURL = request.redirectURL

            let configuration = AuthHandler.makeSessionConfiguration(for: request)
            let sessionManager = SPTSessionManager(
                configuration: configuration,
                delegate: self
            )
            remoteManager.sessionManager = sessionManager

            if request.rawScope.isEmpty {
                sessionManager.initiateSession(
                    with: SPTScope(rawValue: 0),
                    options: .default,
                    campaign: nil
                )
            } else {
                sessionManager.initiateSession(
                    withRawScope: request.rawScope,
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

    static func validateSwapTokenArguments(_ arguments: Any?) -> SwapTokenValidationResult {
        guard let swiftArguments = arguments as? [String: Any] else {
            return .invalid(SpotifyErrorMapper.authenticationError("Arguments are missing"))
        }

        guard let clientID = swiftArguments[SpotifySdkConstants.paramClientId] as? String,
              !clientID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .invalid(SpotifyErrorMapper.authenticationError("Client ID is not set"))
        }

        guard let redirectURLString = swiftArguments[SpotifySdkConstants.paramRedirectUrl] as? String,
              !redirectURLString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .invalid(SpotifyErrorMapper.authenticationError("Redirect URL is not set"))
        }

        guard let redirectURL = URL(string: redirectURLString), redirectURL.scheme != nil else {
            return .invalid(
                SpotifyErrorMapper.authenticationError(
                    "Redirect URL is not set or has invalid format"
                )
            )
        }

        var parsedTokenSwapURL: URL?
        if let tokenSwapString = swiftArguments[SpotifySdkConstants.paramTokenSwapUrl] as? String {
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

        let scope = normalizeRawScope(swiftArguments[SpotifySdkConstants.paramScope] as? String)
        return .valid(
            SwapTokenRequest(
                clientId: clientID,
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
        guard let pending = swapTokenResult else {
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
            swapTokenResult = nil
            pendingSwapTokenRedirectURL = nil
            let errorLower = oauthError.lowercased()
            let description = params["error_description"]
            if errorLower == "access_denied" || errorLower.contains("cancel") {
                pending(
                    SpotifyErrorMapper.makeError(
                        code: SpotifyErrorCode.authenticationCancelled,
                        message: "User cancelled Spotify authentication",
                        details: description ?? oauthError
                    )
                )
            } else {
                pending(
                    SpotifyErrorMapper.makeError(
                        code: SpotifyErrorCode.authenticationTokenError,
                        message: (description != nil && !description!.isEmpty)
                            ? description!
                            : oauthError,
                        details: oauthError
                    )
                )
            }
            return true
        }

        if let code = params["code"], !code.isEmpty {
            swapTokenResult = nil
            pendingSwapTokenRedirectURL = nil
            pending(code)
            return true
        }

        if pendingSwapTokenRedirectURL != nil {
            swapTokenResult = nil
            pendingSwapTokenRedirectURL = nil
            pending(
                SpotifyErrorMapper.makeError(
                    code: SpotifyErrorCode.authenticationTokenError,
                    message: "Failed to retrieve Spotify authorization code"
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
        if let pending = swapTokenResult {
            swapTokenResult = nil
            pendingSwapTokenRedirectURL = nil
            pending(code)
            return false
        }
        return false
    }

    public func sessionManager(manager: SPTSessionManager, didInitiate session: SPTSession) {
        if let pending = swapTokenResult {
            swapTokenResult = nil
            pendingSwapTokenRedirectURL = nil
            pending(session.accessToken)
        }
    }

    public func sessionManager(manager: SPTSessionManager, didFailWith error: Error) {
        if let pending = swapTokenResult {
            swapTokenResult = nil
            pendingSwapTokenRedirectURL = nil
            pending(SpotifyErrorMapper.sessionManagerError(error))
        }
    }

    /// Test seam for verifying delegate and callback behavior without launching system auth UI.
    internal func setPendingSwapTokenResultForTesting(
        redirectURL: URL? = nil,
        _ result: @escaping FlutterResult
    ) {
        pendingSwapTokenRedirectURL = redirectURL
        swapTokenResult = result
    }

    public func isSpotifyInstalled(result: @escaping FlutterResult) {
        result(SpotifyInstallChecker.currentInstallState() == .installed)
    }

    public func disconnect(result: @escaping FlutterResult) {
        remoteManager.appRemote?.disconnect()
        result(true)
    }

    private func connectToSpotifyInternal(clientId: String, redirectURL: String, accessToken: String? = nil, spotifyUri: String = "", asRadio: Bool? = false, additionalScopes: String? = nil) throws {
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
            appRemote.authorizeAndPlayURI(spotifyUri, asRadio: asRadio ?? false, additionalScopes: scopes) { [weak self] success in
                guard !success else {
                    return
                }
                let reportFailure = { [weak self] in
                    guard let self = self else {
                        return
                    }
                    let installState = SpotifyInstallChecker.currentInstallState()
                    let error = SpotifyErrorMapper.authorizationLaunchError(for: installState)
                    self.remoteManager.connectionStatusHandler?.completePendingResults(with: error)
                }
                if Thread.isMainThread {
                    reportFailure()
                } else {
                    DispatchQueue.main.async(execute: reportFailure)
                }
            }
        }
    }

    private func mapConnectionInitError(_ error: Error) -> FlutterError {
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
