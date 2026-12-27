import AuthenticationServices
import CoreGraphics
import Flutter
import SpotifyiOS
import UIKit
import XCTest
@testable import spotify_sdk_ios

final class SpotifyAuthAndPlayerTests: XCTestCase {
    // MARK: - OAuthHandler.validatePkceAuthRequest & Silent PKCE (ASWebAuthenticationSession)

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
        XCTAssertNil(RemoteManager.parseAdditionalScopes(nil))
        XCTAssertNil(RemoteManager.parseAdditionalScopes("  , \n\t "))
        XCTAssertEqual(
            RemoteManager.parseAdditionalScopes("app-remote-control, user-modify-playback-state"),
            ["app-remote-control", "user-modify-playback-state"]
        )
        XCTAssertEqual(
            RemoteManager.parseAdditionalScopes("app-remote-control user-read-playback-state\nuser-library-read"),
            ["app-remote-control", "user-read-playback-state", "user-library-read"]
        )
    }

    func testValidatePkceAuthRequestRejectsInvalidInputs() {
        let blankClient = OAuthHandler.validatePkceAuthRequest(makePkceRequest(clientId: "   "))
        guard case .invalid(let blankClientErr) = blankClient else {
            return XCTFail("Expected failure for blank clientId")
        }
        XCTAssertEqual(blankClientErr.code, SpotifyErrorCode.authenticationError)

        let nonHttpsAuth = OAuthHandler.validatePkceAuthRequest(
            makePkceRequest(authorizationUrl: "http://accounts.spotify.com/authorize")
        )
        guard case .invalid(let nonHttpsErr) = nonHttpsAuth else {
            return XCTFail("Expected failure for non-https authorizationUrl")
        }
        XCTAssertEqual(nonHttpsErr.code, SpotifyErrorCode.authenticationError)

        let insecureHttpRedirect = OAuthHandler.validatePkceAuthRequest(
            makePkceRequest(redirectUrl: "http://example.com/callback")
        )
        guard case .invalid(let httpRedirectErr) = insecureHttpRedirect else {
            return XCTFail("Expected failure for insecure http redirectUrl")
        }
        XCTAssertEqual(httpRedirectErr.code, SpotifyErrorCode.authenticationError)

        let httpsOnOlderIos = OAuthHandler.validatePkceAuthRequest(
            makePkceRequest(redirectUrl: "https://example.com/callback"),
            supportsHttpsCallback: false
        )
        guard case .invalid(let olderIosErr) = httpsOnOlderIos else {
            return XCTFail("Expected failure for https callback on iOS < 17.4")
        }
        XCTAssertEqual(olderIosErr.code, SpotifyErrorCode.authenticationError)
    }

    func testValidatePkceAuthRequestAcceptsCustomSchemeAndIos174HttpsUniversalLink() {
        let customResult = OAuthHandler.validatePkceAuthRequest(
            makePkceRequest(redirectUrl: "spotify-sdk://auth", prefersEphemeralSession: true),
            supportsHttpsCallback: false
        )
        guard case .valid(let customReq) = customResult else {
            return XCTFail("Expected valid custom scheme request")
        }
        XCTAssertEqual(customReq.callbackMode, .customScheme("spotify-sdk"))
        XCTAssertTrue(customReq.prefersEphemeralSession)

        let httpsResult = OAuthHandler.validatePkceAuthRequest(
            makePkceRequest(redirectUrl: "https://example.com/spotify/callback"),
            supportsHttpsCallback: true
        )
        guard case .valid(let httpsReq) = httpsResult else {
            return XCTFail("Expected valid https universal link request on iOS 17.4+")
        }
        XCTAssertEqual(httpsReq.callbackMode, .https(host: "example.com", path: "/spotify/callback"))
    }

    func testAuthorizePkceReturnsCallbackUrlWithoutTriggeringAppRemote() {
        var capturedRequest: PkceAuthRequest?
        let oauthHandler = OAuthHandler(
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
        oauthHandler.authorizePkce(request: makePkceRequest()) { receivedResult = $0 }

        XCTAssertNotNil(capturedRequest)
        XCTAssertFalse(oauthHandler.hasPendingPkceAuth)
        guard case .success(let dto) = receivedResult else {
            return XCTFail("Expected PkceAuthResultDto success")
        }
        XCTAssertEqual(
            dto.callbackUrl,
            "spotify-sdk://auth?code=ios_silent_code&state=csrf_state"
        )
    }

    func testAuthorizePkceMapsCancellationErrorAndStartFailure() {
        // User cancelled login
        let cancelledHandler = OAuthHandler(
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
        let failedStartHandler = OAuthHandler(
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
        var firstCancelled = false
        var secondCompletion: ((URL?, Error?) -> Void)?
        var launchCount = 0

        let oauthHandler = OAuthHandler(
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

        oauthHandler.authorizePkce(request: makePkceRequest()) { firstResult = $0 }
        XCTAssertTrue(oauthHandler.hasPendingPkceAuth)

        oauthHandler.authorizePkce(request: makePkceRequest()) { secondResult = $0 }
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
        XCTAssertFalse(oauthHandler.hasPendingPkceAuth)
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

        var sessionCancelled = false
        let oauthHandler = OAuthHandler(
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
            oauthHandler.setActiveWebAuthSessionForTesting(spySession) { firstResult = $0 }
        }
        // Only OAuthHandler retains `spySession` now.
        XCTAssertNotNil(weakSession)

        var secondResult: Result<PkceAuthResultDto, Error>?
        oauthHandler.authorizePkce(request: makePkceRequest()) { secondResult = $0 }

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

    // MARK: - OAuthHandler.validateSwapTokenRequest

    func testValidateSwapTokenRequestRejectsEmptyClientId() {
        let result = OAuthHandler.validateSwapTokenRequest(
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
        let emptyResult = OAuthHandler.validateSwapTokenRequest(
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

        let invalidResult = OAuthHandler.validateSwapTokenRequest(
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
        let result = OAuthHandler.validateSwapTokenRequest(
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
        let result = OAuthHandler.validateSwapTokenRequest(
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

    func testValidateSwapTokenRequestRejectsInsecureHttpAndUndeclaredCustomScheme() {
        let httpResult = OAuthHandler.validateSwapTokenRequest(
            SwapTokenRequestDto(
                clientId: "client_123",
                redirectUrl: "http://127.0.0.1:8080/",
                scope: nil,
                tokenSwapUrl: nil
            ),
            registeredURLSchemes: ["spotify-sdk"]
        )
        guard case .invalid(let httpErr) = httpResult else {
            return XCTFail("Expected failure for insecure http:// redirect URI")
        }
        XCTAssertEqual(httpErr.code, SpotifyErrorCode.authenticationError)
        XCTAssertTrue(httpErr.message?.contains("http://") == true)

        let undeclaredResult = OAuthHandler.validateSwapTokenRequest(
            SwapTokenRequestDto(
                clientId: "client_123",
                redirectUrl: "missing-scheme://auth",
                scope: nil,
                tokenSwapUrl: nil
            ),
            registeredURLSchemes: ["spotify-sdk"]
        )
        guard case .invalid(let undeclaredErr) = undeclaredResult else {
            return XCTFail("Expected failure for undeclared custom scheme")
        }
        XCTAssertEqual(undeclaredErr.code, SpotifyErrorCode.authenticationError)
        XCTAssertTrue(undeclaredErr.message?.contains("CFBundleURLSchemes") == true)

        let declaredResult = OAuthHandler.validateSwapTokenRequest(
            SwapTokenRequestDto(
                clientId: "client_123",
                redirectUrl: "spotify-sdk://auth",
                scope: nil,
                tokenSwapUrl: nil
            ),
            registeredURLSchemes: ["spotify-sdk"]
        )
        guard case .valid = declaredResult else {
            return XCTFail("Expected success when custom scheme is declared")
        }
    }

    func testNormalizeRawScopeHandlesEmptyAndWhitespaceStrings() {
        XCTAssertEqual(OAuthHandler.normalizeRawScope(nil), "")
        XCTAssertEqual(OAuthHandler.normalizeRawScope(""), "")
        XCTAssertEqual(OAuthHandler.normalizeRawScope(" ,  , "), "")
        XCTAssertEqual(
            OAuthHandler.normalizeRawScope("user-read-private streaming"),
            "user-read-private streaming"
        )
    }

    // MARK: - SPTSessionManagerDelegate & Error Mapping

    func testSessionManagerDelegateReturnsRawCodeWithoutSwapping() {
        let oauthHandler = OAuthHandler()
        let config = SPTConfiguration(
            clientID: "client_123",
            redirectURL: URL(string: "spotify-sdk://auth")!
        )
        let manager = SPTSessionManager(configuration: config, delegate: oauthHandler)

        var receivedResult: Result<String, Error>?
        oauthHandler.setPendingSwapTokenCompletionForTesting { value in
            receivedResult = value
        }
        XCTAssertTrue(oauthHandler.hasPendingSwapToken)

        let shouldAutoSwap = oauthHandler.sessionManager(
            manager: manager,
            shouldRequestAccessTokenWith: "oauth_code_xyz"
        )

        XCTAssertFalse(shouldAutoSwap)
        guard case .success(let code) = receivedResult else {
            return XCTFail("Expected success with oauth code")
        }
        XCTAssertEqual(code, "oauth_code_xyz")
        XCTAssertFalse(oauthHandler.hasPendingSwapToken)
    }

    func testSessionManagerDelegateMapsFailureAndClearsPendingResult() {
        let oauthHandler = OAuthHandler()
        let config = SPTConfiguration(
            clientID: "client_123",
            redirectURL: URL(string: "spotify-sdk://auth")!
        )
        let manager = SPTSessionManager(configuration: config, delegate: oauthHandler)

        var receivedResult: Result<String, Error>?
        oauthHandler.setPendingSwapTokenCompletionForTesting { value in
            receivedResult = value
        }

        let cancelError = NSError(
            domain: ASWebAuthenticationSessionErrorDomain,
            code: ASWebAuthenticationSessionError.canceledLogin.rawValue,
            userInfo: [NSLocalizedDescriptionKey: "The operation couldn’t be completed."]
        )
        oauthHandler.sessionManager(manager: manager, didFailWith: cancelError)

        guard case .failure(let err) = receivedResult, let pigeonError = err as? PigeonError else {
            return XCTFail("Expected PigeonError failure")
        }
        XCTAssertEqual(pigeonError.code, SpotifyErrorCode.authenticationCancelled)
        XCTAssertFalse(oauthHandler.hasPendingSwapToken)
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
        let defaultConfig = OAuthHandler.makeSessionConfiguration(for: withoutSwap)
        XCTAssertEqual(
            defaultConfig.tokenSwapURL,
            OAuthHandler.defaultTokenSwapPlaceholderURL
        )

        let customSwapURL = URL(string: "https://example.com/swap")!
        let withSwap = SwapTokenRequest(
            clientId: "client_123",
            redirectURL: URL(string: "spotify-sdk://auth")!,
            tokenSwapURL: customSwapURL,
            rawScope: ""
        )
        let customConfig = OAuthHandler.makeSessionConfiguration(for: withSwap)
        XCTAssertEqual(customConfig.tokenSwapURL, customSwapURL)
    }

    func testHandleSwapTokenCallbackURLMapsAccessDeniedToCancellation() {
        let oauthHandler = OAuthHandler()
        let redirectURL = URL(string: "spotify-sdk://auth")!

        var receivedResult: Result<String, Error>?
        oauthHandler.setPendingSwapTokenCompletionForTesting(redirectURL: redirectURL) { value in
            receivedResult = value
        }

        let handled = oauthHandler.handleSwapTokenCallbackURL(
            URL(string: "spotify-sdk://auth?error=access_denied")!
        )

        XCTAssertTrue(handled)
        XCTAssertFalse(oauthHandler.hasPendingSwapToken)
        guard case .failure(let err) = receivedResult, let pigeonError = err as? PigeonError else {
            return XCTFail("Expected PigeonError failure")
        }
        XCTAssertEqual(pigeonError.code, SpotifyErrorCode.authenticationCancelled)
    }

    func testHandleSwapTokenCallbackURLMapsOtherOAuthErrorsAndIgnoresUnrelatedURLs() {
        let oauthHandler = OAuthHandler()
        let redirectURL = URL(string: "spotify-sdk://auth")!

        var receivedResult: Result<String, Error>?
        oauthHandler.setPendingSwapTokenCompletionForTesting(redirectURL: redirectURL) { value in
            receivedResult = value
        }

        let unrelatedHandled = oauthHandler.handleSwapTokenCallbackURL(
            URL(string: "other-scheme://host?error=access_denied")!
        )
        XCTAssertFalse(unrelatedHandled)
        XCTAssertTrue(oauthHandler.hasPendingSwapToken)
        XCTAssertNil(receivedResult)

        let errorHandled = oauthHandler.handleSwapTokenCallbackURL(
            URL(string: "spotify-sdk://auth?error=invalid_scope&error_description=Bad%20scope")!
        )
        XCTAssertTrue(errorHandled)
        XCTAssertFalse(oauthHandler.hasPendingSwapToken)
        guard case .failure(let err) = receivedResult, let pigeonError = err as? PigeonError else {
            return XCTFail("Expected PigeonError failure")
        }
        XCTAssertEqual(pigeonError.code, SpotifyErrorCode.authenticationTokenError)
        XCTAssertEqual(pigeonError.message, "Bad scope")
    }

    // MARK: - SpotifyDtoMapper & PlayerHandler

    func testSpotifyDtoMapperMapsAllSupportedPodcastSpeeds() {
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
            let resolved = SpotifyDtoMapper.podcastPlaybackSpeed(dto)
            XCTAssertEqual(resolved.value.doubleValue, multiplier, accuracy: 0.0001)
        }
    }

    func testImageSizeMapsAllDimensions() {
        XCTAssertEqual(SpotifyDtoMapper.imageSize(.large), CGSize(width: 720, height: 720))
        XCTAssertEqual(SpotifyDtoMapper.imageSize(.medium), CGSize(width: 480, height: 480))
        XCTAssertEqual(SpotifyDtoMapper.imageSize(.small), CGSize(width: 360, height: 360))
        XCTAssertEqual(SpotifyDtoMapper.imageSize(.xSmall), CGSize(width: 240, height: 240))
        XCTAssertEqual(SpotifyDtoMapper.imageSize(.thumbnail), CGSize(width: 144, height: 144))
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

    func testRemoteManagerDetachesActiveAppRemoteOnDisconnectAndFailure() {
        var createdRemotes: [StubAppRemote] = []
        let remoteManager = RemoteManager(appRemoteFactory: { _ in
            let remote = StubAppRemote()
            createdRemotes.append(remote)
            return remote
        })
        let config = SPTConfiguration(
            clientID: "client_123",
            redirectURL: URL(string: "spotify-sdk://auth")!
        )
        let activeRemote = SPTAppRemote(configuration: config, logLevel: .none)
        let staleRemote = SPTAppRemote(configuration: config, logLevel: .none)

        remoteManager.attachAppRemote(activeRemote)
        XCTAssertTrue(remoteManager.appRemote === activeRemote)

        // Stale disconnect callback must not detach the newly attached remote.
        remoteManager.appRemote(staleRemote, didDisconnectWithError: nil)
        XCTAssertTrue(remoteManager.appRemote === activeRemote)

        // Active remote disconnect detaches appRemote cleanly.
        remoteManager.appRemote(activeRemote, didDisconnectWithError: nil)
        XCTAssertNil(remoteManager.appRemote)

        // Late callbacks after detachAppRemote() sets appRemote = nil must be ignored.
        remoteManager.appRemoteDidEstablishConnection(activeRemote)
        XCTAssertNil(remoteManager.appRemote)

        remoteManager.appRemote(
            activeRemote,
            didFailConnectionAttemptWithError: nil
        )
        XCTAssertNil(remoteManager.appRemote)

        // Failed connection attempt on active remote detaches appRemote and fails completion.
        var completionResult: Result<Bool, Error>?
        remoteManager.connect(
            request: ConnectRequestDto(
                clientId: "client_123",
                redirectUrl: "spotify-sdk://auth",
                spotifyUri: "",
                asRadio: false,
                playerName: "Spotify SDK",
                scope: nil,
                accessToken: "token_123"
            )
        ) { completionResult = $0 }
        guard let failingRemote = createdRemotes.last else {
            return XCTFail("Expected StubAppRemote to be created")
        }
        remoteManager.appRemote(
            failingRemote,
            didFailConnectionAttemptWithError: nil
        )
        XCTAssertNil(remoteManager.appRemote)
        guard case .failure(let err) = completionResult, let pigeonError = err as? PigeonError else {
            return XCTFail("Expected PigeonError on failed connection attempt")
        }
        XCTAssertEqual(pigeonError.code, SpotifyErrorCode.errorConnection)
    }

    // MARK: - Stream Coordinators, Lazy Subscriptions & 5-Stream DTO Emission

    private final class FakeArtist: NSObject, SPTAppRemoteArtist {
        let name: String
        let uri: String

        init(name: String, uri: String) {
            self.name = name
            self.uri = uri
            super.init()
        }
    }

    private final class FakeAlbum: NSObject, SPTAppRemoteAlbum {
        let name: String
        let uri: String

        init(name: String, uri: String) {
            self.name = name
            self.uri = uri
            super.init()
        }
    }

    private final class FakeTrack: NSObject, SPTAppRemoteTrack {
        let name: String
        let uri: String
        let duration: UInt
        let artist: SPTAppRemoteArtist
        let album: SPTAppRemoteAlbum
        let isSaved: Bool
        let isEpisode: Bool
        let isPodcast: Bool
        let isAdvertisement: Bool
        let imageIdentifier: String

        init(
            name: String = "Test Track",
            uri: String = "spotify:track:123",
            duration: UInt = 180_000,
            artist: SPTAppRemoteArtist = FakeArtist(name: "Test Artist", uri: "spotify:artist:1"),
            album: SPTAppRemoteAlbum = FakeAlbum(name: "Test Album", uri: "spotify:album:1"),
            isSaved: Bool = false,
            isEpisode: Bool = false,
            isPodcast: Bool = false,
            isAdvertisement: Bool = false,
            imageIdentifier: String = "spotify:image:track_123"
        ) {
            self.name = name
            self.uri = uri
            self.duration = duration
            self.artist = artist
            self.album = album
            self.isSaved = isSaved
            self.isEpisode = isEpisode
            self.isPodcast = isPodcast
            self.isAdvertisement = isAdvertisement
            self.imageIdentifier = imageIdentifier
            super.init()
        }
    }

    private final class FakePlaybackOptions: NSObject, SPTAppRemotePlaybackOptions {
        let isShuffling: Bool
        let repeatMode: SPTAppRemotePlaybackOptionsRepeatMode

        init(isShuffling: Bool = true, repeatMode: SPTAppRemotePlaybackOptionsRepeatMode = .context) {
            self.isShuffling = isShuffling
            self.repeatMode = repeatMode
            super.init()
        }
    }

    private final class FakePlaybackRestrictions: NSObject, SPTAppRemotePlaybackRestrictions {
        let canSkipNext: Bool = true
        let canSkipPrevious: Bool = true
        let canRepeatTrack: Bool = true
        let canRepeatContext: Bool = true
        let canToggleShuffle: Bool = true
        let canSeek: Bool = true
    }

    private final class FakePlayerState: NSObject, SPTAppRemotePlayerState {
        let track: SPTAppRemoteTrack
        let playbackPosition: Int
        let playbackSpeed: Float
        let isPaused: Bool
        let playbackRestrictions: SPTAppRemotePlaybackRestrictions
        let playbackOptions: SPTAppRemotePlaybackOptions
        let contextTitle: String
        let contextURI: URL

        init(
            track: SPTAppRemoteTrack = FakeTrack(),
            playbackPosition: Int = 42_000,
            playbackSpeed: Float = 1.0,
            isPaused: Bool = false,
            playbackRestrictions: SPTAppRemotePlaybackRestrictions = FakePlaybackRestrictions(),
            playbackOptions: SPTAppRemotePlaybackOptions = FakePlaybackOptions(),
            contextTitle: String = "Focus Playlist",
            contextURI: URL = URL(string: "spotify:playlist:focus123")!
        ) {
            self.track = track
            self.playbackPosition = playbackPosition
            self.playbackSpeed = playbackSpeed
            self.isPaused = isPaused
            self.playbackRestrictions = playbackRestrictions
            self.playbackOptions = playbackOptions
            self.contextTitle = contextTitle
            self.contextURI = contextURI
            super.init()
        }
    }

    private final class FakeUserCapabilities: NSObject, SPTAppRemoteUserCapabilities {
        let canPlayOnDemand: Bool

        init(canPlayOnDemand: Bool) {
            self.canPlayOnDemand = canPlayOnDemand
            super.init()
        }
    }

    private final class FakeLibraryState: NSObject, SPTAppRemoteLibraryState {
        let uri: String
        let isAdded: Bool
        let canAdd: Bool

        init(uri: String, isAdded: Bool, canAdd: Bool) {
            self.uri = uri
            self.isAdded = isAdded
            self.canAdd = canAdd
            super.init()
        }
    }

    private final class FakeCrossfadeState: NSObject, SPTAppRemoteCrossfadeState {
        let isEnabled: Bool
        let duration: Int

        init(isEnabled: Bool, duration: Int) {
            self.isEnabled = isEnabled
            self.duration = duration
            super.init()
        }
    }

    private final class FakeUserAPI: NSObject, SPTAppRemoteUserAPI {
        weak var delegate: SPTAppRemoteUserAPIDelegate?
        var fetchCount = 0
        var subscribeCount = 0
        var unsubscribeCount = 0
        var nextSubscribeError: Error?
        var nextCapabilitiesError: Error?
        var stubCapabilities: FakeUserCapabilities? = FakeUserCapabilities(canPlayOnDemand: true)
        var stubLibraryState: FakeLibraryState?
        var nextLibraryStateError: Error?
        var nextMutationError: Error?
        var addedURIs: [String] = []
        var removedURIs: [String] = []
        var fetchedLibraryURIs: [String] = []
        var onUnsubscribe: (() -> Void)?

        func fetchCapabilities(callback: SPTAppRemoteCallback?) {
            fetchCount += 1
            if let error = nextCapabilitiesError {
                callback?(nil, error)
            } else {
                callback?(stubCapabilities, nil)
            }
        }

        func subscribe(toCapabilityChanges callback: SPTAppRemoteCallback?) {
            subscribeCount += 1
            callback?(nextSubscribeError == nil ? NSNumber(value: true) : nil, nextSubscribeError)
        }

        func unsubscribe(toCapabilityChanges callback: SPTAppRemoteCallback?) {
            unsubscribeCount += 1
            onUnsubscribe?()
            callback?(NSNumber(value: true), nil)
        }

        func fetchLibraryState(forURI URI: String, callback: @escaping SPTAppRemoteCallback) {
            fetchedLibraryURIs.append(URI)
            if let error = nextLibraryStateError {
                callback(nil, error)
            } else {
                callback(stubLibraryState, nil)
            }
        }

        func addItemToLibrary(withURI URI: String, callback: SPTAppRemoteCallback?) {
            addedURIs.append(URI)
            callback?(nextMutationError == nil ? NSNumber(value: true) : nil, nextMutationError)
        }

        func removeItemFromLibrary(withURI URI: String, callback: SPTAppRemoteCallback?) {
            removedURIs.append(URI)
            callback?(nextMutationError == nil ? NSNumber(value: true) : nil, nextMutationError)
        }
    }

    private final class FakeImageAPI: NSObject, SPTAppRemoteImageAPI {
        var requestedIdentifiers: [String] = []
        var requestedSizes: [CGSize] = []
        var stubImage: UIImage?
        var nextError: Error?

        func fetchImage(
            forItem imageRepresentable: SPTAppRemoteImageRepresentable,
            with imageSize: CGSize,
            callback: SPTAppRemoteCallback?
        ) {
            requestedIdentifiers.append(imageRepresentable.imageIdentifier)
            requestedSizes.append(imageSize)
            if let error = nextError {
                callback?(nil, error)
            } else {
                callback?(stubImage, nil)
            }
        }
    }

    private final class FakeContentAPI: NSObject, SPTAppRemoteContentAPI {
        var fetchedURIs: [String] = []
        var stubContentItem: SPTAppRemoteContentItem?
        var nextError: Error?

        func fetchRootContentItems(
            forType contentType: String,
            callback: SPTAppRemoteCallback?
        ) {
            callback?(nil, nextError)
        }

        func fetchChildren(
            of contentItem: SPTAppRemoteContentItem,
            callback: SPTAppRemoteCallback?
        ) {
            callback?(nil, nextError)
        }

        func fetchRecommendedContentItems(
            forType contentType: String,
            flattenContainers: Bool,
            callback: SPTAppRemoteCallback?
        ) {
            callback?(nil, nextError)
        }

        func fetchContentItem(forURI URI: String, callback: SPTAppRemoteCallback?) {
            fetchedURIs.append(URI)
            if let error = nextError {
                callback?(nil, error)
            } else {
                callback?(stubContentItem, nil)
            }
        }
    }

    private final class FakePlayerAPI: NSObject, SPTAppRemotePlayerAPI {
        weak var delegate: SPTAppRemotePlayerStateDelegate?
        var subscribeCount = 0
        var unsubscribeCount = 0
        var getPlayerStateCount = 0
        var nextSubscribeError: Error?
        var nextCommandError: Error?
        var nextPlayerStateError: Error?
        var nextCrossfadeError: Error?
        var stubPlayerState: FakePlayerState?
        var stubCrossfadeState: FakeCrossfadeState?
        var seekPositions: [Int] = []
        var shuffleValues: [Bool] = []
        var repeatModes: [SPTAppRemotePlaybackOptionsRepeatMode] = []
        var playedTrackUris: [(uri: String, asRadio: Bool)] = []
        var skippedToIndexCalls: [(uri: String, index: Int)] = []
        var enqueuedUris: [String] = []
        var podcastSpeeds: [Double] = []
        var pauseCount = 0
        var resumeCount = 0
        var skipNextCount = 0
        var skipPreviousCount = 0
        var onUnsubscribe: (() -> Void)?

        func play(_ entityIdentifier: String, callback: SPTAppRemoteCallback?) {
            callback?(nextCommandError == nil ? NSNumber(value: true) : nil, nextCommandError)
        }
        func play(_ trackUri: String, asRadio: Bool, callback: @escaping SPTAppRemoteCallback) {
            playedTrackUris.append((trackUri, asRadio))
            callback(nextCommandError == nil ? NSNumber(value: true) : nil, nextCommandError)
        }
        func play(_ contentItem: SPTAppRemoteContentItem, callback: SPTAppRemoteCallback?) {
            callback?(nextCommandError == nil ? NSNumber(value: true) : nil, nextCommandError)
        }
        func play(
            _ contentItem: SPTAppRemoteContentItem,
            skipToTrackIndex index: Int,
            callback: SPTAppRemoteCallback?
        ) {
            skippedToIndexCalls.append((contentItem.uri, index))
            callback?(nextCommandError == nil ? NSNumber(value: true) : nil, nextCommandError)
        }
        func resume(_ callback: SPTAppRemoteCallback?) {
            resumeCount += 1
            callback?(nextCommandError == nil ? NSNumber(value: true) : nil, nextCommandError)
        }
        func pause(_ callback: SPTAppRemoteCallback?) {
            pauseCount += 1
            callback?(nextCommandError == nil ? NSNumber(value: true) : nil, nextCommandError)
        }
        func skip(toNext callback: SPTAppRemoteCallback?) {
            skipNextCount += 1
            callback?(nextCommandError == nil ? NSNumber(value: true) : nil, nextCommandError)
        }
        func skip(toPrevious callback: SPTAppRemoteCallback?) {
            skipPreviousCount += 1
            callback?(nextCommandError == nil ? NSNumber(value: true) : nil, nextCommandError)
        }
        func seek(toPosition position: Int, callback: SPTAppRemoteCallback?) {
            seekPositions.append(position)
            callback?(nextCommandError == nil ? NSNumber(value: true) : nil, nextCommandError)
        }
        func seekForward15Seconds(_ callback: SPTAppRemoteCallback?) {}
        func seekBackward15Seconds(_ callback: SPTAppRemoteCallback?) {}
        func setShuffle(_ shuffle: Bool, callback: SPTAppRemoteCallback?) {
            shuffleValues.append(shuffle)
            callback?(nextCommandError == nil ? NSNumber(value: true) : nil, nextCommandError)
        }
        func setRepeatMode(
            _ repeatMode: SPTAppRemotePlaybackOptionsRepeatMode,
            callback: SPTAppRemoteCallback?
        ) {
            repeatModes.append(repeatMode)
            callback?(nextCommandError == nil ? NSNumber(value: true) : nil, nextCommandError)
        }
        func getPlayerState(_ callback: SPTAppRemoteCallback?) {
            getPlayerStateCount += 1
            if let error = nextPlayerStateError {
                callback?(nil, error)
            } else if let stubPlayerState = stubPlayerState {
                callback?(stubPlayerState, nil)
            } else {
                callback?(nil, nil)
            }
        }
        func subscribe(toPlayerState callback: SPTAppRemoteCallback?) {
            subscribeCount += 1
            callback?(nextSubscribeError == nil ? NSNumber(value: true) : nil, nextSubscribeError)
        }
        func unsubscribe(toPlayerState callback: SPTAppRemoteCallback?) {
            unsubscribeCount += 1
            onUnsubscribe?()
            callback?(NSNumber(value: true), nil)
        }
        func enqueueTrackUri(_ trackUri: String, callback: SPTAppRemoteCallback?) {
            enqueuedUris.append(trackUri)
            callback?(nextCommandError == nil ? NSNumber(value: true) : nil, nextCommandError)
        }
        func getAvailablePodcastPlaybackSpeeds(_ callback: SPTAppRemoteCallback?) {}
        func getCurrentPodcastPlaybackSpeed(_ callback: SPTAppRemoteCallback?) {}
        func setPodcastPlaybackSpeed(
            _ speed: SPTAppRemotePodcastPlaybackSpeed,
            callback: SPTAppRemoteCallback?
        ) {
            podcastSpeeds.append(speed.value.doubleValue)
            callback?(nextCommandError == nil ? NSNumber(value: true) : nil, nextCommandError)
        }
        func getCrossfadeState(_ callback: SPTAppRemoteCallback?) {
            if let error = nextCrossfadeError {
                callback?(nil, error)
            } else {
                callback?(stubCrossfadeState, nil)
            }
        }
    }

    private final class StubAppRemote: SPTAppRemote {
        let stubUserAPI: FakeUserAPI
        let stubPlayerAPI: FakePlayerAPI
        let stubImageAPI: FakeImageAPI
        let stubContentAPI: FakeContentAPI
        var nilUserAPI = false
        var nilPlayerAPI = false
        var nilImageAPI = false
        var nilContentAPI = false
        var stubIsConnected = false
        var onDisconnect: (() -> Void)?

        init(
            userAPI: FakeUserAPI = FakeUserAPI(),
            playerAPI: FakePlayerAPI = FakePlayerAPI(),
            imageAPI: FakeImageAPI = FakeImageAPI(),
            contentAPI: FakeContentAPI = FakeContentAPI()
        ) {
            self.stubUserAPI = userAPI
            self.stubPlayerAPI = playerAPI
            self.stubImageAPI = imageAPI
            self.stubContentAPI = contentAPI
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

        override var isConnected: Bool {
            return stubIsConnected
        }

        override func disconnect() {
            stubIsConnected = false
            onDisconnect?()
        }

        override var userAPI: SPTAppRemoteUserAPI? {
            return nilUserAPI ? nil : stubUserAPI
        }

        override var playerAPI: SPTAppRemotePlayerAPI? {
            return nilPlayerAPI ? nil : stubPlayerAPI
        }

        override var imageAPI: SPTAppRemoteImageAPI? {
            return nilImageAPI ? nil : stubImageAPI
        }

        override var contentAPI: SPTAppRemoteContentAPI? {
            return nilContentAPI ? nil : stubContentAPI
        }
    }

    func testPlayerStreamCoordinatorSubscribesOnceAcrossBothStreamsAndUnsubscribesOnLastCancelOrDetach() {
        let remote1 = StubAppRemote()
        let remote2 = StubAppRemote()
        let coordinator = PlayerStreamCoordinator()

        // Attaching remote without active listeners does NOT subscribe.
        coordinator.setAppRemote(remote1)
        XCTAssertEqual(remote1.stubPlayerAPI.subscribeCount, 0)
        XCTAssertNil(remote1.stubPlayerAPI.delegate)

        // Subscribing to BOTH playerState and playerContext triggers only ONE native IPC subscribe.
        var stateEvents: [PlayerStateDto] = []
        var contextEvents: [PlayerContextDto] = []
        let cancelState = coordinator.listenPlayerState { stateEvents.append($0) }
        let cancelContext = coordinator.listenPlayerContext { contextEvents.append($0) }

        XCTAssertEqual(remote1.stubPlayerAPI.subscribeCount, 1)
        XCTAssertEqual(remote1.stubPlayerAPI.unsubscribeCount, 0)
        XCTAssertTrue(remote1.stubPlayerAPI.delegate === coordinator)

        // Delegate callback emits both mapped DTOs.
        let sampleState = FakePlayerState()
        coordinator.playerStateDidChange(sampleState)
        XCTAssertEqual(stateEvents.count, 1)
        XCTAssertEqual(stateEvents.first?.track?.name, "Test Track")
        XCTAssertEqual(stateEvents.first?.playbackPosition, 42_000)
        XCTAssertEqual(stateEvents.first?.playbackOptions.isShuffling, true)
        XCTAssertEqual(stateEvents.first?.playbackOptions.repeatMode, .context)
        XCTAssertEqual(contextEvents.count, 1)
        XCTAssertEqual(contextEvents.first?.title, "Focus Playlist")
        XCTAssertEqual(contextEvents.first?.type, "playlist")
        XCTAssertEqual(contextEvents.first?.uri, "spotify:playlist:focus123")

        // Cancelling playerState alone does NOT unsubscribe while playerContext is still active.
        cancelState()
        XCTAssertEqual(remote1.stubPlayerAPI.unsubscribeCount, 0)
        XCTAssertTrue(remote1.stubPlayerAPI.delegate === coordinator)

        coordinator.playerStateDidChange(FakePlayerState(contextTitle: "Second Playlist"))
        XCTAssertEqual(stateEvents.count, 1)
        XCTAssertEqual(contextEvents.count, 2)
        XCTAssertEqual(contextEvents.last?.title, "Second Playlist")

        // Cancelling the second (last) listener unsubscribes and clears delegate.
        cancelContext()
        XCTAssertEqual(remote1.stubPlayerAPI.unsubscribeCount, 1)
        XCTAssertNil(remote1.stubPlayerAPI.delegate)

        // Re-listening re-subscribes cleanly; swapping remotes unsubscribes remote1 and subscribes remote2.
        let cancelAgain = coordinator.listenPlayerState { stateEvents.append($0) }
        XCTAssertEqual(remote1.stubPlayerAPI.subscribeCount, 2)

        coordinator.setAppRemote(remote2)
        XCTAssertEqual(remote1.stubPlayerAPI.unsubscribeCount, 2)
        XCTAssertNil(remote1.stubPlayerAPI.delegate)
        XCTAssertEqual(remote2.stubPlayerAPI.subscribeCount, 1)
        XCTAssertTrue(remote2.stubPlayerAPI.delegate === coordinator)

        // Detaching remote2 unsubscribes and clears delegate cleanly.
        coordinator.setAppRemote(nil)
        XCTAssertEqual(remote2.stubPlayerAPI.unsubscribeCount, 1)
        XCTAssertNil(remote2.stubPlayerAPI.delegate)
        cancelAgain()
    }

    func testCapabilitiesHandlerSubscribesLazilyUnsubscribesOnCancelAndEmitsDtos() {
        let remote1 = StubAppRemote()
        remote1.stubUserAPI.stubCapabilities = FakeUserCapabilities(canPlayOnDemand: true)
        let remote2 = StubAppRemote()
        remote2.stubUserAPI.stubCapabilities = FakeUserCapabilities(canPlayOnDemand: false)

        let capabilitiesHandler = CapabilitiesHandler()

        // Lazy: attaching remote without an active listener does NOT subscribe or fetch.
        capabilitiesHandler.setAppRemote(remote1)
        XCTAssertEqual(remote1.stubUserAPI.subscribeCount, 0)
        XCTAssertEqual(remote1.stubUserAPI.fetchCount, 0)
        XCTAssertNil(remote1.stubUserAPI.delegate)

        // Listening subscribes once, fetches initial capabilities, and emits DTO.
        var received: [CapabilitiesDto] = []
        let cancel1 = capabilitiesHandler.listen { received.append($0) }
        XCTAssertEqual(remote1.stubUserAPI.subscribeCount, 1)
        XCTAssertEqual(remote1.stubUserAPI.fetchCount, 1)
        XCTAssertTrue(remote1.stubUserAPI.delegate === capabilitiesHandler)
        XCTAssertEqual(received.map(\.canPlayOnDemand), [true])

        // Re-attaching the same remote does not duplicate subscription or fetch.
        capabilitiesHandler.setAppRemote(remote1)
        XCTAssertEqual(remote1.stubUserAPI.subscribeCount, 1)
        XCTAssertEqual(remote1.stubUserAPI.fetchCount, 1)

        // Native delegate push emits updated DTO.
        capabilitiesHandler.userAPI(
            remote1.stubUserAPI,
            didReceive: FakeUserCapabilities(canPlayOnDemand: false)
        )
        XCTAssertEqual(received.map(\.canPlayOnDemand), [true, false])

        // Cancelling listener unsubscribes and clears delegate.
        cancel1()
        XCTAssertEqual(remote1.stubUserAPI.unsubscribeCount, 1)
        XCTAssertNil(remote1.stubUserAPI.delegate)

        // Detach remote1, then verify pre-connect listen subscribes and fetches when remote2 attaches.
        capabilitiesHandler.setAppRemote(nil)
        let cancel2 = capabilitiesHandler.listen { received.append($0) }
        capabilitiesHandler.setAppRemote(remote2)
        XCTAssertEqual(remote2.stubUserAPI.subscribeCount, 1)
        XCTAssertEqual(remote2.stubUserAPI.fetchCount, 1)
        XCTAssertTrue(remote2.stubUserAPI.delegate === capabilitiesHandler)
        XCTAssertEqual(received.map(\.canPlayOnDemand), [true, false, false])

        capabilitiesHandler.setAppRemote(nil)
        XCTAssertEqual(remote2.stubUserAPI.unsubscribeCount, 1)
        XCTAssertNil(remote2.stubUserAPI.delegate)
        cancel2()
    }

    func testAllFiveIosStreamsEmitExpectedDtosThroughRemoteManager() {
        let remote = StubAppRemote()
        remote.stubUserAPI.stubCapabilities = FakeUserCapabilities(canPlayOnDemand: true)
        let remoteManager = RemoteManager(appRemoteFactory: { _ in remote })

        var playerStates: [PlayerStateDto] = []
        var playerContexts: [PlayerContextDto] = []
        var connectionStatuses: [ConnectionStatusDto] = []
        var capabilities: [CapabilitiesDto] = []
        var userStatuses: [UserStatusDto] = []

        let cancelPlayerState = remoteManager.playerStreamCoordinator.listenPlayerState {
            playerStates.append($0)
        }
        let cancelPlayerContext = remoteManager.playerStreamCoordinator.listenPlayerContext {
            playerContexts.append($0)
        }
        let cancelConnection = remoteManager.listenConnectionStatus { connectionStatuses.append($0) }
        let cancelCapabilities = remoteManager.capabilitiesHandler.listen { capabilities.append($0) }
        let cancelUserStatus = remoteManager.userStatusHandler.listen { userStatuses.append($0) }
        defer {
            cancelPlayerState()
            cancelPlayerContext()
            cancelConnection()
            cancelCapabilities()
            cancelUserStatus()
        }

        // Initial UserStatus emission before connect is disconnected (code 1).
        XCTAssertEqual(userStatuses.map(\.code), [1])

        // Connect and establish session via delegate.
        var connectResult: Result<Bool, Error>?
        remoteManager.connect(
            request: ConnectRequestDto(
                clientId: "client_123",
                redirectUrl: "spotify-sdk://auth",
                spotifyUri: "",
                asRadio: false,
                playerName: "Spotify SDK",
                scope: nil,
                accessToken: "tok_123"
            )
        ) { connectResult = $0 }
        remoteManager.appRemoteDidEstablishConnection(remote)
        guard case .success(true) = connectResult else {
            return XCTFail("Expected connect to succeed")
        }

        // Single native playerAPI subscription even though both playerState & playerContext are active.
        XCTAssertEqual(remote.stubPlayerAPI.subscribeCount, 1)
        XCTAssertEqual(remote.stubUserAPI.subscribeCount, 1)

        // Emit native player state callback -> verifies PlayerStateDto & PlayerContextDto.
        remote.stubPlayerAPI.delegate?.playerStateDidChange(
            FakePlayerState(
                track: FakeTrack(name: "Bohemian Rhapsody", uri: "spotify:track:bohemian"),
                playbackPosition: 12_345,
                isPaused: true,
                contextTitle: "Queen Essentials",
                contextURI: URL(string: "spotify:album:queen")!
            )
        )

        // Assert all 5 streams emitted concrete DTOs.
        XCTAssertEqual(playerStates.last?.track?.name, "Bohemian Rhapsody")
        XCTAssertEqual(playerStates.last?.track?.uri, "spotify:track:bohemian")
        XCTAssertEqual(playerStates.last?.playbackPosition, 12_345)
        XCTAssertEqual(playerStates.last?.isPaused, true)

        XCTAssertEqual(playerContexts.last?.title, "Queen Essentials")
        XCTAssertEqual(playerContexts.last?.type, "album")
        XCTAssertEqual(playerContexts.last?.uri, "spotify:album:queen")

        XCTAssertEqual(connectionStatuses.last?.connected, true)
        XCTAssertEqual(capabilities.last?.canPlayOnDemand, true)
        XCTAssertEqual(userStatuses.last?.code, 0)
        XCTAssertEqual(userStatuses.last?.shortMessage, "OK")

        // Disconnect tears down subscriptions and emits disconnected ConnectionStatus & UserStatus.
        remoteManager.disconnect { _ in }
        XCTAssertEqual(remote.stubPlayerAPI.unsubscribeCount, 1)
        XCTAssertEqual(remote.stubUserAPI.unsubscribeCount, 1)
        XCTAssertEqual(connectionStatuses.last?.connected, false)
        XCTAssertEqual(userStatuses.last?.code, 1)
        XCTAssertEqual(userStatuses.last?.shortMessage, "NOT_LOGGED_IN")
    }

    func testPlayerStreamCoordinatorDeliversInitialStateToLateJoiningStream() {
        let remote = StubAppRemote()
        let coordinator = PlayerStreamCoordinator()
        coordinator.setAppRemote(remote)

        // Subscribe to playerState first and receive a delegate state push.
        var stateEvents: [PlayerStateDto] = []
        let cancelState = coordinator.listenPlayerState { stateEvents.append($0) }
        let initial = FakePlayerState(
            track: FakeTrack(name: "Idle Track", uri: "spotify:track:idle"),
            isPaused: true,
            contextTitle: "Chill Mix",
            contextURI: URL(string: "spotify:playlist:chill")!
        )
        coordinator.playerStateDidChange(initial)
        XCTAssertEqual(stateEvents.count, 1)

        // Late-joining playerContext receives cached state immediately without re-subscribing or fetching.
        var contextEvents: [PlayerContextDto] = []
        let cancelContext = coordinator.listenPlayerContext { contextEvents.append($0) }
        XCTAssertEqual(remote.stubPlayerAPI.subscribeCount, 1)
        XCTAssertEqual(remote.stubPlayerAPI.getPlayerStateCount, 0)
        XCTAssertEqual(contextEvents.count, 1)
        XCTAssertEqual(contextEvents.first?.title, "Chill Mix")
        XCTAssertEqual(contextEvents.first?.uri, "spotify:playlist:chill")

        // Cancel both listeners -> cached state is cleared so next subscription starts fresh.
        cancelState()
        cancelContext()

        // When subscribe confirms without an earlier delegate push, late-joining stream falls back to getPlayerState.
        remote.stubPlayerAPI.stubPlayerState = FakePlayerState(
            track: FakeTrack(name: "Fetched Track", uri: "spotify:track:fetched"),
            contextTitle: "Fetched Context",
            contextURI: URL(string: "spotify:album:fetched")!
        )
        var fetchedContexts: [PlayerContextDto] = []
        var fetchedStates: [PlayerStateDto] = []
        let cancelContext2 = coordinator.listenPlayerContext { fetchedContexts.append($0) }
        XCTAssertEqual(fetchedContexts.count, 0)

        let cancelState2 = coordinator.listenPlayerState { fetchedStates.append($0) }
        XCTAssertEqual(remote.stubPlayerAPI.subscribeCount, 2)
        XCTAssertEqual(remote.stubPlayerAPI.getPlayerStateCount, 1)
        XCTAssertEqual(fetchedStates.count, 1)
        XCTAssertEqual(fetchedStates.first?.track?.name, "Fetched Track")

        cancelState2()
        cancelContext2()
    }

    func testTeardownAppRemoteUnsubscribesStreamsBeforeDisconnecting() {
        var events: [String] = []
        let remote = StubAppRemote()
        remote.stubIsConnected = true
        remote.stubPlayerAPI.onUnsubscribe = { events.append("unsubscribePlayerState") }
        remote.stubUserAPI.onUnsubscribe = { events.append("unsubscribeCapabilities") }
        remote.onDisconnect = { events.append("disconnect") }

        let remoteManager = RemoteManager(appRemoteFactory: { _ in remote })
        let cancelPlayer = remoteManager.playerStreamCoordinator.listenPlayerState { _ in }
        let cancelCaps = remoteManager.capabilitiesHandler.listen { _ in }
        defer {
            cancelPlayer()
            cancelCaps()
        }

        remoteManager.attachAppRemote(remote)
        XCTAssertEqual(remote.stubPlayerAPI.subscribeCount, 1)
        XCTAssertEqual(remote.stubUserAPI.subscribeCount, 1)

        remoteManager.disconnect { _ in }

        XCTAssertEqual(
            events,
            ["unsubscribePlayerState", "unsubscribeCapabilities", "disconnect"]
        )
    }

    func testSubscribeFailureClearsDelegateAndAllowsCleanRetry() {
        let subscribeError = NSError(
            domain: "SpotifyTest",
            code: 500,
            userInfo: [NSLocalizedDescriptionKey: "IPC subscribe failed"]
        )

        // PlayerStreamCoordinator
        let playerRemote = StubAppRemote()
        playerRemote.stubPlayerAPI.nextSubscribeError = subscribeError
        let playerCoordinator = PlayerStreamCoordinator()
        playerCoordinator.setAppRemote(playerRemote)

        let cancelFailedPlayer = playerCoordinator.listenPlayerState { _ in }
        XCTAssertEqual(playerRemote.stubPlayerAPI.subscribeCount, 1)
        XCTAssertNil(playerRemote.stubPlayerAPI.delegate)

        cancelFailedPlayer()
        XCTAssertEqual(playerRemote.stubPlayerAPI.unsubscribeCount, 0)
        XCTAssertNil(playerRemote.stubPlayerAPI.delegate)

        // Retry succeeds after clearing error.
        playerRemote.stubPlayerAPI.nextSubscribeError = nil
        let cancelRetryPlayer = playerCoordinator.listenPlayerState { _ in }
        XCTAssertEqual(playerRemote.stubPlayerAPI.subscribeCount, 2)
        XCTAssertTrue(playerRemote.stubPlayerAPI.delegate === playerCoordinator)
        cancelRetryPlayer()
        XCTAssertEqual(playerRemote.stubPlayerAPI.unsubscribeCount, 1)
        XCTAssertNil(playerRemote.stubPlayerAPI.delegate)

        // CapabilitiesHandler
        let capsRemote = StubAppRemote()
        capsRemote.stubUserAPI.nextSubscribeError = subscribeError
        let capabilitiesHandler = CapabilitiesHandler()
        capabilitiesHandler.setAppRemote(capsRemote)

        let cancelFailedCaps = capabilitiesHandler.listen { _ in }
        XCTAssertEqual(capsRemote.stubUserAPI.subscribeCount, 1)
        XCTAssertNil(capsRemote.stubUserAPI.delegate)

        cancelFailedCaps()
        XCTAssertEqual(capsRemote.stubUserAPI.unsubscribeCount, 0)
        XCTAssertNil(capsRemote.stubUserAPI.delegate)

        // Retry succeeds after clearing error.
        capsRemote.stubUserAPI.nextSubscribeError = nil
        let cancelRetryCaps = capabilitiesHandler.listen { _ in }
        XCTAssertEqual(capsRemote.stubUserAPI.subscribeCount, 2)
        XCTAssertTrue(capsRemote.stubUserAPI.delegate === capabilitiesHandler)
        cancelRetryCaps()
        XCTAssertEqual(capsRemote.stubUserAPI.unsubscribeCount, 1)
        XCTAssertNil(capsRemote.stubUserAPI.delegate)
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

    func testSpotifyDtoMapperMapsContentTypesAndContentItemDto() {
        XCTAssertEqual(SpotifyDtoMapper.sdkContentType(.defaultType), SPTAppRemoteContentTypeDefault)
        XCTAssertEqual(SpotifyDtoMapper.sdkContentType(.navigation), SPTAppRemoteContentTypeNavigation)
        XCTAssertEqual(SpotifyDtoMapper.sdkContentType(.fitness), SPTAppRemoteContentTypeFitness)
        XCTAssertEqual(SpotifyDtoMapper.sdkContentType(.gaming), SPTAppRemoteContentTypeGaming)
        XCTAssertEqual(SpotifyDtoMapper.sdkContentType(.automotive), SPTAppRemoteContentTypeDefault)
        XCTAssertEqual(SpotifyDtoMapper.sdkContentType(.wake), SPTAppRemoteContentTypeDefault)
        XCTAssertEqual(SpotifyDtoMapper.sdkContentType(.sleep), SPTAppRemoteContentTypeDefault)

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
        let dto = SpotifyDtoMapper.contentItemDto(fakeItem)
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

    // MARK: - Guarded Command Handlers (Player, Library, Image) & Nil Sub-API Fail-Fast

    func testPlayerHandlerToggleShuffleToggleRepeatAndRelativeSeekClamping() {
        let remote = StubAppRemote()
        let remoteManager = RemoteManager()
        remoteManager.attachAppRemote(remote)
        let playerHandler = PlayerHandler(remoteManager: remoteManager)

        // toggleShuffle: false -> true, then true -> false
        remote.stubPlayerAPI.stubPlayerState = FakePlayerState(
            playbackOptions: FakePlaybackOptions(isShuffling: false, repeatMode: .off)
        )
        var toggleShuffleResult1: Result<Void, Error>?
        playerHandler.toggleShuffle { toggleShuffleResult1 = $0 }
        if case .failure(let err) = toggleShuffleResult1 {
            XCTFail("Unexpected error: \(err)")
        }

        remote.stubPlayerAPI.stubPlayerState = FakePlayerState(
            playbackOptions: FakePlaybackOptions(isShuffling: true, repeatMode: .off)
        )
        var toggleShuffleResult2: Result<Void, Error>?
        playerHandler.toggleShuffle { toggleShuffleResult2 = $0 }
        if case .failure(let err) = toggleShuffleResult2 {
            XCTFail("Unexpected error: \(err)")
        }
        XCTAssertEqual(remote.stubPlayerAPI.shuffleValues, [true, false])

        // toggleRepeat: off -> context -> track -> off
        for mode in [
            SPTAppRemotePlaybackOptionsRepeatMode.off,
            .context,
            .track,
        ] {
            remote.stubPlayerAPI.stubPlayerState = FakePlayerState(
                playbackOptions: FakePlaybackOptions(isShuffling: false, repeatMode: mode)
            )
            var res: Result<Void, Error>?
            playerHandler.toggleRepeat { res = $0 }
            if case .failure(let err) = res {
                XCTFail("Unexpected error: \(err)")
            }
        }
        XCTAssertEqual(remote.stubPlayerAPI.repeatModes, [.context, .track, .off])

        // seekToRelativePosition: positive shift & clamping at 0 for negative overflow
        remote.stubPlayerAPI.stubPlayerState = FakePlayerState(playbackPosition: 5_000)
        var seekForward: Result<Void, Error>?
        playerHandler.seekToRelativePosition(relativeMilliseconds: 3_000) { seekForward = $0 }
        if case .failure(let err) = seekForward {
            XCTFail("Unexpected error: \(err)")
        }
        var seekClamped: Result<Void, Error>?
        playerHandler.seekToRelativePosition(relativeMilliseconds: -20_000) { seekClamped = $0 }
        if case .failure(let err) = seekClamped {
            XCTFail("Unexpected error: \(err)")
        }
        XCTAssertEqual(remote.stubPlayerAPI.seekPositions, [8_000, 0])
    }

    func testPlayerHandlerSkipToIndexCommandsAndCrossfadeState() {
        let remote = StubAppRemote()
        let remoteManager = RemoteManager()
        remoteManager.attachAppRemote(remote)
        let playerHandler = PlayerHandler(remoteManager: remoteManager)

        // skipToIndex success
        remote.stubContentAPI.stubContentItem = FakeContentItem(
            id: "pl_1",
            uri: "spotify:playlist:abc"
        )
        var skipResult: Result<Void, Error>?
        playerHandler.skipToIndex(spotifyUri: "spotify:playlist:abc", trackIndex: 4) {
            skipResult = $0
        }
        if case .failure(let err) = skipResult {
            XCTFail("Expected skipToIndex success, got \(err)")
        }
        XCTAssertEqual(remote.stubContentAPI.fetchedURIs, ["spotify:playlist:abc"])
        XCTAssertEqual(remote.stubPlayerAPI.skippedToIndexCalls.count, 1)
        XCTAssertEqual(remote.stubPlayerAPI.skippedToIndexCalls.first?.uri, "spotify:playlist:abc")
        XCTAssertEqual(remote.stubPlayerAPI.skippedToIndexCalls.first?.index, 4)

        // skipToIndex with nil content item -> argumentError
        remote.stubContentAPI.stubContentItem = nil
        var missingItemResult: Result<Void, Error>?
        playerHandler.skipToIndex(spotifyUri: "spotify:playlist:missing", trackIndex: 0) {
            missingItemResult = $0
        }
        guard case .failure(let missingErr) = missingItemResult,
              let missingPigeon = missingErr as? PigeonError else {
            return XCTFail("Expected argumentError when content item is nil")
        }
        XCTAssertEqual(missingPigeon.code, SpotifyErrorCode.argumentError)

        // getCrossfadeState success & empty error
        remote.stubPlayerAPI.stubCrossfadeState = FakeCrossfadeState(isEnabled: true, duration: 4000)
        var crossfadeResult: Result<CrossfadeStateDto?, Error>?
        playerHandler.getCrossfadeState { crossfadeResult = $0 }
        guard case .success(let crossfadeDto) = crossfadeResult else {
            return XCTFail("Expected crossfadeState success")
        }
        XCTAssertEqual(crossfadeDto?.isEnabled, true)
        XCTAssertEqual(crossfadeDto?.duration, 4000)

        remote.stubPlayerAPI.stubCrossfadeState = nil
        var emptyCrossfade: Result<CrossfadeStateDto?, Error>?
        playerHandler.getCrossfadeState { emptyCrossfade = $0 }
        guard case .failure(let emptyCfErr) = emptyCrossfade,
              let emptyCfPigeon = emptyCfErr as? PigeonError else {
            return XCTFail("Expected playerApiError when crossfade state is empty")
        }
        XCTAssertEqual(emptyCfPigeon.code, SpotifyErrorCode.playerApiError)

        // Basic playback commands & error code mapping
        var speedResult: Result<Void, Error>?
        playerHandler.setPodcastPlaybackSpeed(speed: .speed150) { speedResult = $0 }
        if case .failure(let err) = speedResult {
            XCTFail("Expected setPodcastPlaybackSpeed success, got \(err)")
        }
        XCTAssertEqual(remote.stubPlayerAPI.podcastSpeeds, [1.5])

        remote.stubPlayerAPI.nextCommandError = NSError(
            domain: "SpotifyTest",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: "Playback command failed"]
        )
        var pauseErrResult: Result<Void, Error>?
        playerHandler.pause { pauseErrResult = $0 }
        guard case .failure(let pauseErr) = pauseErrResult,
              let pausePigeon = pauseErr as? PigeonError else {
            return XCTFail("Expected PigeonError on pause failure")
        }
        XCTAssertEqual(pausePigeon.code, SpotifyErrorCode.playerApiError)
    }

    func testPlayerHandlerFailsFastWhenSubApisAreNilWithoutHanging() {
        let remote = StubAppRemote()
        remote.nilPlayerAPI = true
        let remoteManager = RemoteManager()
        remoteManager.attachAppRemote(remote)
        let playerHandler = PlayerHandler(remoteManager: remoteManager)

        func assertPlayerApiNilFailsFast<T>(
            expectedCode: String = SpotifyErrorCode.playerApiError,
            _ invoke: (@escaping (Result<T, Error>) -> Void) -> Void,
            file: StaticString = #filePath,
            line: UInt = #line
        ) {
            var completed = false
            invoke { result in
                completed = true
                guard case .failure(let err) = result, let pigeon = err as? PigeonError else {
                    XCTFail("Expected PigeonError failure", file: file, line: line)
                    return
                }
                XCTAssertEqual(pigeon.code, expectedCode, file: file, line: line)
            }
            XCTAssertTrue(completed, "Completion must be invoked immediately when sub-API is nil", file: file, line: line)
        }

        assertPlayerApiNilFailsFast { playerHandler.getPlayerState(completion: $0) }
        assertPlayerApiNilFailsFast { playerHandler.play(spotifyUri: "spotify:track:1", asRadio: false, completion: $0) }
        assertPlayerApiNilFailsFast { playerHandler.pause(completion: $0) }
        assertPlayerApiNilFailsFast { playerHandler.resume(completion: $0) }
        assertPlayerApiNilFailsFast { playerHandler.queueTrack(spotifyUri: "spotify:track:1", completion: $0) }
        assertPlayerApiNilFailsFast { playerHandler.skipNext(completion: $0) }
        assertPlayerApiNilFailsFast { playerHandler.skipPrevious(completion: $0) }
        assertPlayerApiNilFailsFast { playerHandler.skipToIndex(spotifyUri: "spotify:playlist:1", trackIndex: 0, completion: $0) }
        assertPlayerApiNilFailsFast { playerHandler.seekTo(positionedMilliseconds: 1000, completion: $0) }
        assertPlayerApiNilFailsFast { playerHandler.seekToRelativePosition(relativeMilliseconds: 500, completion: $0) }
        assertPlayerApiNilFailsFast { playerHandler.getCrossfadeState(completion: $0) }
        assertPlayerApiNilFailsFast { playerHandler.setShuffle(shuffle: true, completion: $0) }
        assertPlayerApiNilFailsFast { playerHandler.toggleShuffle(completion: $0) }
        assertPlayerApiNilFailsFast { playerHandler.setRepeatMode(repeatMode: .track, completion: $0) }
        assertPlayerApiNilFailsFast { playerHandler.toggleRepeat(completion: $0) }
        assertPlayerApiNilFailsFast(expectedCode: SpotifyErrorCode.setPodcastPlaybackSpeedError) {
            playerHandler.setPodcastPlaybackSpeed(speed: .speed200, completion: $0)
        }

        // Also verify skipToIndex fails fast when contentAPI is nil even if playerAPI is present.
        remote.nilPlayerAPI = false
        remote.nilContentAPI = true
        assertPlayerApiNilFailsFast {
            playerHandler.skipToIndex(spotifyUri: "spotify:playlist:1", trackIndex: 0, completion: $0)
        }
    }

    func testLibraryHandlerSuccessErrorAndNilUserApiFailFast() {
        let remote = StubAppRemote()
        let remoteManager = RemoteManager()
        remoteManager.attachAppRemote(remote)
        let libraryHandler = LibraryHandler(remoteManager: remoteManager)

        // addToLibrary & removeFromLibrary success
        var addResult: Result<Void, Error>?
        libraryHandler.addToLibrary(spotifyUri: "spotify:track:1") { addResult = $0 }
        if case .failure(let err) = addResult { XCTFail("Unexpected error: \(err)") }
        XCTAssertEqual(remote.stubUserAPI.addedURIs, ["spotify:track:1"])

        var removeResult: Result<Void, Error>?
        libraryHandler.removeFromLibrary(spotifyUri: "spotify:track:1") { removeResult = $0 }
        if case .failure(let err) = removeResult { XCTFail("Unexpected error: \(err)") }
        XCTAssertEqual(remote.stubUserAPI.removedURIs, ["spotify:track:1"])

        // getCapabilities success
        remote.stubUserAPI.stubCapabilities = FakeUserCapabilities(canPlayOnDemand: true)
        var capResult: Result<CapabilitiesDto?, Error>?
        libraryHandler.getCapabilities { capResult = $0 }
        guard case .success(let capDto) = capResult else {
            return XCTFail("Expected capabilities success")
        }
        XCTAssertEqual(capDto?.canPlayOnDemand, true)

        // getLibraryState success
        remote.stubUserAPI.stubLibraryState = FakeLibraryState(
            uri: "spotify:track:1",
            isAdded: true,
            canAdd: true
        )
        var stateResult: Result<LibraryStateDto?, Error>?
        libraryHandler.getLibraryState(spotifyUri: "spotify:track:1") { stateResult = $0 }
        guard case .success(let stateDto) = stateResult else {
            return XCTFail("Expected library state success")
        }
        XCTAssertEqual(stateDto?.uri, "spotify:track:1")
        XCTAssertEqual(stateDto?.isSaved, true)
        XCTAssertEqual(stateDto?.canSave, true)

        // Error paths use centralized SpotifyErrorCode constants
        let sdkError = NSError(
            domain: "SpotifyTest",
            code: 2,
            userInfo: [NSLocalizedDescriptionKey: "UserAPI failure"]
        )
        remote.stubUserAPI.nextMutationError = sdkError
        remote.stubUserAPI.nextCapabilitiesError = sdkError
        remote.stubUserAPI.nextLibraryStateError = sdkError

        var addErr: Result<Void, Error>?
        libraryHandler.addToLibrary(spotifyUri: "spotify:track:1") { addErr = $0 }
        if case .failure(let e) = addErr, let p = e as? PigeonError {
            XCTAssertEqual(p.code, SpotifyErrorCode.libraryError)
        } else {
            XCTFail("Expected libraryError")
        }

        var capErr: Result<CapabilitiesDto?, Error>?
        libraryHandler.getCapabilities { capErr = $0 }
        if case .failure(let e) = capErr, let p = e as? PigeonError {
            XCTAssertEqual(p.code, SpotifyErrorCode.getCapabilitiesError)
        } else {
            XCTFail("Expected getCapabilitiesError")
        }

        var stateErr: Result<LibraryStateDto?, Error>?
        libraryHandler.getLibraryState(spotifyUri: "spotify:track:1") { stateErr = $0 }
        if case .failure(let e) = stateErr, let p = e as? PigeonError {
            XCTAssertEqual(p.code, SpotifyErrorCode.fetchLibraryStateError)
        } else {
            XCTFail("Expected fetchLibraryStateError")
        }

        // nil userAPI fail-fast across all 4 methods
        remote.nilUserAPI = true
        var nilAdd: Result<Void, Error>?
        libraryHandler.addToLibrary(spotifyUri: "spotify:track:1") { nilAdd = $0 }
        XCTAssertEqual(nilAdd?.errorCode, SpotifyErrorCode.libraryError)

        var nilRemove: Result<Void, Error>?
        libraryHandler.removeFromLibrary(spotifyUri: "spotify:track:1") { nilRemove = $0 }
        XCTAssertEqual(nilRemove?.errorCode, SpotifyErrorCode.libraryError)

        var nilCaps: Result<CapabilitiesDto?, Error>?
        libraryHandler.getCapabilities { nilCaps = $0 }
        XCTAssertEqual(nilCaps?.errorCode, SpotifyErrorCode.getCapabilitiesError)

        var nilLibState: Result<LibraryStateDto?, Error>?
        libraryHandler.getLibraryState(spotifyUri: "spotify:track:1") { nilLibState = $0 }
        XCTAssertEqual(nilLibState?.errorCode, SpotifyErrorCode.fetchLibraryStateError)
    }

    func testImageHandlerSuccessErrorDisconnectedAndNilImageApiFailFast() {
        let remoteManager = RemoteManager()
        let imageHandler = ImageHandler(remoteManager: remoteManager)

        // Disconnected remote -> spotifyAppRemoteNull
        var disconnectedResult: Result<FlutterStandardTypedData?, Error>?
        imageHandler.getImage(imageUri: "spotify:image:abc", dimension: .medium) {
            disconnectedResult = $0
        }
        XCTAssertEqual(disconnectedResult?.errorCode, SpotifyErrorCode.spotifyAppRemoteNull)

        let remote = StubAppRemote()
        remoteManager.attachAppRemote(remote)

        // Success with valid UIImage
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2))
        remote.stubImageAPI.stubImage = renderer.image { ctx in
            UIColor.green.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        }
        var okResult: Result<FlutterStandardTypedData?, Error>?
        imageHandler.getImage(imageUri: "spotify:image:abc", dimension: .medium) { okResult = $0 }
        guard case .success(let typedData) = okResult else {
            return XCTFail("Expected image fetch success")
        }
        XCTAssertNotNil(typedData)
        XCTAssertFalse(typedData?.data.isEmpty ?? true)
        XCTAssertEqual(remote.stubImageAPI.requestedIdentifiers, ["spotify:image:abc"])
        XCTAssertEqual(remote.stubImageAPI.requestedSizes, [CGSize(width: 480, height: 480)])

        // Empty image -> imageApiError
        remote.stubImageAPI.stubImage = nil
        var emptyResult: Result<FlutterStandardTypedData?, Error>?
        imageHandler.getImage(imageUri: "spotify:image:empty", dimension: .small) { emptyResult = $0 }
        XCTAssertEqual(emptyResult?.errorCode, SpotifyErrorCode.imageApiError)

        // SDK error -> imageApiError
        remote.stubImageAPI.nextError = NSError(
            domain: "SpotifyTest",
            code: 3,
            userInfo: [NSLocalizedDescriptionKey: "Image load failed"]
        )
        var errResult: Result<FlutterStandardTypedData?, Error>?
        imageHandler.getImage(imageUri: "spotify:image:err", dimension: .thumbnail) { errResult = $0 }
        XCTAssertEqual(errResult?.errorCode, SpotifyErrorCode.imageApiError)

        // nil imageAPI fail-fast -> imageApiError
        remote.nilImageAPI = true
        var nilApiResult: Result<FlutterStandardTypedData?, Error>?
        imageHandler.getImage(imageUri: "spotify:image:nil", dimension: .large) { nilApiResult = $0 }
        XCTAssertEqual(nilApiResult?.errorCode, SpotifyErrorCode.imageApiError)
    }
}

private extension Result {
    var errorCode: String? {
        guard case .failure(let error) = self, let pigeonError = error as? PigeonError else {
            return nil
        }
        return pigeonError.code
    }
}
