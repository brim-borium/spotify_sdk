import AuthenticationServices
import Flutter
import SpotifyiOS
import XCTest
@testable import spotify_sdk_ios

final class SpotifyAuthAndPlayerTests: XCTestCase {
    // MARK: - AuthHandler.validateSwapTokenArguments

    func testValidateSwapTokenArgumentsRejectsMissingArguments() {
        let result = AuthHandler.validateSwapTokenArguments(nil)
        guard case .invalid(let error) = result else {
            return XCTFail("Expected failure for nil arguments")
        }
        XCTAssertEqual(error.code, SpotifyErrorCode.authenticationError)
    }

    func testValidateSwapTokenArgumentsRejectsEmptyClientId() {
        let result = AuthHandler.validateSwapTokenArguments([
            SpotifySdkConstants.paramClientId: "   ",
            SpotifySdkConstants.paramRedirectUrl: "spotify-sdk://auth",
        ])
        guard case .invalid(let error) = result else {
            return XCTFail("Expected failure for blank clientId")
        }
        XCTAssertEqual(error.code, SpotifyErrorCode.authenticationError)
    }

    func testValidateSwapTokenArgumentsRejectsMissingOrInvalidRedirectUrl() {
        let missingResult = AuthHandler.validateSwapTokenArguments([
            SpotifySdkConstants.paramClientId: "client_123",
        ])
        guard case .invalid(let missingErr) = missingResult else {
            return XCTFail("Expected failure for missing redirectUrl")
        }
        XCTAssertEqual(missingErr.code, SpotifyErrorCode.authenticationError)

        let invalidResult = AuthHandler.validateSwapTokenArguments([
            SpotifySdkConstants.paramClientId: "client_123",
            SpotifySdkConstants.paramRedirectUrl: "not a valid url",
        ])
        guard case .invalid(let invalidErr) = invalidResult else {
            return XCTFail("Expected failure for invalid redirectUrl")
        }
        XCTAssertEqual(invalidErr.code, SpotifyErrorCode.authenticationError)
    }

    func testValidateSwapTokenArgumentsRejectsInvalidTokenSwapUrl() {
        let result = AuthHandler.validateSwapTokenArguments([
            SpotifySdkConstants.paramClientId: "client_123",
            SpotifySdkConstants.paramRedirectUrl: "spotify-sdk://auth",
            SpotifySdkConstants.paramTokenSwapUrl: "not-a-url",
        ])
        guard case .invalid(let error) = result else {
            return XCTFail("Expected failure for invalid tokenSwapUrl")
        }
        XCTAssertEqual(error.code, SpotifyErrorCode.authenticationError)
    }

    func testValidateSwapTokenArgumentsAcceptsValidParametersAndNormalizesScopes() {
        let result = AuthHandler.validateSwapTokenArguments([
            SpotifySdkConstants.paramClientId: "client_123",
            SpotifySdkConstants.paramRedirectUrl: "spotify-sdk://auth",
            SpotifySdkConstants.paramTokenSwapUrl: "https://example.com/swap",
            SpotifySdkConstants.paramScope: "app-remote-control, user-read-email , playlist-read-private",
        ])
        guard case .valid(let request) = result else {
            return XCTFail("Expected success for valid arguments")
        }
        XCTAssertEqual(request.clientId, "client_123")
        XCTAssertEqual(request.redirectURL.absoluteString, "spotify-sdk://auth")
        XCTAssertEqual(request.tokenSwapURL?.absoluteString, "https://example.com/swap")
        XCTAssertEqual(
            request.rawScope,
            "app-remote-control user-read-email playlist-read-private"
        )
    }

    func testNormalizeRawScopeHandlesEmptyAndWhitespaceStrings() {
        XCTAssertEqual(AuthHandler.normalizeRawScope(nil), "")
        XCTAssertEqual(AuthHandler.normalizeRawScope(""), "")
        XCTAssertEqual(AuthHandler.normalizeRawScope(" ,  , "), "")
        XCTAssertEqual(
            AuthHandler.normalizeRawScope("user-read-private streaming"),
            "user-read-private streaming"
        )
    }

    // MARK: - SPTSessionManagerDelegate & Error Mapping

    func testSessionManagerDelegateReturnsRawCodeWithoutSwapping() {
        let remoteManager = RemoteManager()
        let authHandler = AuthHandler(remoteManager: remoteManager)
        let config = SPTConfiguration(
            clientID: "client_123",
            redirectURL: URL(string: "spotify-sdk://auth")!
        )
        let manager = SPTSessionManager(configuration: config, delegate: authHandler)

        var receivedResult: Any?
        authHandler.setPendingSwapTokenResultForTesting { value in
            receivedResult = value
        }
        XCTAssertTrue(authHandler.hasPendingSwapToken)

        let shouldAutoSwap = authHandler.sessionManager(
            manager: manager,
            shouldRequestAccessTokenWith: "oauth_code_xyz"
        )

        XCTAssertFalse(shouldAutoSwap)
        XCTAssertEqual(receivedResult as? String, "oauth_code_xyz")
        XCTAssertFalse(authHandler.hasPendingSwapToken)
    }

    func testSessionManagerDelegateMapsFailureAndClearsPendingResult() {
        let remoteManager = RemoteManager()
        let authHandler = AuthHandler(remoteManager: remoteManager)
        let config = SPTConfiguration(
            clientID: "client_123",
            redirectURL: URL(string: "spotify-sdk://auth")!
        )
        let manager = SPTSessionManager(configuration: config, delegate: authHandler)

        var receivedResult: Any?
        authHandler.setPendingSwapTokenResultForTesting { value in
            receivedResult = value
        }

        let cancelError = NSError(
            domain: ASWebAuthenticationSessionErrorDomain,
            code: ASWebAuthenticationSessionError.canceledLogin.rawValue,
            userInfo: [NSLocalizedDescriptionKey: "The operation couldn’t be completed."]
        )
        authHandler.sessionManager(manager: manager, didFailWith: cancelError)

        let flutterError = receivedResult as? FlutterError
        XCTAssertNotNil(flutterError)
        XCTAssertEqual(flutterError?.code, SpotifyErrorCode.authenticationCancelled)
        XCTAssertFalse(authHandler.hasPendingSwapToken)
    }

    func testSessionManagerErrorMappingDistinguishesCancellationFromAuthError() {
        let accessDenied = NSError(
            domain: SPTLoginErrorDomain,
            code: Int(SPTErrorCode.authorizationFailed.rawValue),
            userInfo: [NSLocalizedDescriptionKey: "Authorization failed: access_denied"]
        )
        let cancelled = SpotifyErrorMapper.sessionManagerError(accessDenied)
        XCTAssertEqual(cancelled.code, SpotifyErrorCode.authenticationCancelled)

        let genericError = NSError(
            domain: SPTLoginErrorDomain,
            code: Int(SPTErrorCode.authorizationFailed.rawValue),
            userInfo: [NSLocalizedDescriptionKey: "Invalid client ID"]
        )
        let authErr = SpotifyErrorMapper.sessionManagerError(genericError)
        XCTAssertEqual(authErr.code, SpotifyErrorCode.authenticationTokenError)
        XCTAssertEqual(authErr.message, "Invalid client ID")
    }

    func testSessionManagerConfigurationAlwaysSetsTokenSwapURL() {
        let withoutSwap = SwapTokenRequest(
            clientId: "client_123",
            redirectURL: URL(string: "spotify-sdk://auth")!,
            tokenSwapURL: nil,
            rawScope: ""
        )
        let defaultConfig = AuthHandler.makeSessionConfiguration(for: withoutSwap)
        XCTAssertEqual(
            defaultConfig.tokenSwapURL,
            AuthHandler.defaultTokenSwapPlaceholderURL
        )

        let customSwapURL = URL(string: "https://example.com/swap")!
        let withSwap = SwapTokenRequest(
            clientId: "client_123",
            redirectURL: URL(string: "spotify-sdk://auth")!,
            tokenSwapURL: customSwapURL,
            rawScope: ""
        )
        let customConfig = AuthHandler.makeSessionConfiguration(for: withSwap)
        XCTAssertEqual(customConfig.tokenSwapURL, customSwapURL)
    }

    func testHandleSwapTokenCallbackURLMapsAccessDeniedToCancellation() {
        let remoteManager = RemoteManager()
        let authHandler = AuthHandler(remoteManager: remoteManager)
        let redirectURL = URL(string: "spotify-sdk://auth")!

        var receivedResult: Any?
        authHandler.setPendingSwapTokenResultForTesting(redirectURL: redirectURL) { value in
            receivedResult = value
        }

        let handled = authHandler.handleSwapTokenCallbackURL(
            URL(string: "spotify-sdk://auth?error=access_denied")!
        )

        XCTAssertTrue(handled)
        XCTAssertFalse(authHandler.hasPendingSwapToken)
        let flutterError = receivedResult as? FlutterError
        XCTAssertEqual(flutterError?.code, SpotifyErrorCode.authenticationCancelled)
    }

    func testHandleSwapTokenCallbackURLMapsOtherOAuthErrorsAndIgnoresUnrelatedURLs() {
        let remoteManager = RemoteManager()
        let authHandler = AuthHandler(remoteManager: remoteManager)
        let redirectURL = URL(string: "spotify-sdk://auth")!

        var receivedResult: Any?
        authHandler.setPendingSwapTokenResultForTesting(redirectURL: redirectURL) { value in
            receivedResult = value
        }

        let unrelatedHandled = authHandler.handleSwapTokenCallbackURL(
            URL(string: "other-scheme://host?error=access_denied")!
        )
        XCTAssertFalse(unrelatedHandled)
        XCTAssertTrue(authHandler.hasPendingSwapToken)
        XCTAssertNil(receivedResult)

        let errorHandled = authHandler.handleSwapTokenCallbackURL(
            URL(string: "spotify-sdk://auth?error=invalid_scope&error_description=Bad%20scope")!
        )
        XCTAssertTrue(errorHandled)
        XCTAssertFalse(authHandler.hasPendingSwapToken)
        let flutterError = receivedResult as? FlutterError
        XCTAssertEqual(flutterError?.code, SpotifyErrorCode.authenticationTokenError)
        XCTAssertEqual(flutterError?.message, "Bad scope")
    }

    // MARK: - PodcastPlaybackSpeedMapper & PlayerHandler.setPodcastPlaybackSpeed

    func testPodcastPlaybackSpeedMapperMapsAllSupportedSpeeds() {
        let expected: [(Int, Double)] = [
            (50, 0.5),
            (80, 0.8),
            (100, 1.0),
            (120, 1.2),
            (150, 1.5),
            (200, 2.0),
            (300, 3.0),
        ]

        for (raw, multiplier) in expected {
            let fromInt = PodcastPlaybackSpeedMapper.resolve(from: raw)
            XCTAssertNotNil(fromInt, "Expected speed for \(raw)")
            XCTAssertEqual(fromInt?.value.doubleValue ?? -1, multiplier, accuracy: 0.0001)

            let fromNumber = PodcastPlaybackSpeedMapper.resolve(from: NSNumber(value: Double(raw)))
            XCTAssertNotNil(fromNumber, "Expected speed for NSNumber(\(raw))")
            XCTAssertEqual(fromNumber?.value.doubleValue ?? -1, multiplier, accuracy: 0.0001)
        }
    }

    func testPodcastPlaybackSpeedMapperRejectsInvalidValues() {
        XCTAssertNil(PodcastPlaybackSpeedMapper.resolve(from: nil))
        XCTAssertNil(PodcastPlaybackSpeedMapper.resolve(from: 0))
        XCTAssertNil(PodcastPlaybackSpeedMapper.resolve(from: 75))
        XCTAssertNil(PodcastPlaybackSpeedMapper.resolve(from: 400))
        XCTAssertNil(PodcastPlaybackSpeedMapper.resolve(from: 100.5))
        XCTAssertNil(PodcastPlaybackSpeedMapper.resolve(from: true))
        XCTAssertNil(PodcastPlaybackSpeedMapper.resolve(from: "150"))
    }

    func testSetPodcastPlaybackSpeedValidatesArgumentsAndConnectionState() {
        let remoteManager = RemoteManager()
        let playerHandler = PlayerHandler(remoteManager: remoteManager)

        var missingResult: Any?
        playerHandler.setPodcastPlaybackSpeed(
            call: FlutterMethodCall(
                methodName: SpotifySdkConstants.methodSetPodcastPlaybackSpeed,
                arguments: nil
            )
        ) { missingResult = $0 }
        XCTAssertEqual(
            (missingResult as? FlutterError)?.code,
            SpotifyErrorCode.setPodcastPlaybackSpeedError
        )

        var invalidResult: Any?
        playerHandler.setPodcastPlaybackSpeed(
            call: FlutterMethodCall(
                methodName: SpotifySdkConstants.methodSetPodcastPlaybackSpeed,
                arguments: [SpotifySdkConstants.paramPodcastPlaybackSpeed: 999]
            )
        ) { invalidResult = $0 }
        XCTAssertEqual(
            (invalidResult as? FlutterError)?.code,
            SpotifyErrorCode.setPodcastPlaybackSpeedError
        )

        var disconnectedResult: Any?
        playerHandler.setPodcastPlaybackSpeed(
            call: FlutterMethodCall(
                methodName: SpotifySdkConstants.methodSetPodcastPlaybackSpeed,
                arguments: [SpotifySdkConstants.paramPodcastPlaybackSpeed: 150]
            )
        ) { disconnectedResult = $0 }
        XCTAssertEqual(
            (disconnectedResult as? FlutterError)?.code,
            SpotifyErrorCode.spotifyAppRemoteNull
        )
    }
}
