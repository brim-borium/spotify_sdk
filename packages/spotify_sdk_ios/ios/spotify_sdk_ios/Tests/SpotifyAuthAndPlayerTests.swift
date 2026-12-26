import AuthenticationServices
import CoreGraphics
import Flutter
import SpotifyiOS
import XCTest
@testable import spotify_sdk_ios

final class SpotifyAuthAndPlayerTests: XCTestCase {
    // MARK: - AuthHandler.validatePkceAuthRequest & Silent PKCE (ASWebAuthenticationSession)

    private func makePkceRequest(
        clientId: String = "client_123",
        redirectUrl: String = "spotify-sdk://auth",
        authorizationUrl: String = "https://accounts.spotify.com/authorize?client_id=client_123&response_type=code",
        prefersEphemeralSession: Bool = false
    ) -> PkceAuthRequestDto {
        return PkceAuthRequestDto(
            clientId: clientId,
            redirectUrl: redirectUrl,
            codeVerifier: "verifier_value",
            codeChallenge: "challenge_value",
            state: "csrf_state",
            authorizationUrl: authorizationUrl,
            scope: "user-read-email",
            showDialog: false,
            prefersEphemeralSession: prefersEphemeralSession
        )
    }

    func testParseAdditionalScopesSplitsCommasAndWhitespace() {
        XCTAssertNil(AuthHandler.parseAdditionalScopes(nil))
        XCTAssertNil(AuthHandler.parseAdditionalScopes("  , \n\t "))
        XCTAssertEqual(
            AuthHandler.parseAdditionalScopes("app-remote-control, user-modify-playback-state"),
            ["app-remote-control", "user-modify-playback-state"]
        )
        XCTAssertEqual(
            AuthHandler.parseAdditionalScopes("app-remote-control user-read-playback-state\nuser-library-read"),
            ["app-remote-control", "user-read-playback-state", "user-library-read"]
        )
    }

    func testValidatePkceAuthRequestRejectsInvalidInputs() {
        let blankClient = AuthHandler.validatePkceAuthRequest(makePkceRequest(clientId: "   "))
        guard case .invalid(let blankClientErr) = blankClient else {
            return XCTFail("Expected failure for blank clientId")
        }
        XCTAssertEqual(blankClientErr.code, SpotifyErrorCode.authenticationError)

        let nonHttpsAuth = AuthHandler.validatePkceAuthRequest(
            makePkceRequest(authorizationUrl: "http://accounts.spotify.com/authorize")
        )
        guard case .invalid(let nonHttpsErr) = nonHttpsAuth else {
            return XCTFail("Expected failure for non-https authorizationUrl")
        }
        XCTAssertEqual(nonHttpsErr.code, SpotifyErrorCode.authenticationError)

        let insecureHttpRedirect = AuthHandler.validatePkceAuthRequest(
            makePkceRequest(redirectUrl: "http://example.com/callback")
        )
        guard case .invalid(let httpRedirectErr) = insecureHttpRedirect else {
            return XCTFail("Expected failure for insecure http redirectUrl")
        }
        XCTAssertEqual(httpRedirectErr.code, SpotifyErrorCode.authenticationError)

        let httpsOnOlderIos = AuthHandler.validatePkceAuthRequest(
            makePkceRequest(redirectUrl: "https://example.com/callback"),
            supportsHttpsCallback: false
        )
        guard case .invalid(let olderIosErr) = httpsOnOlderIos else {
            return XCTFail("Expected failure for https callback on iOS < 17.4")
        }
        XCTAssertEqual(olderIosErr.code, SpotifyErrorCode.authenticationError)
    }

    func testValidatePkceAuthRequestAcceptsCustomSchemeAndIos174HttpsUniversalLink() {
        let customResult = AuthHandler.validatePkceAuthRequest(
            makePkceRequest(redirectUrl: "spotify-sdk://auth", prefersEphemeralSession: true),
            supportsHttpsCallback: false
        )
        guard case .valid(let customReq) = customResult else {
            return XCTFail("Expected valid custom scheme request")
        }
        XCTAssertEqual(customReq.callbackMode, .customScheme("spotify-sdk"))
        XCTAssertTrue(customReq.prefersEphemeralSession)

        let httpsResult = AuthHandler.validatePkceAuthRequest(
            makePkceRequest(redirectUrl: "https://example.com/spotify/callback"),
            supportsHttpsCallback: true
        )
        guard case .valid(let httpsReq) = httpsResult else {
            return XCTFail("Expected valid https universal link request on iOS 17.4+")
        }
        XCTAssertEqual(httpsReq.callbackMode, .https(host: "example.com", path: "/spotify/callback"))
    }

    func testAuthorizePkceReturnsCallbackUrlWithoutTriggeringAppRemote() {
        let remoteManager = RemoteManager()
        var capturedRequest: PkceAuthRequest?
        let authHandler = AuthHandler(
            remoteManager: remoteManager,
            webAuthSessionLauncher: { request, completion in
                capturedRequest = request
                completion(
                    URL(string: "spotify-sdk://auth?code=ios_silent_code&state=csrf_state"),
                    nil
                )
                return {}
            }
        )

        var receivedResult: Result<PkceAuthResultDto, Error>?
        authHandler.authorizePkce(request: makePkceRequest()) { receivedResult = $0 }

        XCTAssertNotNil(capturedRequest)
        XCTAssertNil(remoteManager.appRemote)
        XCTAssertFalse(authHandler.hasPendingPkceAuth)
        guard case .success(let dto) = receivedResult else {
            return XCTFail("Expected PkceAuthResultDto success")
        }
        XCTAssertEqual(
            dto.callbackUrl,
            "spotify-sdk://auth?code=ios_silent_code&state=csrf_state"
        )
    }

    func testAuthorizePkceMapsCancellationErrorAndStartFailure() {
        let remoteManager = RemoteManager()

        // User cancelled login
        let cancelledHandler = AuthHandler(
            remoteManager: remoteManager,
            webAuthSessionLauncher: { _, completion in
                let cancelError = NSError(
                    domain: ASWebAuthenticationSessionErrorDomain,
                    code: ASWebAuthenticationSessionError.canceledLogin.rawValue,
                    userInfo: [NSLocalizedDescriptionKey: "Cancelled"]
                )
                completion(nil, cancelError)
                return {}
            }
        )
        var cancelledResult: Result<PkceAuthResultDto, Error>?
        cancelledHandler.authorizePkce(request: makePkceRequest()) { cancelledResult = $0 }
        guard case .failure(let cancelErr) = cancelledResult,
              let cancelPigeon = cancelErr as? PigeonError else {
            return XCTFail("Expected PigeonError on cancel")
        }
        XCTAssertEqual(cancelPigeon.code, SpotifyErrorCode.authenticationCancelled)

        // Session start returned false (launcher returns nil)
        let failedStartHandler = AuthHandler(
            remoteManager: remoteManager,
            webAuthSessionLauncher: { _, _ in nil }
        )
        var startFailResult: Result<PkceAuthResultDto, Error>?
        failedStartHandler.authorizePkce(request: makePkceRequest()) { startFailResult = $0 }
        guard case .failure(let startErr) = startFailResult,
              let startPigeon = startErr as? PigeonError else {
            return XCTFail("Expected PigeonError when session fails to start")
        }
        XCTAssertEqual(startPigeon.code, SpotifyErrorCode.authenticationError)
        XCTAssertFalse(failedStartHandler.hasPendingPkceAuth)
    }

    func testAuthorizePkceSupersedingPendingSessionCancelsFirstRequest() {
        let remoteManager = RemoteManager()
        var firstCancelled = false
        var secondCompletion: ((URL?, Error?) -> Void)?
        var launchCount = 0

        let authHandler = AuthHandler(
            remoteManager: remoteManager,
            webAuthSessionLauncher: { _, completion in
                launchCount += 1
                if launchCount == 1 {
                    return { firstCancelled = true }
                }
                secondCompletion = completion
                return {}
            }
        )

        var firstResult: Result<PkceAuthResultDto, Error>?
        var secondResult: Result<PkceAuthResultDto, Error>?

        authHandler.authorizePkce(request: makePkceRequest()) { firstResult = $0 }
        XCTAssertTrue(authHandler.hasPendingPkceAuth)

        authHandler.authorizePkce(request: makePkceRequest()) { secondResult = $0 }
        XCTAssertTrue(firstCancelled)
        guard case .failure(let firstErr) = firstResult,
              let firstPigeon = firstErr as? PigeonError else {
            return XCTFail("Expected first request to fail with cancellation")
        }
        XCTAssertEqual(firstPigeon.code, SpotifyErrorCode.authenticationCancelled)

        secondCompletion?(URL(string: "spotify-sdk://auth?code=second&state=csrf_state"), nil)
        guard case .success(let secondDto) = secondResult else {
            return XCTFail("Expected second request to succeed")
        }
        XCTAssertEqual(secondDto.callbackUrl, "spotify-sdk://auth?code=second&state=csrf_state")
        XCTAssertFalse(authHandler.hasPendingPkceAuth)
    }

    func testAuthorizePkceSupersedingActiveASWebAuthenticationSessionCancelsBeforeRelease() {
        final class SpyWebAuthSession: ASWebAuthenticationSession {
            let onCancel: () -> Void
            init(onCancel: @escaping () -> Void) {
                self.onCancel = onCancel
                super.init(
                    url: URL(string: "https://accounts.spotify.com/authorize")!,
                    callbackURLScheme: "spotify-sdk",
                    completionHandler: { _, _ in }
                )
            }

            override func cancel() {
                onCancel()
            }
        }

        let remoteManager = RemoteManager()
        var sessionCancelled = false
        let authHandler = AuthHandler(
            remoteManager: remoteManager,
            webAuthSessionLauncher: { _, completion in
                completion(
                    URL(string: "spotify-sdk://auth?code=new_code&state=csrf_state"),
                    nil
                )
                return {}
            }
        )

        var firstResult: Result<PkceAuthResultDto, Error>?
        weak var weakSession: SpyWebAuthSession?
        do {
            let spySession = SpyWebAuthSession {
                sessionCancelled = true
            }
            weakSession = spySession
            authHandler.setActiveWebAuthSessionForTesting(spySession) { firstResult = $0 }
        }
        // Only AuthHandler retains `spySession` now.
        XCTAssertNotNil(weakSession)

        var secondResult: Result<PkceAuthResultDto, Error>?
        authHandler.authorizePkce(request: makePkceRequest()) { secondResult = $0 }

        XCTAssertTrue(
            sessionCancelled,
            "Expected active ASWebAuthenticationSession.cancel() to run before strong reference is released"
        )
        XCTAssertNil(weakSession)
        guard case .failure(let firstErr) = firstResult,
              let firstPigeon = firstErr as? PigeonError else {
            return XCTFail("Expected superseded request to fail with cancellation")
        }
        XCTAssertEqual(firstPigeon.code, SpotifyErrorCode.authenticationCancelled)
        guard case .success(let secondDto) = secondResult else {
            return XCTFail("Expected second request to succeed")
        }
        XCTAssertEqual(secondDto.callbackUrl, "spotify-sdk://auth?code=new_code&state=csrf_state")
    }

    // MARK: - AuthHandler.validateSwapTokenRequest

    func testValidateSwapTokenRequestRejectsEmptyClientId() {
        let result = AuthHandler.validateSwapTokenRequest(
            SwapTokenRequestDto(
                clientId: "   ",
                redirectUrl: "spotify-sdk://auth",
                scope: nil,
                tokenSwapUrl: nil
            )
        )
        guard case .invalid(let error) = result else {
            return XCTFail("Expected failure for blank clientId")
        }
        XCTAssertEqual(error.code, SpotifyErrorCode.authenticationError)
    }

    func testValidateSwapTokenRequestRejectsEmptyOrInvalidRedirectUrl() {
        let emptyResult = AuthHandler.validateSwapTokenRequest(
            SwapTokenRequestDto(
                clientId: "client_123",
                redirectUrl: "   ",
                scope: nil,
                tokenSwapUrl: nil
            )
        )
        guard case .invalid(let emptyErr) = emptyResult else {
            return XCTFail("Expected failure for empty redirectUrl")
        }
        XCTAssertEqual(emptyErr.code, SpotifyErrorCode.authenticationError)

        let invalidResult = AuthHandler.validateSwapTokenRequest(
            SwapTokenRequestDto(
                clientId: "client_123",
                redirectUrl: "not a valid url",
                scope: nil,
                tokenSwapUrl: nil
            )
        )
        guard case .invalid(let invalidErr) = invalidResult else {
            return XCTFail("Expected failure for invalid redirectUrl")
        }
        XCTAssertEqual(invalidErr.code, SpotifyErrorCode.authenticationError)
    }

    func testValidateSwapTokenRequestRejectsInvalidTokenSwapUrl() {
        let result = AuthHandler.validateSwapTokenRequest(
            SwapTokenRequestDto(
                clientId: "client_123",
                redirectUrl: "spotify-sdk://auth",
                scope: nil,
                tokenSwapUrl: "not-a-url"
            )
        )
        guard case .invalid(let error) = result else {
            return XCTFail("Expected failure for invalid tokenSwapUrl")
        }
        XCTAssertEqual(error.code, SpotifyErrorCode.authenticationError)
    }

    func testValidateSwapTokenRequestAcceptsValidParametersAndNormalizesScopes() {
        let result = AuthHandler.validateSwapTokenRequest(
            SwapTokenRequestDto(
                clientId: "client_123",
                redirectUrl: "spotify-sdk://auth",
                scope: "app-remote-control, user-read-email , playlist-read-private",
                tokenSwapUrl: "https://example.com/swap"
            )
        )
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

        var receivedResult: Result<String, Error>?
        authHandler.setPendingSwapTokenCompletionForTesting { value in
            receivedResult = value
        }
        XCTAssertTrue(authHandler.hasPendingSwapToken)

        let shouldAutoSwap = authHandler.sessionManager(
            manager: manager,
            shouldRequestAccessTokenWith: "oauth_code_xyz"
        )

        XCTAssertFalse(shouldAutoSwap)
        guard case .success(let code) = receivedResult else {
            return XCTFail("Expected success with oauth code")
        }
        XCTAssertEqual(code, "oauth_code_xyz")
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

        var receivedResult: Result<String, Error>?
        authHandler.setPendingSwapTokenCompletionForTesting { value in
            receivedResult = value
        }

        let cancelError = NSError(
            domain: ASWebAuthenticationSessionErrorDomain,
            code: ASWebAuthenticationSessionError.canceledLogin.rawValue,
            userInfo: [NSLocalizedDescriptionKey: "The operation couldn’t be completed."]
        )
        authHandler.sessionManager(manager: manager, didFailWith: cancelError)

        guard case .failure(let err) = receivedResult, let pigeonError = err as? PigeonError else {
            return XCTFail("Expected PigeonError failure")
        }
        XCTAssertEqual(pigeonError.code, SpotifyErrorCode.authenticationCancelled)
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

        var receivedResult: Result<String, Error>?
        authHandler.setPendingSwapTokenCompletionForTesting(redirectURL: redirectURL) { value in
            receivedResult = value
        }

        let handled = authHandler.handleSwapTokenCallbackURL(
            URL(string: "spotify-sdk://auth?error=access_denied")!
        )

        XCTAssertTrue(handled)
        XCTAssertFalse(authHandler.hasPendingSwapToken)
        guard case .failure(let err) = receivedResult, let pigeonError = err as? PigeonError else {
            return XCTFail("Expected PigeonError failure")
        }
        XCTAssertEqual(pigeonError.code, SpotifyErrorCode.authenticationCancelled)
    }

    func testHandleSwapTokenCallbackURLMapsOtherOAuthErrorsAndIgnoresUnrelatedURLs() {
        let remoteManager = RemoteManager()
        let authHandler = AuthHandler(remoteManager: remoteManager)
        let redirectURL = URL(string: "spotify-sdk://auth")!

        var receivedResult: Result<String, Error>?
        authHandler.setPendingSwapTokenCompletionForTesting(redirectURL: redirectURL) { value in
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
        guard case .failure(let err) = receivedResult, let pigeonError = err as? PigeonError else {
            return XCTFail("Expected PigeonError failure")
        }
        XCTAssertEqual(pigeonError.code, SpotifyErrorCode.authenticationTokenError)
        XCTAssertEqual(pigeonError.message, "Bad scope")
    }

    // MARK: - PodcastPlaybackSpeedMapper, State & PlayerHandler

    func testPodcastPlaybackSpeedMapperMapsAllSupportedSpeeds() {
        let expected: [(PodcastPlaybackSpeedDto, Double)] = [
            (.speed50, 0.5),
            (.speed80, 0.8),
            (.speed100, 1.0),
            (.speed120, 1.2),
            (.speed150, 1.5),
            (.speed200, 2.0),
            (.speed300, 3.0),
        ]

        for (dto, multiplier) in expected {
            let resolved = PodcastPlaybackSpeedMapper.resolve(dto)
            XCTAssertEqual(resolved.value.doubleValue, multiplier, accuracy: 0.0001)
        }
    }

    func testImageSizeMapsAllDimensions() {
        XCTAssertEqual(State.imageSize(.large), CGSize(width: 720, height: 720))
        XCTAssertEqual(State.imageSize(.medium), CGSize(width: 480, height: 480))
        XCTAssertEqual(State.imageSize(.small), CGSize(width: 360, height: 360))
        XCTAssertEqual(State.imageSize(.xSmall), CGSize(width: 240, height: 240))
        XCTAssertEqual(State.imageSize(.thumbnail), CGSize(width: 144, height: 144))
    }

    func testSetPodcastPlaybackSpeedAndSwitchToLocalDevice() {
        let remoteManager = RemoteManager()
        let playerHandler = PlayerHandler(remoteManager: remoteManager)

        var disconnectedResult: Result<Void, Error>?
        playerHandler.setPodcastPlaybackSpeed(speed: .speed150) { disconnectedResult = $0 }
        guard case .failure(let err) = disconnectedResult, let pigeonError = err as? PigeonError else {
            return XCTFail("Expected PigeonError when disconnected")
        }
        XCTAssertEqual(pigeonError.code, SpotifyErrorCode.spotifyAppRemoteNull)

        var switchResult: Result<Void, Error>?
        playerHandler.switchToLocalDevice { switchResult = $0 }
        guard case .failure(let switchErr) = switchResult, let unimplError = switchErr as? PigeonError else {
            return XCTFail("Expected Unimplemented PigeonError")
        }
        XCTAssertEqual(unimplError.code, SpotifyErrorCode.unimplemented)
    }

    func testConnectionStatusHandlerDetachesActiveAppRemoteOnDisconnectAndFailure() {
        let remoteManager = RemoteManager()
        let config = SPTConfiguration(
            clientID: "client_123",
            redirectURL: URL(string: "spotify-sdk://auth")!
        )
        let activeRemote = SPTAppRemote(configuration: config, logLevel: .none)
        let staleRemote = SPTAppRemote(configuration: config, logLevel: .none)

        remoteManager.attachAppRemote(activeRemote)
        XCTAssertTrue(remoteManager.appRemote === activeRemote)

        // Stale disconnect callback must not detach the newly attached remote.
        remoteManager.connectionStatusHandler.appRemote(staleRemote, didDisconnectWithError: nil)
        XCTAssertTrue(remoteManager.appRemote === activeRemote)

        // Active remote disconnect detaches appRemote cleanly.
        remoteManager.connectionStatusHandler.appRemote(activeRemote, didDisconnectWithError: nil)
        XCTAssertNil(remoteManager.appRemote)

        // Late callbacks after detachAppRemote() sets appRemote = nil must be ignored.
        var lateCompletionCalled = false
        remoteManager.connectionStatusHandler.connectionCompletion = { _ in
            lateCompletionCalled = true
        }
        remoteManager.connectionStatusHandler.appRemoteDidEstablishConnection(activeRemote)
        XCTAssertNil(remoteManager.appRemote)
        XCTAssertFalse(lateCompletionCalled)

        remoteManager.connectionStatusHandler.appRemote(
            activeRemote,
            didFailConnectionAttemptWithError: nil
        )
        XCTAssertNil(remoteManager.appRemote)
        XCTAssertFalse(lateCompletionCalled)
        remoteManager.connectionStatusHandler.connectionCompletion = nil

        // Failed connection attempt on active remote also detaches appRemote.
        remoteManager.attachAppRemote(activeRemote)
        var completionResult: Result<Bool, Error>?
        remoteManager.connectionStatusHandler.connectionCompletion = { completionResult = $0 }
        remoteManager.connectionStatusHandler.appRemote(
            activeRemote,
            didFailConnectionAttemptWithError: nil
        )
        XCTAssertNil(remoteManager.appRemote)
        guard case .failure(let err) = completionResult, let pigeonError = err as? PigeonError else {
            return XCTFail("Expected PigeonError on failed connection attempt")
        }
        XCTAssertEqual(pigeonError.code, SpotifyErrorCode.errorConnection)
    }

    // MARK: - Subscription Deduplication Across Reconnects

    private final class FakeUserAPI: NSObject, SPTAppRemoteUserAPI {
        weak var delegate: SPTAppRemoteUserAPIDelegate?
        var subscribeCount = 0
        var nextSubscribeError: Error?

        func fetchCapabilities(callback: SPTAppRemoteCallback?) {
            callback?(nil, nil)
        }

        func subscribe(toCapabilityChanges callback: SPTAppRemoteCallback?) {
            subscribeCount += 1
            callback?(nextSubscribeError == nil ? NSNumber(value: true) : nil, nextSubscribeError)
        }

        func unsubscribe(toCapabilityChanges callback: SPTAppRemoteCallback?) {
            callback?(NSNumber(value: true), nil)
        }

        func fetchLibraryState(forURI URI: String, callback: @escaping SPTAppRemoteCallback) {
            callback(nil, nil)
        }

        func addItemToLibrary(withURI URI: String, callback: SPTAppRemoteCallback?) {
            callback?(nil, nil)
        }

        func removeItemFromLibrary(withURI URI: String, callback: SPTAppRemoteCallback?) {
            callback?(nil, nil)
        }
    }

    private final class FakePlayerAPI: NSObject, SPTAppRemotePlayerAPI {
        weak var delegate: SPTAppRemotePlayerStateDelegate?
        var subscribeCount = 0
        var nextSubscribeError: Error?

        func play(_ entityIdentifier: String, callback: SPTAppRemoteCallback?) {}
        func play(_ trackUri: String, asRadio: Bool, callback: @escaping SPTAppRemoteCallback) {}
        func play(_ contentItem: SPTAppRemoteContentItem, callback: SPTAppRemoteCallback?) {}
        func play(
            _ contentItem: SPTAppRemoteContentItem,
            skipToTrackIndex index: Int,
            callback: SPTAppRemoteCallback?
        ) {}
        func resume(_ callback: SPTAppRemoteCallback?) {}
        func pause(_ callback: SPTAppRemoteCallback?) {}
        func skip(toNext callback: SPTAppRemoteCallback?) {}
        func skip(toPrevious callback: SPTAppRemoteCallback?) {}
        func seek(toPosition position: Int, callback: SPTAppRemoteCallback?) {}
        func seekForward15Seconds(_ callback: SPTAppRemoteCallback?) {}
        func seekBackward15Seconds(_ callback: SPTAppRemoteCallback?) {}
        func setShuffle(_ shuffle: Bool, callback: SPTAppRemoteCallback?) {}
        func setRepeatMode(
            _ repeatMode: SPTAppRemotePlaybackOptionsRepeatMode,
            callback: SPTAppRemoteCallback?
        ) {}
        func getPlayerState(_ callback: SPTAppRemoteCallback?) {}
        func subscribe(toPlayerState callback: SPTAppRemoteCallback?) {
            subscribeCount += 1
            callback?(nextSubscribeError == nil ? NSNumber(value: true) : nil, nextSubscribeError)
        }
        func unsubscribe(toPlayerState callback: SPTAppRemoteCallback?) {}
        func enqueueTrackUri(_ trackUri: String, callback: SPTAppRemoteCallback?) {}
        func getAvailablePodcastPlaybackSpeeds(_ callback: SPTAppRemoteCallback?) {}
        func getCurrentPodcastPlaybackSpeed(_ callback: SPTAppRemoteCallback?) {}
        func setPodcastPlaybackSpeed(
            _ speed: SPTAppRemotePodcastPlaybackSpeed,
            callback: SPTAppRemoteCallback?
        ) {}
        func getCrossfadeState(_ callback: SPTAppRemoteCallback?) {}
    }

    private final class StubAppRemote: SPTAppRemote {
        let stubUserAPI: FakeUserAPI
        let stubPlayerAPI: FakePlayerAPI

        init(userAPI: FakeUserAPI = FakeUserAPI(), playerAPI: FakePlayerAPI = FakePlayerAPI()) {
            self.stubUserAPI = userAPI
            self.stubPlayerAPI = playerAPI
            let config = SPTConfiguration(
                clientID: "client_123",
                redirectURL: URL(string: "spotify-sdk://auth")!
            )
            let params = SPTAppRemoteConnectionParams(
                accessToken: nil,
                defaultImageSize: .zero,
                imageFormat: .JPEG
            )
            super.init(configuration: config, connectionParameters: params, logLevel: .none)
        }

        override var userAPI: SPTAppRemoteUserAPI? {
            return stubUserAPI
        }

        override var playerAPI: SPTAppRemotePlayerAPI? {
            return stubPlayerAPI
        }
    }

    func testCapabilitiesAndPlayerHandlersDeduplicateSubscriptionsAcrossReconnects() {
        let remote1 = StubAppRemote()
        let remote2 = StubAppRemote()

        // CapabilitiesHandler deduplicates repeated attach for same remote,
        // clears delegate on swap, and re-subscribes cleanly on new remote.
        let capabilitiesHandler = CapabilitiesHandler()
        capabilitiesHandler.setAppRemote(remote1)
        capabilitiesHandler.setAppRemote(remote1)
        XCTAssertEqual(remote1.stubUserAPI.subscribeCount, 1)
        XCTAssertTrue(remote1.stubUserAPI.delegate === capabilitiesHandler)

        capabilitiesHandler.setAppRemote(remote2)
        XCTAssertNil(remote1.stubUserAPI.delegate)
        XCTAssertEqual(remote2.stubUserAPI.subscribeCount, 1)
        XCTAssertTrue(remote2.stubUserAPI.delegate === capabilitiesHandler)

        capabilitiesHandler.setAppRemote(nil)
        XCTAssertNil(remote2.stubUserAPI.delegate)

        // PlayerSubscriptionHandler deduplicates when listening + attaching,
        // clears old delegate on swap, and re-subscribes cleanly on new remote.
        let playerDelegate = PlayerDelegate()
        let playerHandler = PlayerSubscriptionHandler<PlayerStateDto>(
            playerDelegate: playerDelegate,
            sinkKeyPath: \.playerStateSink
        )
        let cancelListen = playerHandler.startListeningForTesting()

        playerHandler.setAppRemote(remote1)
        playerHandler.setAppRemote(remote1)
        XCTAssertEqual(remote1.stubPlayerAPI.subscribeCount, 1)
        XCTAssertTrue(remote1.stubPlayerAPI.delegate === playerDelegate)

        playerHandler.setAppRemote(remote2)
        XCTAssertNil(remote1.stubPlayerAPI.delegate)
        XCTAssertEqual(remote2.stubPlayerAPI.subscribeCount, 1)
        XCTAssertTrue(remote2.stubPlayerAPI.delegate === playerDelegate)

        cancelListen()
        playerHandler.setAppRemote(nil)
        XCTAssertNil(remote2.stubPlayerAPI.delegate)
    }

    // MARK: - ContentApi (State mapping, pagination slicing, cache & disconnected errors)

    private final class FakeContentItem: NSObject, SPTAppRemoteContentItem {
        let title: String?
        let subtitle: String?
        let contentDescription: String?
        let identifier: String
        let uri: String
        let isAvailableOffline: Bool
        let isPlayable: Bool
        let isContainer: Bool
        let isPinned: Bool = false
        let children: [SPTAppRemoteContentItem]? = nil
        let imageIdentifier: String

        init(
            id: String,
            uri: String,
            imageIdentifier: String = "spotify:image:test",
            title: String? = "Mix",
            subtitle: String? = "Subtitle",
            contentDescription: String? = "Desc",
            isAvailableOffline: Bool = true,
            isPlayable: Bool = true,
            isContainer: Bool = true
        ) {
            self.identifier = id
            self.uri = uri
            self.imageIdentifier = imageIdentifier
            self.title = title
            self.subtitle = subtitle
            self.contentDescription = contentDescription
            self.isAvailableOffline = isAvailableOffline
            self.isPlayable = isPlayable
            self.isContainer = isContainer
            super.init()
        }
    }

    func testStateMapsContentTypesAndContentItemDto() {
        XCTAssertEqual(State.sdkContentType(.defaultType), SPTAppRemoteContentTypeDefault)
        XCTAssertEqual(State.sdkContentType(.navigation), SPTAppRemoteContentTypeNavigation)
        XCTAssertEqual(State.sdkContentType(.fitness), SPTAppRemoteContentTypeFitness)
        XCTAssertEqual(State.sdkContentType(.gaming), SPTAppRemoteContentTypeGaming)
        XCTAssertEqual(State.sdkContentType(.automotive), SPTAppRemoteContentTypeDefault)
        XCTAssertEqual(State.sdkContentType(.wake), SPTAppRemoteContentTypeDefault)
        XCTAssertEqual(State.sdkContentType(.sleep), SPTAppRemoteContentTypeDefault)

        let fakeItem = FakeContentItem(
            id: "cid_1",
            uri: "spotify:playlist:abc",
            imageIdentifier: "img_123",
            title: "Daily Mix",
            subtitle: "For You",
            contentDescription: "Personalized",
            isAvailableOffline: true,
            isPlayable: true,
            isContainer: true
        )
        let dto = State.contentItemDto(fakeItem)
        XCTAssertEqual(dto.id, "cid_1")
        XCTAssertEqual(dto.uri, "spotify:playlist:abc")
        XCTAssertEqual(dto.imageUri, "img_123")
        XCTAssertEqual(dto.title, "Daily Mix")
        XCTAssertEqual(dto.subtitle, "For You")
        XCTAssertEqual(dto.contentDescription, "Personalized")
        XCTAssertTrue(dto.isAvailableOffline)
        XCTAssertTrue(dto.playable)
        XCTAssertTrue(dto.hasChildren)
    }

    func testContentHandlerCacheSlicingAndDisconnectedErrors() {
        let remoteManager = RemoteManager()
        let contentHandler = ContentHandler(remoteManager: remoteManager)

        let item1 = FakeContentItem(id: "id_1", uri: "spotify:playlist:1")
        let item2 = FakeContentItem(id: "id_2", uri: "spotify:playlist:2")
        contentHandler.cacheItems([item1, item2])

        let lookupByUri = ContentItemDto(
            id: "",
            uri: "spotify:playlist:1",
            imageUri: "",
            title: "",
            subtitle: "",
            playable: true,
            hasChildren: true,
            contentDescription: nil,
            isAvailableOffline: false
        )
        XCTAssertTrue(contentHandler.cachedItem(for: lookupByUri) === item1)

        let lookupById = ContentItemDto(
            id: "id_2",
            uri: "",
            imageUri: "",
            title: "",
            subtitle: "",
            playable: true,
            hasChildren: true,
            contentDescription: nil,
            isAvailableOffline: false
        )
        XCTAssertTrue(contentHandler.cachedItem(for: lookupById) === item2)

        // Detaching appRemote clears cached native items.
        remoteManager.detachAppRemote()
        XCTAssertNil(contentHandler.cachedItem(for: lookupByUri))

        // Pagination slice helper.
        XCTAssertEqual(ContentHandler.sliceItems([1, 2, 3, 4, 5], limit: 2, offset: 1), [2, 3])
        XCTAssertEqual(ContentHandler.sliceItems([1, 2, 3], limit: 10, offset: 5), [])
        XCTAssertEqual(ContentHandler.sliceItems([1, 2, 3], limit: 0, offset: -2), [1])

        // Disconnected errors map to spotifyAppRemoteNull.
        var recResult: Result<[ContentItemDto], Error>?
        contentHandler.getRecommendedContentItems(contentType: .defaultType) { recResult = $0 }
        guard case .failure(let recErr) = recResult, let recPigeon = recErr as? PigeonError else {
            return XCTFail("Expected PigeonError when disconnected")
        }
        XCTAssertEqual(recPigeon.code, SpotifyErrorCode.spotifyAppRemoteNull)

        var childrenResult: Result<[ContentItemDto], Error>?
        contentHandler.getChildrenOfContentItem(item: lookupByUri, limit: 50, offset: 0) {
            childrenResult = $0
        }
        guard case .failure(let childErr) = childrenResult,
              let childPigeon = childErr as? PigeonError else {
            return XCTFail("Expected PigeonError when disconnected")
        }
        XCTAssertEqual(childPigeon.code, SpotifyErrorCode.spotifyAppRemoteNull)

        var playResult: Result<Void, Error>?
        contentHandler.playContentItem(item: lookupByUri) { playResult = $0 }
        guard case .failure(let playErr) = playResult, let playPigeon = playErr as? PigeonError else {
            return XCTFail("Expected PigeonError when disconnected")
        }
        XCTAssertEqual(playPigeon.code, SpotifyErrorCode.spotifyAppRemoteNull)
    }
}
