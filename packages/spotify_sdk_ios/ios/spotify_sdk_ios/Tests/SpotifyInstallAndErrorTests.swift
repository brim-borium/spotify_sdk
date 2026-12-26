import XCTest
@testable import spotify_sdk_ios

final class SpotifyInstallAndErrorTests: XCTestCase {
    // MARK: - SpotifyInstallChecker.resolveInstallState

    func testSpotifySchemeDeclaredAndOpenableReturnsInstalled() {
        var queriedURLs: [String] = []
        let state = SpotifyInstallChecker.resolveInstallState(
            queriedSchemes: ["spotify"]
        ) { url in
            queriedURLs.append(url.absoluteString)
            return url.scheme == "spotify"
        }

        XCTAssertEqual(state, .installed)
        XCTAssertEqual(queriedURLs, ["spotify:"])
    }

    func testSpotifySchemeDeclaredAndNotOpenableReturnsNotInstalled() {
        let state = SpotifyInstallChecker.resolveInstallState(
            queriedSchemes: ["spotify"]
        ) { _ in false }

        XCTAssertEqual(state, .notInstalled)
    }

    func testSpotifyActionSchemeOnlyDeclaredAndOpenableReturnsInstalled() {
        let state = SpotifyInstallChecker.resolveInstallState(
            queriedSchemes: ["spotify-action"]
        ) { url in
            url.scheme == "spotify-action"
        }

        XCTAssertEqual(state, .installed)
    }

    func testBothSchemesDeclaredChecksSpotifyAndFallsBackWithoutFalseNegative() {
        var queriedURLs: [String] = []
        let state = SpotifyInstallChecker.resolveInstallState(
            queriedSchemes: ["spotify-action", "spotify"]
        ) { url in
            queriedURLs.append(url.absoluteString)
            return url.scheme == "spotify-action"
        }

        XCTAssertEqual(state, .installed)
        XCTAssertEqual(queriedURLs, ["spotify:", "spotify-action:"])
    }

    func testBothSchemesDeclaredWhenOnlySpotifyOpenableReturnsInstalled() {
        var queriedURLs: [String] = []
        let state = SpotifyInstallChecker.resolveInstallState(
            queriedSchemes: ["spotify-action", "spotify"]
        ) { url in
            queriedURLs.append(url.absoluteString)
            return url.scheme == "spotify"
        }

        XCTAssertEqual(state, .installed)
        XCTAssertEqual(queriedURLs, ["spotify:"])
    }

    func testBothSchemesDeclaredWhenNeitherOpenableReturnsNotInstalled() {
        var queriedURLs: [String] = []
        let state = SpotifyInstallChecker.resolveInstallState(
            queriedSchemes: ["spotify-action", "spotify"]
        ) { url in
            queriedURLs.append(url.absoluteString)
            return false
        }

        XCTAssertEqual(state, .notInstalled)
        XCTAssertEqual(queriedURLs, ["spotify:", "spotify-action:"])
    }

    func testMissingOrEmptyQuerySchemesReturnsUnknownWithoutCallingCanOpenURL() {
        var called = false
        let nilState = SpotifyInstallChecker.resolveInstallState(
            queriedSchemes: nil
        ) { _ in
            called = true
            return false
        }
        let emptyState = SpotifyInstallChecker.resolveInstallState(
            queriedSchemes: []
        ) { _ in
            called = true
            return false
        }
        let unrelatedState = SpotifyInstallChecker.resolveInstallState(
            queriedSchemes: ["fbapi", "whatsapp"]
        ) { _ in
            called = true
            return false
        }

        XCTAssertEqual(nilState, .unknownMissingQueryScheme)
        XCTAssertEqual(emptyState, .unknownMissingQueryScheme)
        XCTAssertEqual(unrelatedState, .unknownMissingQueryScheme)
        XCTAssertFalse(called)
    }

    func testSpotifyBeyondApple50SchemeLimitReturnsUnknown() {
        let schemes = (0..<50).map { "scheme-\($0)" } + ["spotify"]
        var called = false
        let state = SpotifyInstallChecker.resolveInstallState(
            queriedSchemes: schemes
        ) { _ in
            called = true
            return false
        }

        XCTAssertEqual(state, .unknownMissingQueryScheme)
        XCTAssertFalse(called)
    }

    func testSpotifyAt50thSlotWithinLimitIsEvaluated() {
        let schemes = (0..<49).map { "scheme-\($0)" } + ["spotify"]
        let state = SpotifyInstallChecker.resolveInstallState(
            queriedSchemes: schemes
        ) { _ in false }

        XCTAssertEqual(state, .notInstalled)
    }

    func testMixedCaseSchemeReturnsInstalledWhenOpenableAndUnknownWhenFalse() {
        let installedState = SpotifyInstallChecker.resolveInstallState(
            queriedSchemes: ["Spotify"]
        ) { _ in true }
        let unknownState = SpotifyInstallChecker.resolveInstallState(
            queriedSchemes: ["Spotify"]
        ) { _ in false }

        XCTAssertEqual(installedState, .installed)
        XCTAssertEqual(unknownState, .unknownMissingQueryScheme)
    }

    // MARK: - SpotifyErrorMapper.authorizationLaunchError

    func testAuthorizationLaunchErrorForNotInstalled() {
        let error = SpotifyErrorMapper.authorizationLaunchError(for: .notInstalled)

        XCTAssertEqual(error.code, SpotifyErrorCode.spotifyNotInstalled)
        XCTAssertEqual(error.message, "Spotify app is not installed")
        XCTAssertNil(error.details)
    }

    func testAuthorizationLaunchErrorForInstalled() {
        let error = SpotifyErrorMapper.authorizationLaunchError(for: .installed)

        XCTAssertEqual(error.code, SpotifyErrorCode.authorizationFailed)
        XCTAssertEqual(
            error.message,
            "Spotify authorization failed: unable to open the Spotify app for authorization"
        )
        XCTAssertNil(error.details)
    }

    func testAuthorizationLaunchErrorForUnknownMissingQueryScheme() {
        let error = SpotifyErrorMapper.authorizationLaunchError(for: .unknownMissingQueryScheme)

        XCTAssertEqual(error.code, SpotifyErrorCode.authorizationFailed)
        XCTAssertTrue(error.message?.contains("LSApplicationQueriesSchemes") == true)
        XCTAssertNotNil(error.details)
    }

    // MARK: - SpotifyErrorMapper.mapConnectionError

    func testMapConnectionErrorClassifiesPosixSocketRefusedAsTerminated() {
        let socketError = NSError(
            domain: NSPOSIXErrorDomain,
            code: Int(ECONNREFUSED),
            userInfo: [NSLocalizedDescriptionKey: "Connection refused"]
        )
        let wrappedError = NSError(
            domain: "com.spotify.app-remote",
            code: -1000,
            userInfo: [
                NSLocalizedDescriptionKey: "Stream error",
                NSUnderlyingErrorKey: socketError,
            ]
        )

        let mapped = SpotifyErrorMapper.mapConnectionError(wrappedError)
        XCTAssertEqual(mapped.code, SpotifyErrorCode.connectionTerminated)
        XCTAssertTrue(mapped.isTerminal)
        XCTAssertTrue(mapped.details?.contains("NSPOSIXErrorDomain") == true)
    }

    func testMapConnectionErrorClassifiesSocketSOErrorDescriptionAsTerminated() {
        let soError = NSError(
            domain: "com.spotify.app-remote.transport",
            code: -2000,
            userInfo: [
                NSLocalizedDescriptionKey: "The operation couldn't be completed. (Socket SO_ERROR)"
            ]
        )

        let mapped = SpotifyErrorMapper.mapConnectionError(soError)
        XCTAssertEqual(mapped.code, SpotifyErrorCode.connectionTerminated)
        XCTAssertTrue(mapped.isTerminal)

        let pigeonError = SpotifyErrorMapper.connectionPigeonError(soError)
        XCTAssertEqual(pigeonError.code, SpotifyErrorCode.connectionTerminated)
    }

    func testMapConnectionErrorClassifiesAuthFailureAsAuthenticationError() {
        let authError = NSError(
            domain: "com.spotify.app-remote",
            code: -1001,
            userInfo: [NSLocalizedDescriptionKey: "Invalid access token"]
        )

        let mapped = SpotifyErrorMapper.mapConnectionError(authError)
        XCTAssertEqual(mapped.code, SpotifyErrorCode.authenticationError)
        XCTAssertTrue(mapped.isTerminal)
    }

    func testMapConnectionErrorMapsGenericFailureToTypedConnectionCode() {
        let genericError = NSError(
            domain: "com.spotify.app-remote",
            code: -9999,
            userInfo: [NSLocalizedDescriptionKey: "Transient IPC timeout"]
        )

        let mapped = SpotifyErrorMapper.mapConnectionError(genericError)
        XCTAssertEqual(mapped.code, SpotifyErrorCode.errorConnection)
        XCTAssertFalse(mapped.isTerminal)
        XCTAssertTrue(mapped.details?.contains("-9999") == true)
    }

    func testMapConnectionErrorTreatsIdleSocketResetsAndGenericStreamErrorAsTransient() {
        let transientCodes: [Int32] = [ECONNRESET, ENOTCONN, ECONNABORTED]
        for posixCode in transientCodes {
            let err = NSError(
                domain: NSPOSIXErrorDomain,
                code: Int(posixCode),
                userInfo: [NSLocalizedDescriptionKey: "Connection reset by peer"]
            )
            let mapped = SpotifyErrorMapper.mapConnectionError(err)
            XCTAssertEqual(
                mapped.code,
                SpotifyErrorCode.errorConnection,
                "Expected POSIX code \(posixCode) to be retryable"
            )
            XCTAssertFalse(mapped.isTerminal)
        }

        let genericStreamError = NSError(
            domain: "com.spotify.app-remote",
            code: -1000,
            userInfo: [NSLocalizedDescriptionKey: "Stream error"]
        )
        let mappedStream = SpotifyErrorMapper.mapConnectionError(genericStreamError)
        XCTAssertEqual(mappedStream.code, SpotifyErrorCode.errorConnection)
        XCTAssertFalse(mappedStream.isTerminal)
    }
}
