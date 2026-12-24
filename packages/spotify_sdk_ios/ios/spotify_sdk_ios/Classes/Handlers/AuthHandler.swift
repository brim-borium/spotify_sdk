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
    private unowned let remoteManager: RemoteManager
    private var swapTokenResult: FlutterResult?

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
              !clientID.isEmpty else {
            result(SpotifyErrorMapper.argumentError("Client ID is not set"))
            return
        }

        guard let url = swiftArguments[SpotifySdkConstants.paramRedirectUrl] as? String,
              !url.isEmpty else {
            result(SpotifyErrorMapper.argumentError("Redirect URL is not set"))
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
              !clientID.isEmpty,
              let url = swiftArguments[SpotifySdkConstants.paramRedirectUrl] as? String,
              !url.isEmpty else {
            result(SpotifyErrorMapper.argumentError("One or more arguments are missing"))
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

            let configuration = SPTConfiguration(
                clientID: request.clientId,
                redirectURL: request.redirectURL
            )
            configuration.tokenSwapURL = request.tokenSwapURL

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

    static func validateSwapTokenArguments(_ arguments: Any?) -> SwapTokenValidationResult {
        guard let swiftArguments = arguments as? [String: Any] else {
            return .invalid(SpotifyErrorMapper.argumentError("Arguments are missing"))
        }

        guard let clientID = swiftArguments[SpotifySdkConstants.paramClientId] as? String,
              !clientID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .invalid(SpotifyErrorMapper.argumentError("Client ID is not set"))
        }

        guard let redirectURLString = swiftArguments[SpotifySdkConstants.paramRedirectUrl] as? String,
              !redirectURLString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .invalid(SpotifyErrorMapper.argumentError("Redirect URL is not set"))
        }

        guard let redirectURL = URL(string: redirectURLString), redirectURL.scheme != nil else {
            return .invalid(
                SpotifyErrorMapper.makeError(
                    code: SpotifyErrorCode.errorConnecting,
                    message: "Redirect URL is not set or has invalid format"
                )
            )
        }

        var parsedTokenSwapURL: URL?
        if let tokenSwapString = swiftArguments[SpotifySdkConstants.paramTokenSwapUrl] as? String {
            let trimmedSwap = tokenSwapString.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedSwap.isEmpty {
                guard let swapURL = URL(string: trimmedSwap), swapURL.scheme != nil else {
                    return .invalid(
                        SpotifyErrorMapper.argumentError("Token swap URL has invalid format")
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

    // MARK: - SPTSessionManagerDelegate

    public func sessionManager(
        manager: SPTSessionManager,
        shouldRequestAccessTokenWith code: String
    ) -> Bool {
        if let pending = swapTokenResult {
            swapTokenResult = nil
            pending(code)
            return false
        }
        return false
    }

    public func sessionManager(manager: SPTSessionManager, didInitiate session: SPTSession) {
        if let pending = swapTokenResult {
            swapTokenResult = nil
            pending(session.accessToken)
        }
    }

    public func sessionManager(manager: SPTSessionManager, didFailWith error: Error) {
        if let pending = swapTokenResult {
            swapTokenResult = nil
            pending(SpotifyErrorMapper.sessionManagerError(error))
        }
    }

    /// Test seam for verifying delegate behavior without launching system auth UI.
    internal func setPendingSwapTokenResultForTesting(_ result: @escaping FlutterResult) {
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
