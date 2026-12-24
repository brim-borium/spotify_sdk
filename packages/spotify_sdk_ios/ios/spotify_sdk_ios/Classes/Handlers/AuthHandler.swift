import Flutter
import SpotifyiOS

class AuthHandler: NSObject {
    private unowned let remoteManager: RemoteManager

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
        }
        catch SpotifyError.redirectURLInvalid {
            remoteManager.connectionStatusHandler?.connectionResult = nil
            result(SpotifyErrorMapper.makeError(code: SpotifyErrorCode.errorConnecting, message: "Redirect URL is not set or has invalid format"))
        }
        catch {
            remoteManager.connectionStatusHandler?.connectionResult = nil
            result(SpotifyErrorMapper.makeError(code: SpotifyErrorCode.errorConnecting, message: "Failed to initiate Spotify connection", details: error.localizedDescription))
        }
    }

    public func getAccessTokenOrSwapToken(call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let swiftArguments = call.arguments as? [String: Any],
              let clientID = swiftArguments[SpotifySdkConstants.paramClientId] as? String,
              let url = swiftArguments[SpotifySdkConstants.paramRedirectUrl] as? String else {
            result(SpotifyErrorMapper.argumentError("One or more arguments are missing"))
            return
        }
        remoteManager.connectionStatusHandler?.tokenResult = result
        let spotifyUri: String = swiftArguments[SpotifySdkConstants.paramSpotifyUri] as? String ?? ""

        do {
            try connectToSpotifyInternal(clientId: clientID, redirectURL: url, spotifyUri: spotifyUri, asRadio: swiftArguments[SpotifySdkConstants.paramAsRadio] as? Bool, additionalScopes: swiftArguments[SpotifySdkConstants.scope] as? String)
        }
        catch SpotifyError.redirectURLInvalid {
            remoteManager.connectionStatusHandler?.tokenResult = nil
            result(SpotifyErrorMapper.makeError(code: SpotifyErrorCode.errorConnecting, message: "Redirect URL is not set or has invalid format"))
        }
        catch {
            remoteManager.connectionStatusHandler?.tokenResult = nil
            result(SpotifyErrorMapper.makeError(code: SpotifyErrorCode.errorConnecting, message: "Failed to initiate Spotify connection", details: error.localizedDescription))
        }
    }

    public func isSpotifyInstalled(result: @escaping FlutterResult) {
        result(SpotifyErrorMapper.currentInstallState() == .installed)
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
                    let installState = SpotifyErrorMapper.currentInstallState()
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
}
