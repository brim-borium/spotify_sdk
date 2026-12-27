import AuthenticationServices
import Flutter

enum SpotifyErrorCode {
    static let spotifyNotInstalled = "spotifyNotInstalled"
    static let authorizationFailed = "authorizationFailed"
    static let authenticationError = "authenticationError"
    static let invalidRedirectUri = "invalid_redirect_uri"
    static let authenticationTokenError = "authenticationTokenError"
    static let authenticationCancelled = "authenticationCancelled"
    static let errorConnecting = "errorConnecting"
    static let errorConnection = "errorConnection"
    static let connectionTerminated = "spotifyConnectionTerminated"
    static let spotifyAppRemoteNull = "spotifyAppRemoteNull"
    static let playerApiError = "PlayerAPI Error"
    static let setPodcastPlaybackSpeedError = "setPodcastPlaybackSpeedError"
    static let libraryError = "libraryError"
    static let getCapabilitiesError = "getCapabilitiesError"
    static let fetchLibraryStateError = "fetchLibraryStateError"
    static let imageApiError = "ImageAPI Error"
    static let contentApiError = "contentApiError"
    static let playContentItemError = "playContentItemError"
    static let unimplemented = "Unimplemented"
    static let argumentError = "Argument Error"
}

struct MappedConnectionError: Equatable {
    let code: String
    let message: String
    let details: String?
    let isTerminal: Bool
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

    static func invalidRedirectUriError(_ message: String, details: Sendable? = nil) -> PigeonError {
        return PigeonError(
            code: SpotifyErrorCode.invalidRedirectUri,
            message: message,
            details: details
        )
    }

    /// Maps an `SPTAppRemote` connection or disconnect error into a structured
    /// error code, classifying iOS `Socket SO_ERROR` / POSIX refused sockets
    /// and terminated Spotify app failures as `spotifyConnectionTerminated` so
    /// Dart callers fail fast with `SpotifyConnectionException` rather than
    /// looping reconnect retries.
    static func mapConnectionError(_ error: Error?) -> MappedConnectionError {
        guard let error = error else {
            return MappedConnectionError(
                code: SpotifyErrorCode.errorConnection,
                message: "Failed Connection Attempt",
                details: nil,
                isTerminal: false
            )
        }

        let nsError = error as NSError
        let details = formatErrorChain(nsError)
        let message = nsError.localizedDescription.isEmpty
            ? "Spotify App Remote connection error"
            : nsError.localizedDescription

        if isAuthenticationConnectionError(nsError) {
            return MappedConnectionError(
                code: SpotifyErrorCode.authenticationError,
                message: message,
                details: details,
                isTerminal: true
            )
        }

        if isTerminalSocketOrAppError(nsError) {
            return MappedConnectionError(
                code: SpotifyErrorCode.connectionTerminated,
                message: message,
                details: details,
                isTerminal: true
            )
        }

        return MappedConnectionError(
            code: SpotifyErrorCode.errorConnection,
            message: message,
            details: details,
            isTerminal: false
        )
    }

    static func connectionPigeonError(from mapped: MappedConnectionError) -> PigeonError {
        return makeError(
            code: mapped.code,
            message: mapped.message,
            details: mapped.details
        )
    }

    static func connectionPigeonError(_ error: Error?) -> PigeonError {
        return connectionPigeonError(from: mapConnectionError(error))
    }

    // POSIX codes indicating the Spotify app socket is refused, broken, or
    // unreachable (not transient idle/background resets like ECONNRESET).
    private static let terminalPosixCodes: Set<Int> = [
        Int(ECONNREFUSED),
        Int(EPIPE),
        Int(EHOSTDOWN),
        Int(EHOSTUNREACH),
    ]

    private static let maxErrorChainDepth = 8

    private static func errorChain(_ error: NSError) -> [NSError] {
        var chain: [NSError] = []
        var current: NSError? = error
        while let err = current, chain.count < maxErrorChainDepth {
            chain.append(err)
            current = err.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        return chain
    }

    private static func combinedDescription(_ error: NSError) -> String {
        return [
            error.domain,
            error.localizedDescription,
            error.localizedFailureReason ?? "",
        ].joined(separator: " ").lowercased()
    }

    private static func isTerminalSocketOrAppError(_ error: NSError) -> Bool {
        for err in errorChain(error) {
            if err.domain == NSPOSIXErrorDomain && terminalPosixCodes.contains(err.code) {
                return true
            }
            let combined = combinedDescription(err)
            if combined.contains("so_error") ||
                combined.contains("socket error") ||
                combined.contains("econnrefused") ||
                combined.contains("connection refused") ||
                combined.contains("broken pipe") ||
                combined.contains("epipe") ||
                combined.contains("background wakeup") ||
                combined.contains("spotify app terminated") ||
                combined.contains("app terminated") ||
                combined.contains("spotify app is not running") ||
                combined.contains("app is not running") {
                return true
            }
        }
        return false
    }

    private static func isAuthenticationConnectionError(_ error: NSError) -> Bool {
        for err in errorChain(error) {
            let combined = combinedDescription(err)
            if combined.contains("access token") ||
                combined.contains("unauthorized") ||
                combined.contains("authentication") ||
                combined.contains("not logged in") {
                return true
            }
        }
        return false
    }

    private static func formatErrorChain(_ error: NSError) -> String {
        return errorChain(error)
            .map { "\($0.domain) (\($0.code)): \($0.localizedDescription)" }
            .joined(separator: " -> ")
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
