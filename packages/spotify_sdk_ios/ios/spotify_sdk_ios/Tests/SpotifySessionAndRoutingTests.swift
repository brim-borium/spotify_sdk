import Flutter
import SpotifyiOS
import UIKit
import XCTest
@testable import spotify_sdk_ios

final class SpotifySessionAndRoutingTests: XCTestCase {
    // MARK: - Test Doubles

    private final class SpyAppRemote: SPTAppRemote {
        var stubIsConnected = false
        var connectCalls = 0
        var disconnectCalls = 0
        var authorizeCalls: [(uri: String, asRadio: Bool, scopes: [String]?)] = []
        var authorizeLaunchResult: Bool? = true
        var pendingAuthorizeHandler: ((Bool) -> Void)?
        var stubAuthParamsProvider: ((URL) -> [String: String]?)?

        init(configuration: SPTConfiguration) {
            let params = SPTAppRemoteConnectionParams(
                accessToken: nil,
                defaultImageSize: .zero,
                imageFormat: .JPEG
            )
            super.init(configuration: configuration, connectionParameters: params, logLevel: .none)
        }

        override var isConnected: Bool {
            return stubIsConnected
        }

        override func connect() {
            connectCalls += 1
        }

        override func disconnect() {
            disconnectCalls += 1
            stubIsConnected = false
        }

        override func authorizeAndPlayURI(
            _ playURI: String,
            asRadio: Bool,
            additionalScopes: [String]?,
            completionHandler: ((Bool) -> Void)?
        ) {
            authorizeCalls.append((playURI, asRadio, additionalScopes))
            if let immediateResult = authorizeLaunchResult {
                completionHandler?(immediateResult)
            } else {
                pendingAuthorizeHandler = completionHandler
            }
        }

        override func authorizationParameters(from url: URL) -> [String: String]? {
            if let provider = stubAuthParamsProvider {
                return provider(url)
            }
            return super.authorizationParameters(from: url)
        }
    }

    private final class SpySessionManager: SPTSessionManager {
        var openURLCalls: [URL] = []
        var openURLOptions: [[UIApplication.OpenURLOptionsKey: Any]] = []
        var openURLResult = false
        var openURLSideEffect: ((SpySessionManager, URL) -> Void)?

        var continueActivityCalls: [NSUserActivity] = []
        var continueActivityResult = false
        var continueActivitySideEffect: ((SpySessionManager, NSUserActivity) -> Void)?

        var initiatedScopes: [String] = []
        var initiatedEmptyScopeCount = 0

        override func initiateSession(
            with scope: SPTScope,
            options: AuthorizationOptions,
            campaign: String?
        ) {
            initiatedEmptyScopeCount += 1
        }

        override func initiateSession(
            withRawScope scope: String,
            options: AuthorizationOptions,
            campaign: String?
        ) {
            initiatedScopes.append(scope)
        }

        override func application(
            _ application: UIApplication,
            open URL: URL,
            options: [UIApplication.OpenURLOptionsKey: Any] = [:]
        ) -> Bool {
            openURLCalls.append(URL)
            openURLOptions.append(options)
            openURLSideEffect?(self, URL)
            return openURLResult
        }

        override func application(
            _ application: UIApplication,
            continue userActivity: NSUserActivity,
            restorationHandler: @escaping ([any UIUserActivityRestoring]?) -> Void
        ) -> Bool {
            continueActivityCalls.append(userActivity)
            continueActivitySideEffect?(self, userActivity)
            return continueActivityResult
        }
    }

    private func makeConnectRequest(
        clientId: String = "client_123",
        redirectUrl: String = "spotify-sdk://auth",
        spotifyUri: String = "spotify:track:invalid",
        asRadio: Bool = false,
        scope: String? = "app-remote-control",
        accessToken: String? = nil
    ) -> ConnectRequestDto {
        return ConnectRequestDto(
            clientId: clientId,
            redirectUrl: redirectUrl,
            spotifyUri: spotifyUri,
            asRadio: asRadio,
            playerName: "Spotify SDK",
            scope: scope,
            accessToken: accessToken
        )
    }

    // MARK: - RemoteManager.connect redirect validation

    func testConnectRejectsInsecureHttpAndUndeclaredCustomSchemeBeforeLaunchingSpotify() {
        var factoryCalls = 0
        let remoteManager = RemoteManager(
            appRemoteFactory: { config in
                factoryCalls += 1
                return SpyAppRemote(configuration: config)
            },
            registeredURLSchemesProvider: { ["spotify-sdk"] }
        )

        var httpResult: Result<Bool, Error>?
        remoteManager.connect(
            request: makeConnectRequest(redirectUrl: "http://127.0.0.1:8080/")
        ) { httpResult = $0 }
        guard case .failure(let httpError) = httpResult,
              let httpPigeon = httpError as? PigeonError else {
            return XCTFail("Expected PigeonError for insecure http:// redirect")
        }
        XCTAssertEqual(httpPigeon.code, SpotifyErrorCode.authenticationError)
        XCTAssertEqual(factoryCalls, 0)

        var undeclaredResult: Result<Bool, Error>?
        remoteManager.connect(
            request: makeConnectRequest(redirectUrl: "unregistered-app://auth")
        ) { undeclaredResult = $0 }
        guard case .failure(let undeclaredError) = undeclaredResult,
              let undeclaredPigeon = undeclaredError as? PigeonError else {
            return XCTFail("Expected PigeonError for undeclared custom scheme")
        }
        XCTAssertEqual(undeclaredPigeon.code, SpotifyErrorCode.authenticationError)
        XCTAssertTrue(undeclaredPigeon.message?.contains("CFBundleURLSchemes") == true)
        XCTAssertEqual(factoryCalls, 0)
    }

    // MARK: - RemoteManager.handleIncomingURL

    func testHandleIncomingURLSetsTokenAndConnectsAppRemote() {
        var createdRemotes: [SpyAppRemote] = []
        let remoteManager = RemoteManager(appRemoteFactory: { config in
            let remote = SpyAppRemote(configuration: config)
            remote.stubAuthParamsProvider = { url in
                guard url.scheme == "spotify-sdk" else { return nil }
                return [SPTAppRemoteAccessTokenKey: "tok_from_redirect"]
            }
            createdRemotes.append(remote)
            return remote
        })

        var connectResult: Result<Bool, Error>?
        remoteManager.connect(request: makeConnectRequest(accessToken: nil)) { connectResult = $0 }
        guard let remote = createdRemotes.first else {
            return XCTFail("Expected SpyAppRemote to be created")
        }
        XCTAssertEqual(remote.authorizeCalls.count, 1)
        XCTAssertEqual(remote.connectCalls, 0)
        XCTAssertTrue(remoteManager.hasPendingConnection)

        let handled = remoteManager.handleIncomingURL(
            URL(string: "spotify-sdk://auth#access_token=tok_from_redirect")!
        )
        XCTAssertTrue(handled)
        XCTAssertEqual(remote.connectionParameters.accessToken, "tok_from_redirect")
        XCTAssertEqual(remote.connectCalls, 1)

        // Complete the handshake via SPTAppRemoteDelegate.
        remote.stubIsConnected = true
        remoteManager.appRemoteDidEstablishConnection(remote)
        XCTAssertFalse(remoteManager.hasPendingConnection)
        guard case .success(let connected) = connectResult else {
            return XCTFail("Expected connect to succeed after redirect token")
        }
        XCTAssertTrue(connected)
    }

    func testHandleIncomingURLMapsErrorAndMissingTokenAndIgnoresUnrelatedURLs() {
        var createdRemotes: [SpyAppRemote] = []
        let remoteManager = RemoteManager(appRemoteFactory: { config in
            let remote = SpyAppRemote(configuration: config)
            // Mirror real SPTAppRemote.authorizationParameters(from:): nil only
            // when scheme differs, empty [:] for same-scheme URLs without params.
            remote.stubAuthParamsProvider = { url in
                guard url.scheme == config.redirectURL.scheme else { return nil }
                if url.absoluteString.contains("access_denied") {
                    return [SPTAppRemoteErrorDescriptionKey: "User denied access"]
                }
                return [:]
            }
            createdRemotes.append(remote)
            return remote
        })

        // Idle session ignores unrelated URLs cleanly.
        XCTAssertFalse(
            remoteManager.handleIncomingURL(URL(string: "other-app://open")!)
        )

        // Pending connect ignores unrelated scheme and same-scheme different-host URLs
        // (even when authorizationParameters returns non-nil empty [:]).
        var firstResult: Result<Bool, Error>?
        remoteManager.connect(request: makeConnectRequest(accessToken: nil)) { firstResult = $0 }
        XCTAssertFalse(
            remoteManager.handleIncomingURL(URL(string: "other-app://open")!)
        )
        XCTAssertFalse(
            remoteManager.handleIncomingURL(URL(string: "spotify-sdk://other-route")!)
        )
        XCTAssertTrue(remoteManager.hasPendingConnection)
        XCTAssertNotNil(remoteManager.appRemote)
        XCTAssertNil(firstResult)

        // Matching redirect URL with error fails completion and detaches remote.
        XCTAssertTrue(
            remoteManager.handleIncomingURL(
                URL(string: "spotify-sdk://auth#error=access_denied")!
            )
        )
        XCTAssertNil(remoteManager.appRemote)
        XCTAssertFalse(remoteManager.hasPendingConnection)
        guard case .failure(let err1) = firstResult, let pigeon1 = err1 as? PigeonError else {
            return XCTFail("Expected PigeonError on redirect error")
        }
        XCTAssertEqual(pigeon1.code, SpotifyErrorCode.authenticationTokenError)
        XCTAssertEqual(pigeon1.message, "User denied access")

        // Matching redirect URL with empty params fails with default message.
        var secondResult: Result<Bool, Error>?
        remoteManager.connect(request: makeConnectRequest(accessToken: nil)) { secondResult = $0 }
        XCTAssertTrue(
            remoteManager.handleIncomingURL(URL(string: "spotify-sdk://auth")!)
        )
        guard case .failure(let err2) = secondResult, let pigeon2 = err2 as? PigeonError else {
            return XCTFail("Expected PigeonError when token is missing")
        }
        XCTAssertEqual(pigeon2.code, SpotifyErrorCode.authenticationTokenError)
        XCTAssertEqual(pigeon2.message, "Failed to retrieve access token")

        // Already-connected session ignores both different-scheme AND same-scheme
        // unrelated URLs (where authorizationParameters returns [:]) without claiming them.
        var thirdResult: Result<Bool, Error>?
        remoteManager.connect(request: makeConnectRequest(accessToken: "tok_live")) {
            thirdResult = $0
        }
        let connectedRemote = createdRemotes.last!
        connectedRemote.stubIsConnected = true
        remoteManager.appRemoteDidEstablishConnection(connectedRemote)
        guard case .success(true) = thirdResult else {
            return XCTFail("Expected third connect to succeed")
        }
        XCTAssertFalse(
            remoteManager.handleIncomingURL(URL(string: "other-app://deep-link")!)
        )
        XCTAssertFalse(
            remoteManager.handleIncomingURL(URL(string: "spotify-sdk://other-route")!)
        )
        XCTAssertTrue(remoteManager.appRemote === connectedRemote)
    }

    func testSameSchemeUniversalLinksAreNotSwallowedByConnectedOrConnectingSession() {
        var createdRemotes: [SpyAppRemote] = []
        // Do not override stubAuthParamsProvider so real SPTAppRemote.authorizationParameters(from:)
        // runs and returns [:] for same-scheme https:// Universal Links.
        let remoteManager = RemoteManager(appRemoteFactory: { config in
            let remote = SpyAppRemote(configuration: config)
            createdRemotes.append(remote)
            return remote
        })
        let coordinator = SpotifySessionCoordinator(remoteManager: remoteManager)
        let plugin = SpotifySdkPlugin(coordinator: coordinator)

        var connectResult: Result<Bool, Error>?
        plugin.connectToSpotifyRemote(
            request: makeConnectRequest(
                redirectUrl: "https://example.com/spotify/callback",
                accessToken: nil
            )
        ) { connectResult = $0 }
        let remote = createdRemotes[0]

        // While connecting, unrelated https:// Universal Links on another host OR another path
        // must return false and must NOT detach or fail the pending connect.
        let otherHostActivity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
        otherHostActivity.webpageURL = URL(string: "https://other.example.org/spotify/callback")!
        XCTAssertFalse(
            plugin.application(
                UIApplication.shared,
                continue: otherHostActivity,
                restorationHandler: { _ in }
            )
        )

        let otherPathActivity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
        otherPathActivity.webpageURL = URL(string: "https://example.com/products/42")!
        XCTAssertFalse(
            plugin.application(
                UIApplication.shared,
                continue: otherPathActivity,
                restorationHandler: { _ in }
            )
        )
        XCTAssertTrue(remoteManager.hasPendingConnection)
        XCTAssertTrue(remoteManager.appRemote === remote)
        XCTAssertNil(connectResult)

        // Complete the connection.
        remote.stubIsConnected = true
        remoteManager.appRemoteDidEstablishConnection(remote)
        guard case .success(true) = connectResult else {
            return XCTFail("Expected connect to succeed after unrelated Universal Links")
        }

        // While already connected, unrelated https:// Universal Links must NOT be claimed.
        let postConnectActivity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
        postConnectActivity.webpageURL = URL(string: "https://example.com/articles/hello")!
        XCTAssertFalse(
            plugin.application(
                UIApplication.shared,
                continue: postConnectActivity,
                restorationHandler: { _ in }
            )
        )
        XCTAssertTrue(remoteManager.appRemote === remote)
    }

    // MARK: - Disconnect-During-Connect & Supersede Cancellation

    func testDisconnectDuringPendingConnectFailsPendingCompletionAndSyncsStreams() {
        var createdRemotes: [SpyAppRemote] = []
        let remoteManager = RemoteManager(appRemoteFactory: { config in
            let remote = SpyAppRemote(configuration: config)
            createdRemotes.append(remote)
            return remote
        })

        var connectionEvents: [ConnectionStatusDto] = []
        let cancelConn = remoteManager.listenConnectionStatus { connectionEvents.append($0) }
        var userEvents: [UserStatusDto] = []
        let cancelUser = remoteManager.userStatusHandler.listen { userEvents.append($0) }
        defer {
            cancelConn()
            cancelUser()
        }

        var connectResult: Result<Bool, Error>?
        remoteManager.connect(request: makeConnectRequest(accessToken: "tok_1")) {
            connectResult = $0
        }
        XCTAssertTrue(remoteManager.hasPendingConnection)
        let pendingRemote = createdRemotes.first!

        var disconnectResult: Result<Bool, Error>?
        remoteManager.disconnect { disconnectResult = $0 }

        XCTAssertFalse(remoteManager.hasPendingConnection)
        XCTAssertNil(remoteManager.appRemote)
        XCTAssertNil(pendingRemote.delegate)
        guard case .failure(let connectErr) = connectResult,
              let connectPigeon = connectErr as? PigeonError else {
            return XCTFail("Expected pending connect to fail when disconnect() is called")
        }
        XCTAssertEqual(connectPigeon.code, SpotifyErrorCode.errorConnection)

        guard case .success(true) = disconnectResult else {
            return XCTFail("Expected disconnect() to succeed")
        }
        XCTAssertEqual(connectionEvents.last?.connected, false)
        XCTAssertEqual(userEvents.last?.code, 1)
        XCTAssertEqual(userEvents.last?.shortMessage, "NOT_LOGGED_IN")
    }

    func testSupersededConnectCancelsPreviousRequestAndTearsDownPreviousRemote() {
        var createdRemotes: [SpyAppRemote] = []
        let remoteManager = RemoteManager(appRemoteFactory: { config in
            let remote = SpyAppRemote(configuration: config)
            createdRemotes.append(remote)
            return remote
        })

        var firstResult: Result<Bool, Error>?
        remoteManager.connect(request: makeConnectRequest(accessToken: "tok_1")) {
            firstResult = $0
        }
        let firstRemote = createdRemotes[0]
        XCTAssertTrue(firstRemote.delegate === remoteManager)

        var secondResult: Result<Bool, Error>?
        remoteManager.connect(request: makeConnectRequest(accessToken: "tok_2")) {
            secondResult = $0
        }
        let secondRemote = createdRemotes[1]

        // First request was failed with cancellation and its delegate was cleared.
        guard case .failure(let firstErr) = firstResult,
              let firstPigeon = firstErr as? PigeonError else {
            return XCTFail("Expected first connect to fail as superseded")
        }
        XCTAssertEqual(firstPigeon.code, SpotifyErrorCode.authenticationCancelled)
        XCTAssertNil(firstRemote.delegate)
        XCTAssertTrue(remoteManager.appRemote === secondRemote)
        XCTAssertTrue(secondRemote.delegate === remoteManager)

        // Late delegate callbacks from the superseded remote must be ignored.
        remoteManager.appRemote(firstRemote, didFailConnectionAttemptWithError: nil)
        XCTAssertTrue(remoteManager.hasPendingConnection)
        XCTAssertNil(secondResult)

        // Establishing the second remote completes only the second request.
        secondRemote.stubIsConnected = true
        remoteManager.appRemoteDidEstablishConnection(secondRemote)
        XCTAssertFalse(remoteManager.hasPendingConnection)
        guard case .success(true) = secondResult else {
            return XCTFail("Expected second connect to succeed")
        }
    }

    func testReconnectTeardownDisconnectsOldRemoteRunsDetachHooksAndSyncsUserStatus() {
        var createdRemotes: [SpyAppRemote] = []
        let remoteManager = RemoteManager(appRemoteFactory: { config in
            let remote = SpyAppRemote(configuration: config)
            createdRemotes.append(remote)
            return remote
        })

        var detachHookCount = 0
        remoteManager.addDetachHook { detachHookCount += 1 }

        var userEvents: [UserStatusDto] = []
        let cancelUser = remoteManager.userStatusHandler.listen { userEvents.append($0) }
        var connEvents: [ConnectionStatusDto] = []
        let cancelConn = remoteManager.listenConnectionStatus { connEvents.append($0) }
        defer {
            cancelUser()
            cancelConn()
        }

        // Initial listen emits disconnected (code 1).
        XCTAssertEqual(userEvents.map(\.code), [1])

        // 1. Connect first remote -> attach automatically syncs UserStatus to OK (code 0).
        var firstResult: Result<Bool, Error>?
        remoteManager.connect(request: makeConnectRequest(accessToken: "tok_1")) {
            firstResult = $0
        }
        let firstRemote = createdRemotes[0]
        firstRemote.stubIsConnected = true
        remoteManager.appRemoteDidEstablishConnection(firstRemote)
        guard case .success(true) = firstResult else {
            return XCTFail("Expected first connect to succeed")
        }
        XCTAssertEqual(userEvents.map(\.code), [1, 0])
        XCTAssertEqual(connEvents.last?.connected, true)

        // 2. Reconnect with a new remote -> tears down connected first remote,
        // disconnects it, runs detach hooks, and drops UserStatus to 1 before re-attaching.
        var secondResult: Result<Bool, Error>?
        remoteManager.connect(request: makeConnectRequest(accessToken: "tok_2")) {
            secondResult = $0
        }
        let secondRemote = createdRemotes[1]
        XCTAssertEqual(firstRemote.disconnectCalls, 1)
        XCTAssertNil(firstRemote.delegate)
        XCTAssertEqual(detachHookCount, 1)
        XCTAssertEqual(userEvents.map(\.code), [1, 0, 1])

        secondRemote.stubIsConnected = true
        remoteManager.appRemoteDidEstablishConnection(secondRemote)
        guard case .success(true) = secondResult else {
            return XCTFail("Expected reconnect to succeed")
        }
        XCTAssertEqual(userEvents.map(\.code), [1, 0, 1, 0])
        XCTAssertTrue(remoteManager.appRemote === secondRemote)
    }

    func testAuthorizeAndPlayLaunchFailureIgnoresStaleRemoteAndMapsInstallState() {
        var createdRemotes: [SpyAppRemote] = []
        let remoteManager = RemoteManager(
            appRemoteFactory: { config in
                let remote = SpyAppRemote(configuration: config)
                remote.authorizeLaunchResult = nil
                createdRemotes.append(remote)
                return remote
            },
            installStateProvider: { .notInstalled }
        )

        var firstResult: Result<Bool, Error>?
        remoteManager.connect(request: makeConnectRequest(accessToken: nil)) { firstResult = $0 }
        let firstRemote = createdRemotes[0]

        // Supersede before firstRemote's authorizeAndPlayURI callback fires.
        var secondResult: Result<Bool, Error>?
        remoteManager.connect(request: makeConnectRequest(accessToken: nil)) { secondResult = $0 }
        let secondRemote = createdRemotes[1]

        // Stale launch failure on firstRemote must not affect secondRemote.
        firstRemote.pendingAuthorizeHandler?(false)
        XCTAssertTrue(remoteManager.hasPendingConnection)
        XCTAssertNil(secondResult)
        guard case .failure(let firstErr) = firstResult,
              let firstPigeon = firstErr as? PigeonError else {
            return XCTFail("Expected superseded first connect error")
        }
        XCTAssertEqual(firstPigeon.code, SpotifyErrorCode.authenticationCancelled)

        // Launch failure on active secondRemote detaches and reports spotifyNotInstalled.
        secondRemote.pendingAuthorizeHandler?(false)
        XCTAssertFalse(remoteManager.hasPendingConnection)
        XCTAssertNil(remoteManager.appRemote)
        guard case .failure(let secondErr) = secondResult,
              let secondPigeon = secondErr as? PigeonError else {
            return XCTFail("Expected spotifyNotInstalled error")
        }
        XCTAssertEqual(secondPigeon.code, SpotifyErrorCode.spotifyNotInstalled)
    }

    // MARK: - Coordinator & Plugin URL / NSUserActivity Routing

    func testHandleIncomingURLRoutesSwapTokenThenFallsBackToAppRemote() {
        var createdRemotes: [SpyAppRemote] = []
        let remoteManager = RemoteManager(appRemoteFactory: { config in
            let remote = SpyAppRemote(configuration: config)
            remote.stubAuthParamsProvider = { url in
                guard url.scheme == "spotify-sdk" else { return nil }
                return [SPTAppRemoteAccessTokenKey: "remote_token_abc"]
            }
            createdRemotes.append(remote)
            return remote
        })

        var createdSessionManagers: [SpySessionManager] = []
        let oauthHandler = OAuthHandler(sessionManagerFactory: { config, delegate in
            let manager = SpySessionManager(configuration: config, delegate: delegate)
            createdSessionManagers.append(manager)
            return manager
        })

        let coordinator = SpotifySessionCoordinator(
            remoteManager: remoteManager,
            oauthHandler: oauthHandler
        )
        let plugin = SpotifySdkPlugin(coordinator: coordinator)

        // 1. When getSwapToken is pending and SPTSessionManager handles the URL,
        // it intercepts before App Remote sees it.
        var swapResult1: Result<String, Error>?
        plugin.getSwapToken(
            request: SwapTokenRequestDto(
                clientId: "client_123",
                redirectUrl: "spotify-sdk://auth",
                scope: "user-read-email",
                tokenSwapUrl: nil
            )
        ) { swapResult1 = $0 }
        let manager1 = createdSessionManagers[0]
        manager1.openURLResult = true
        manager1.openURLSideEffect = { manager, _ in
            _ = manager.delegate?.sessionManager?(
                manager: manager,
                shouldRequestAccessTokenWith: "swap_code_1"
            )
        }

        let handledBySessionManager = plugin.application(
            UIApplication.shared,
            open: URL(string: "spotify-sdk://auth?code=swap_code_1")!,
            options: [:]
        )
        XCTAssertTrue(handledBySessionManager)
        XCTAssertEqual(manager1.openURLCalls.count, 1)
        guard case .success("swap_code_1") = swapResult1 else {
            return XCTFail("Expected swap_code_1 via SPTSessionManager")
        }

        // 2. When SPTSessionManager returns false, OAuthHandler fallback parses
        // error=access_denied cleanly.
        var swapResult2: Result<String, Error>?
        plugin.getSwapToken(
            request: SwapTokenRequestDto(
                clientId: "client_123",
                redirectUrl: "spotify-sdk://auth",
                scope: nil,
                tokenSwapUrl: nil
            )
        ) { swapResult2 = $0 }
        let manager2 = createdSessionManagers[1]
        manager2.openURLResult = false

        let handledByFallback = plugin.application(
            UIApplication.shared,
            open: URL(string: "spotify-sdk://auth?error=access_denied")!,
            options: [:]
        )
        XCTAssertTrue(handledByFallback)
        guard case .failure(let swapErr2) = swapResult2,
              let swapPigeon2 = swapErr2 as? PigeonError else {
            return XCTFail("Expected cancellation error from fallback URL handler")
        }
        XCTAssertEqual(swapPigeon2.code, SpotifyErrorCode.authenticationCancelled)

        // 3. With no pending swap token, URL routes to RemoteManager.handleIncomingURL.
        var connectResult: Result<Bool, Error>?
        plugin.connectToSpotifyRemote(request: makeConnectRequest(accessToken: nil)) {
            connectResult = $0
        }
        let remote = createdRemotes[0]
        let handledByRemote = plugin.application(
            UIApplication.shared,
            open: URL(string: "spotify-sdk://auth#access_token=remote_token_abc")!,
            options: [:]
        )
        XCTAssertTrue(handledByRemote)
        XCTAssertEqual(remote.connectionParameters.accessToken, "remote_token_abc")
        XCTAssertEqual(remote.connectCalls, 1)

        remote.stubIsConnected = true
        remoteManager.appRemoteDidEstablishConnection(remote)
        guard case .success(true) = connectResult else {
            return XCTFail("Expected App Remote connection to succeed")
        }
    }

    func testHandleIncomingUserActivityRoutesUniversalLinksForSwapAndAppRemote() {
        var createdRemotes: [SpyAppRemote] = []
        let remoteManager = RemoteManager(appRemoteFactory: { config in
            let remote = SpyAppRemote(configuration: config)
            remote.stubAuthParamsProvider = { url in
                guard url.scheme == "https", url.host == "example.com" else { return nil }
                return [SPTAppRemoteAccessTokenKey: "universal_link_token"]
            }
            createdRemotes.append(remote)
            return remote
        })

        var createdSessionManagers: [SpySessionManager] = []
        let oauthHandler = OAuthHandler(sessionManagerFactory: { config, delegate in
            let manager = SpySessionManager(configuration: config, delegate: delegate)
            createdSessionManagers.append(manager)
            return manager
        })

        let coordinator = SpotifySessionCoordinator(
            remoteManager: remoteManager,
            oauthHandler: oauthHandler
        )
        let plugin = SpotifySdkPlugin(coordinator: coordinator)

        // Non-browsing activity is ignored.
        let nonWebActivity = NSUserActivity(activityType: "com.example.handoff")
        XCTAssertFalse(
            plugin.application(
                UIApplication.shared,
                continue: nonWebActivity,
                restorationHandler: { _ in }
            )
        )

        // 1. Universal Link routed to pending swap token via SPTSessionManager.
        var swapResult1: Result<String, Error>?
        plugin.getSwapToken(
            request: SwapTokenRequestDto(
                clientId: "client_123",
                redirectUrl: "https://example.com/callback",
                scope: nil,
                tokenSwapUrl: nil
            )
        ) { swapResult1 = $0 }
        let manager1 = createdSessionManagers[0]
        manager1.continueActivityResult = true
        manager1.continueActivitySideEffect = { manager, _ in
            _ = manager.delegate?.sessionManager?(
                manager: manager,
                shouldRequestAccessTokenWith: "ul_swap_code"
            )
        }

        let swapActivity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
        swapActivity.webpageURL = URL(string: "https://example.com/callback?code=ul_swap_code")!
        XCTAssertTrue(
            plugin.application(
                UIApplication.shared,
                continue: swapActivity,
                restorationHandler: { _ in }
            )
        )
        guard case .success("ul_swap_code") = swapResult1 else {
            return XCTFail("Expected ul_swap_code via Universal Link")
        }

        // 2. Universal Link fallback when SPTSessionManager returns false.
        var swapResult2: Result<String, Error>?
        plugin.getSwapToken(
            request: SwapTokenRequestDto(
                clientId: "client_123",
                redirectUrl: "https://example.com/callback",
                scope: nil,
                tokenSwapUrl: nil
            )
        ) { swapResult2 = $0 }
        let manager2 = createdSessionManagers[1]
        manager2.continueActivityResult = false

        let fallbackActivity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
        fallbackActivity.webpageURL = URL(string: "https://example.com/callback?code=fallback_ul")!
        XCTAssertTrue(
            coordinator.handleIncomingUserActivity(fallbackActivity, application: UIApplication.shared)
        )
        guard case .success("fallback_ul") = swapResult2 else {
            return XCTFail("Expected fallback_ul via Universal Link fallback")
        }

        // 3. Universal Link routed to App Remote handleIncomingURL when no swap token pending.
        plugin.connectToSpotifyRemote(
            request: makeConnectRequest(
                redirectUrl: "https://example.com/callback",
                accessToken: nil
            )
        ) { _ in }
        let remote = createdRemotes[0]
        let remoteActivity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
        remoteActivity.webpageURL = URL(
            string: "https://example.com/callback#access_token=universal_link_token"
        )!
        XCTAssertTrue(
            plugin.application(
                UIApplication.shared,
                continue: remoteActivity,
                restorationHandler: { _ in }
            )
        )
        XCTAssertEqual(remote.connectionParameters.accessToken, "universal_link_token")
        XCTAssertEqual(remote.connectCalls, 1)
    }

    func testHandleOpenURLContextsForwardsOptionsAndShortCircuitsOnFirstMatch() {
        var createdSessionManagers: [SpySessionManager] = []
        let oauthHandler = OAuthHandler(sessionManagerFactory: { config, delegate in
            let manager = SpySessionManager(configuration: config, delegate: delegate)
            createdSessionManagers.append(manager)
            return manager
        })
        let coordinator = SpotifySessionCoordinator(oauthHandler: oauthHandler)

        var swapResult: Result<String, Error>?
        coordinator.getSwapToken(
            request: SwapTokenRequestDto(
                clientId: "client_123",
                redirectUrl: "spotify-sdk://auth",
                scope: "user-read-email",
                tokenSwapUrl: nil
            )
        ) { swapResult = $0 }
        let manager = createdSessionManagers[0]
        manager.openURLResult = false
        manager.openURLSideEffect = { mgr, url in
            if url.scheme == "spotify-sdk" {
                mgr.openURLResult = true
                _ = mgr.delegate?.sessionManager?(
                    manager: mgr,
                    shouldRequestAccessTokenWith: "scene_swap_code"
                )
            }
        }

        // Unrelated context is skipped; matching second context is claimed with options intact;
        // third context is never evaluated after short-circuiting.
        let contexts = [
            IncomingURLContext(
                url: URL(string: "other-app://open")!,
                sourceApplication: "com.other.app",
                annotation: "ignored",
                openInPlace: false
            ),
            IncomingURLContext(
                url: URL(string: "spotify-sdk://auth?code=scene_swap_code")!,
                sourceApplication: "com.spotify.client",
                annotation: "spotify-annotation",
                openInPlace: true
            ),
            IncomingURLContext(
                url: URL(string: "spotify-sdk://auth?code=should_not_run")!,
                sourceApplication: "com.spotify.client",
                annotation: nil,
                openInPlace: false
            ),
        ]

        XCTAssertTrue(coordinator.handleOpenURLContexts(contexts))
        XCTAssertEqual(manager.openURLCalls.count, 2)
        XCTAssertEqual(
            manager.openURLOptions[1][.sourceApplication] as? String,
            "com.spotify.client"
        )
        XCTAssertEqual(
            manager.openURLOptions[1][.annotation] as? String,
            "spotify-annotation"
        )
        XCTAssertEqual(manager.openURLOptions[1][.openInPlace] as? Bool, true)
        guard case .success("scene_swap_code") = swapResult else {
            return XCTFail("Expected scene_swap_code from scene URL context routing")
        }

        // Returns false when no active flow claims any context.
        XCTAssertFalse(
            coordinator.handleOpenURLContexts([
                IncomingURLContext(url: URL(string: "other-app://ignored")!)
            ])
        )
    }

    func testOAuthFallbackIgnoresUnrelatedUniversalLinkPathOnSameHost() {
        let oauthHandler = OAuthHandler()
        var swapResult: Result<String, Error>?
        oauthHandler.setPendingSwapTokenCompletionForTesting(
            redirectURL: URL(string: "https://example.com/spotify/callback")!
        ) { swapResult = $0 }

        let handledUnrelated = oauthHandler.handleSwapTokenCallbackURL(
            URL(string: "https://example.com/other/page")!
        )
        XCTAssertFalse(handledUnrelated)
        XCTAssertTrue(oauthHandler.hasPendingSwapToken)
        XCTAssertNil(swapResult)

        let handledMatching = oauthHandler.handleSwapTokenCallbackURL(
            URL(string: "https://example.com/spotify/callback/?code=ul_matched")!
        )
        XCTAssertTrue(handledMatching)
        XCTAssertFalse(oauthHandler.hasPendingSwapToken)
        guard case .success("ul_matched") = swapResult else {
            return XCTFail("Expected ul_matched for matching Universal Link path")
        }
    }

    func testPluginIsSpotifyInstalledUsesInjectedRemoteManagerWithoutGlobalSingleton() throws {
        let installedCoordinator = SpotifySessionCoordinator(
            remoteManager: RemoteManager(installStateProvider: { .installed })
        )
        let notInstalledCoordinator = SpotifySessionCoordinator(
            remoteManager: RemoteManager(installStateProvider: { .notInstalled })
        )

        let pluginA = SpotifySdkPlugin(coordinator: installedCoordinator)
        let pluginB = SpotifySdkPlugin(coordinator: notInstalledCoordinator)

        XCTAssertTrue(try pluginA.isSpotifyInstalled())
        XCTAssertFalse(try pluginB.isSpotifyInstalled())
    }
}
