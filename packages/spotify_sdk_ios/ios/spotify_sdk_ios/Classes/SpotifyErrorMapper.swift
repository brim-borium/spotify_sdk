import Flutter
import UIKit

public enum SpotifyErrorCode {
    public static let spotifyNotInstalled = "spotifyNotInstalled"
    public static let authorizationFailed = "authorizationFailed"
    public static let authenticationTokenError = "authenticationTokenError"
    public static let errorConnecting = "errorConnecting"
    public static let errorConnection = "errorConnection"
    public static let spotifyAppRemoteNull = "spotifyAppRemoteNull"
    public static let argumentError = "Argument Error"
}

public enum SpotifyInstallState: Equatable {
    case installed
    case notInstalled
    case unknownMissingQueryScheme
}

public struct SpotifyErrorMapper {
    private static let querySchemeInfoKey = "LSApplicationQueriesSchemes"
    private static let spotifyActionScheme = "spotify-action"
    private static let spotifyScheme = "spotify"

    public static func makeError(code: String, message: String, details: Any? = nil) -> FlutterError {
        return FlutterError(code: code, message: message, details: details)
    }

    public static func notConnectedError() -> FlutterError {
        return FlutterError(code: SpotifyErrorCode.spotifyAppRemoteNull, message: "spotifyAppRemote is null or disconnected", details: nil)
    }

    public static func argumentError(_ message: String = "Argument Error") -> FlutterError {
        return FlutterError(code: SpotifyErrorCode.argumentError, message: message, details: nil)
    }

    /// Resolves whether the Spotify app is installed by verifying that a Spotify URL scheme is
    /// declared in `LSApplicationQueriesSchemes` before trusting `canOpenURL`.
    public static func resolveInstallState(
        queriedSchemes: [String]?,
        canOpenURL: (URL) -> Bool
    ) -> SpotifyInstallState {
        let normalizedSchemes = Set((queriedSchemes ?? []).map { $0.lowercased() })
        let candidateScheme: String?
        if normalizedSchemes.contains(spotifyActionScheme) {
            candidateScheme = "\(spotifyActionScheme):"
        } else if normalizedSchemes.contains(spotifyScheme) {
            candidateScheme = "\(spotifyScheme):"
        } else {
            candidateScheme = nil
        }

        guard let scheme = candidateScheme, let url = URL(string: scheme) else {
            return .unknownMissingQueryScheme
        }

        return canOpenURL(url) ? .installed : .notInstalled
    }

    /// Resolves Spotify install state against the main bundle's `Info.plist` and `UIApplication.shared`.
    public static func currentInstallState(
        bundle: Bundle = .main,
        application: UIApplication = .shared
    ) -> SpotifyInstallState {
        let queriedSchemes = bundle.object(forInfoDictionaryKey: querySchemeInfoKey) as? [String]
        return resolveInstallState(queriedSchemes: queriedSchemes) { url in
            application.canOpenURL(url)
        }
    }

    /// Maps an `authorizeAndPlayURI` launch failure (`success == false`) to an accurate `FlutterError`.
    public static func authorizationLaunchError(for installState: SpotifyInstallState) -> FlutterError {
        switch installState {
        case .notInstalled:
            return makeError(
                code: SpotifyErrorCode.spotifyNotInstalled,
                message: "Spotify app is not installed"
            )
        case .installed:
            return makeError(
                code: SpotifyErrorCode.authorizationFailed,
                message: "Spotify authorization failed: unable to open the Spotify app for authorization"
            )
        case .unknownMissingQueryScheme:
            return makeError(
                code: SpotifyErrorCode.authorizationFailed,
                message: "Spotify authorization failed: the Spotify app may not be installed, or 'spotify' is not declared in LSApplicationQueriesSchemes in Info.plist",
                details: "Add 'spotify' to the LSApplicationQueriesSchemes array in Info.plist so installation status can be verified."
            )
        }
    }
}
