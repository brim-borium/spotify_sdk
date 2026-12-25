import AuthenticationServices
import Flutter

enum SpotifyErrorCode {
    static let spotifyNotInstalled = "spotifyNotInstalled"
    static let authorizationFailed = "authorizationFailed"
    static let authenticationError = "authenticationError"
    static let authenticationTokenError = "authenticationTokenError"
    static let authenticationCancelled = "authenticationCancelled"
    static let errorConnecting = "errorConnecting"
    static let errorConnection = "errorConnection"
    static let spotifyAppRemoteNull = "spotifyAppRemoteNull"
    static let setPodcastPlaybackSpeedError = "setPodcastPlaybackSpeedError"
    static let libraryError = "libraryError"
    static let contentApiError = "contentApiError"
    static let playContentItemError = "playContentItemError"
    static let unimplemented = "Unimplemented"
    static let argumentError = "Argument Error"
}

struct SpotifyErrorMapper {
    static func makeError(
        code: String,
        message: String,
        details: Sendable? = nil
    ) -> PigeonError {
        return PigeonError(code: code, message: message, details: details)
    }

    static func notConnectedError() -> PigeonError {
        return PigeonError(
            code: SpotifyErrorCode.spotifyAppRemoteNull,
            message: "spotifyAppRemote is null or disconnected",
            details: nil
        )
    }

    static func argumentError(_ message: String = "Argument Error") -> PigeonError {
        return PigeonError(code: SpotifyErrorCode.argumentError, message: message, details: nil)
    }

    static func authenticationError(_ message: String, details: Sendable? = nil) -> PigeonError {
        return PigeonError(
            code: SpotifyErrorCode.authenticationError,
            message: message,
            details: details
        )
    }

    /// Maps an `SPTSessionManager` failure into a typed `PigeonError`,
    /// distinguishing user cancellation from authentication failures.
    static func sessionManagerError(_ error: Error) -> PigeonError {
        let nsError = error as NSError
        let descriptionLower = nsError.localizedDescription.lowercased()
        let isASWebAuthCancelled =
            nsError.domain == ASWebAuthenticationSessionErrorDomain &&
            nsError.code == ASWebAuthenticationSessionError.canceledLogin.rawValue
        let isExplicitCancellation =
            isASWebAuthCancelled ||
            descriptionLower.contains("access_denied") ||
            descriptionLower.contains("cancel")

        if isExplicitCancellation {
            return makeError(
                code: SpotifyErrorCode.authenticationCancelled,
                message: "User cancelled Spotify authentication",
                details: nsError.localizedDescription
            )
        }

        return makeError(
            code: SpotifyErrorCode.authenticationTokenError,
            message: nsError.localizedDescription.isEmpty
                ? "Failed to retrieve Spotify authorization code"
                : nsError.localizedDescription,
            details: "\(nsError.domain) (\(nsError.code))"
        )
    }

    /// Maps an `authorizeAndPlayURI` launch failure (`success == false`) to an accurate `PigeonError`.
    static func authorizationLaunchError(for installState: SpotifyInstallState) -> PigeonError {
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
