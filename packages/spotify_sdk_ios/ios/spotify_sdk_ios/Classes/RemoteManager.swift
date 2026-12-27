import Flutter
import os.log
import SpotifyiOS

/// Deep injectable iOS App Remote session module owning `SPTAppRemote`
/// creation/teardown, `SPTAppRemoteDelegate`, pending connection completion
/// lifecycle, access-token callback URL handling, connection status stream
/// emission, and automatic `UserStatusHandler` synchronization on attach/detach.
class RemoteManager: NSObject, SPTAppRemoteDelegate {
    typealias AppRemoteFactory = (_ configuration: SPTConfiguration) -> SPTAppRemote
    typealias InstallStateProvider = () -> SpotifyInstallState
    typealias RegisteredURLSchemesProvider = () -> Set<String>?

    private let appRemoteFactory: AppRemoteFactory
    private let installStateProvider: InstallStateProvider
    private let registeredURLSchemesProvider: RegisteredURLSchemesProvider

    var appRemote: SPTAppRemote?
    let playerStreamCoordinator = PlayerStreamCoordinator()
    let capabilitiesHandler = CapabilitiesHandler()
    let userStatusHandler = UserStatusHandler()

    private var detachHooks: [() -> Void] = []
    private var connectionCompletion: ((Result<Bool, Error>) -> Void)?
    private var pendingRedirectURL: URL?
    private let connectionStatusEmitter = SingleEventStreamEmitter<ConnectionStatusDto>()

    var hasPendingConnection: Bool {
        return connectionCompletion != nil
    }

    init(
        appRemoteFactory: @escaping AppRemoteFactory = { configuration in
            SPTAppRemote(configuration: configuration, logLevel: .none)
        },
        installStateProvider: @escaping InstallStateProvider = {
            SpotifyInstallChecker.currentInstallState()
        },
        registeredURLSchemesProvider: @escaping RegisteredURLSchemesProvider = {
            RedirectURLMatcher.registeredAppURLSchemes()
        }
    ) {
        self.appRemoteFactory = appRemoteFactory
        self.installStateProvider = installStateProvider
        self.registeredURLSchemesProvider = registeredURLSchemesProvider
        super.init()
    }

    func addDetachHook(_ hook: @escaping () -> Void) {
        detachHooks.append(hook)
    }

    // MARK: - Guarded Sub-API Executors

    private func withSubAPI<API, T>(
        _ extract: (SPTAppRemote) -> API?,
        unavailableMessage: String,
        errorCode: String,
        completion: @escaping (Result<T, Error>) -> Void,
        _ block: (API) -> Void
    ) {
        guard let appRemote = appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        guard let subAPI = extract(appRemote) else {
            completion(
                .failure(
                    SpotifyErrorMapper.makeError(
                        code: errorCode,
                        message: unavailableMessage
                    )
                )
            )
            return
        }
        block(subAPI)
    }

    func withPlayerAPI<T>(
        errorCode: String = SpotifyErrorCode.playerApiError,
        completion: @escaping (Result<T, Error>) -> Void,
        _ block: (SPTAppRemotePlayerAPI) -> Void
    ) {
        withSubAPI(
            { $0.playerAPI },
            unavailableMessage: "PlayerAPI is not available",
            errorCode: errorCode,
            completion: completion,
            block
        )
    }

    func withUserAPI<T>(
        errorCode: String = SpotifyErrorCode.libraryError,
        completion: @escaping (Result<T, Error>) -> Void,
        _ block: (SPTAppRemoteUserAPI) -> Void
    ) {
        withSubAPI(
            { $0.userAPI },
            unavailableMessage: "UserAPI is not available",
            errorCode: errorCode,
            completion: completion,
            block
        )
    }

    func withImageAPI<T>(
        errorCode: String = SpotifyErrorCode.imageApiError,
        completion: @escaping (Result<T, Error>) -> Void,
        _ block: (SPTAppRemoteImageAPI) -> Void
    ) {
        withSubAPI(
            { $0.imageAPI },
            unavailableMessage: "ImageAPI is not available",
            errorCode: errorCode,
            completion: completion,
            block
        )
    }

    func withContentAPI<T>(
        errorCode: String = SpotifyErrorCode.contentApiError,
        completion: @escaping (Result<T, Error>) -> Void,
        _ block: (SPTAppRemoteContentAPI) -> Void
    ) {
        withSubAPI(
            { $0.contentAPI },
            unavailableMessage: "ContentAPI is not available",
            errorCode: errorCode,
            completion: completion,
            block
        )
    }

    static func voidCallback(
        errorCode: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) -> SPTAppRemoteCallback {
        return { _, error in
            if let error = error {
                completion(
                    .failure(
                        SpotifyErrorMapper.makeError(
                            code: errorCode,
                            message: error.localizedDescription
                        )
                    )
                )
            } else {
                completion(.success(()))
            }
        }
    }

    static func resultCallback<Expected, T>(
        errorCode: String,
        emptyMessage: String,
        completion: @escaping (Result<T, Error>) -> Void,
        onValue: @escaping (Expected) -> Void
    ) -> SPTAppRemoteCallback {
        return resultCallback(
            errorCode: errorCode,
            emptyError: { SpotifyErrorMapper.makeError(code: errorCode, message: emptyMessage) },
            completion: completion,
            onValue: onValue
        )
    }

    static func resultCallback<Expected, T>(
        errorCode: String,
        emptyError: @escaping () -> PigeonError,
        completion: @escaping (Result<T, Error>) -> Void,
        onValue: @escaping (Expected) -> Void
    ) -> SPTAppRemoteCallback {
        return { result, error in
            if let error = error {
                completion(
                    .failure(
                        SpotifyErrorMapper.makeError(
                            code: errorCode,
                            message: error.localizedDescription
                        )
                    )
                )
                return
            }
            guard let typed = result as? Expected else {
                completion(.failure(emptyError()))
                return
            }
            onValue(typed)
        }
    }

    // MARK: - Event Streams

    func listenConnectionStatus(
        sink: SpotifySdkApiPigeonEventSink<ConnectionStatusDto>
    ) -> () -> Void {
        return connectionStatusEmitter.listen(sink: sink)
    }

    func listenConnectionStatus(
        onEvent: @escaping (ConnectionStatusDto) -> Void
    ) -> () -> Void {
        return connectionStatusEmitter.listen(onEvent: onEvent)
    }

    func listenPlayerContext(
        sink: SpotifySdkApiPigeonEventSink<PlayerContextDto>
    ) -> () -> Void {
        return playerStreamCoordinator.listenPlayerContext(sink: sink)
    }

    func listenPlayerState(
        sink: SpotifySdkApiPigeonEventSink<PlayerStateDto>
    ) -> () -> Void {
        return playerStreamCoordinator.listenPlayerState(sink: sink)
    }

    func listenCapabilities(
        sink: SpotifySdkApiPigeonEventSink<CapabilitiesDto>
    ) -> () -> Void {
        return capabilitiesHandler.listen(sink: sink)
    }

    func listenUserStatus(
        sink: SpotifySdkApiPigeonEventSink<UserStatusDto>
    ) -> () -> Void {
        return userStatusHandler.listen(sink: sink)
    }

    // MARK: - App Remote Session Lifecycle

    func isSpotifyInstalled() -> Bool {
        return installStateProvider() == .installed
    }

    func connect(
        request: ConnectRequestDto,
        completion: @escaping (Result<Bool, Error>) -> Void
    ) {
        let clientID = request.clientId
        if clientID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            completion(.failure(SpotifyErrorMapper.authenticationError("Client ID is not set")))
            return
        }

        let rawRedirectURL = request.redirectUrl
        if rawRedirectURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            completion(.failure(SpotifyErrorMapper.authenticationError("Redirect URL is not set")))
            return
        }

        guard let redirectURL = URL(string: rawRedirectURL), redirectURL.scheme != nil else {
            completion(
                .failure(
                    SpotifyErrorMapper.makeError(
                        code: SpotifyErrorCode.errorConnecting,
                        message: "Redirect URL is not set or has invalid format"
                    )
                )
            )
            return
        }

        if let redirectError = RedirectURLMatcher.validateAppSwitchRedirectURL(
            redirectURL,
            rawRedirectURL: rawRedirectURL,
            registeredURLSchemes: registeredURLSchemesProvider()
        ) {
            completion(.failure(redirectError))
            return
        }

        failPendingConnection(
            with: SpotifyErrorMapper.makeError(
                code: SpotifyErrorCode.authenticationCancelled,
                message: "Previous connectToSpotifyRemote request was superseded by a new request"
            )
        )

        let configuration = SPTConfiguration(clientID: clientID, redirectURL: redirectURL)
        let newRemote = appRemoteFactory(configuration)
        newRemote.delegate = self
        newRemote.connectionParameters.accessToken = request.accessToken

        prepareAppRemote(newRemote)
        pendingRedirectURL = redirectURL
        connectionCompletion = completion

        let scopes = RemoteManager.parseAdditionalScopes(request.scope)

        if request.accessToken != nil {
            newRemote.connect()
        } else {
            newRemote.authorizeAndPlayURI(
                request.spotifyUri,
                asRadio: request.asRadio,
                additionalScopes: scopes
            ) { [weak self, weak newRemote] success in
                guard !success else {
                    return
                }
                let reportFailure = { [weak self, weak newRemote] in
                    guard let self = self,
                          let targetRemote = newRemote,
                          self.appRemote === targetRemote else {
                        return
                    }
                    self.detachAppRemote()
                    let error = SpotifyErrorMapper.authorizationLaunchError(
                        for: self.installStateProvider()
                    )
                    self.failPendingConnection(with: error)
                }
                if Thread.isMainThread {
                    reportFailure()
                } else {
                    DispatchQueue.main.async(execute: reportFailure)
                }
            }
        }
    }

    func disconnect(completion: @escaping (Result<Bool, Error>) -> Void) {
        failPendingConnection(
            with: SpotifyErrorMapper.makeError(
                code: SpotifyErrorCode.errorConnection,
                message: "Spotify connection attempt was cancelled by disconnect"
            )
        )
        teardownAppRemote()
        emitConnectionStatus(
            ConnectionStatusDto(
                connected: false,
                message: "Successfully disconnected from Spotify.",
                errorCode: nil,
                errorDetails: nil
            )
        )
        completion(.success(true))
    }

    /// Processes an incoming redirect URL for an App Remote authorization flow.
    ///
    /// Returns `true` if the URL was handled by the App Remote session (either
    /// initiating `appRemote.connect()` with the extracted token or failing a
    /// matching pending connection attempt), or `false` if the URL did not
    /// belong to an active App Remote flow.
    @discardableResult
    func handleIncomingURL(_ url: URL) -> Bool {
        guard let appRemote = appRemote else {
            guard hasPendingConnection, matchesPendingRedirectURL(url) else {
                return false
            }
            failPendingConnection(
                with: SpotifyErrorMapper.makeError(
                    code: SpotifyErrorCode.errorConnection,
                    message: "AppRemote is null"
                )
            )
            return true
        }

        let parameters = appRemote.authorizationParameters(from: url)
        if let token = parameters?[SPTAppRemoteAccessTokenKey], !token.isEmpty {
            appRemote.connectionParameters.accessToken = token
            appRemote.connect()
            return true
        }

        // `SPTAppRemote.authorizationParameters(from:)` returns `nil` only when
        // the URL scheme differs; same-scheme URLs (such as unrelated HTTPS
        // Universal Links or other routes on the app's custom scheme) return an
        // empty dictionary `[:]`. Always require an active pending connection
        // whose redirect URL matches before claiming or failing on non-token URLs.
        guard hasPendingConnection, matchesPendingRedirectURL(url) else {
            return false
        }

        let errorDescription =
            parameters?[SPTAppRemoteErrorDescriptionKey] ?? "Failed to retrieve access token"
        if !appRemote.isConnected {
            detachAppRemote()
        }
        failPendingConnection(
            with: SpotifyErrorMapper.makeError(
                code: SpotifyErrorCode.authenticationTokenError,
                message: errorDescription
            )
        )
        return true
    }

    /// Replaces any existing `SPTAppRemote` cleanly before starting a new
    /// connection attempt without prematurely subscribing stream handlers.
    func prepareAppRemote(_ appRemote: SPTAppRemote) {
        if let existing = self.appRemote, existing !== appRemote {
            teardownAppRemote()
        }
        self.appRemote = appRemote
    }

    /// Detaches all stream handlers and delegates while the remote is still
    /// connected (so native unsubscribe IPCs succeed), then disconnects any
    /// active `SPTAppRemote` session.
    func teardownAppRemote() {
        let existing = appRemote
        detachAppRemote()
        if let existing = existing, existing.isConnected {
            existing.disconnect()
        }
    }

    func attachAppRemote(_ appRemote: SPTAppRemote) {
        self.appRemote = appRemote
        playerStreamCoordinator.setAppRemote(appRemote)
        capabilitiesHandler.setAppRemote(appRemote)
        userStatusHandler.updateConnectionStatus(isConnected: true)
    }

    func detachAppRemote() {
        playerStreamCoordinator.setAppRemote(nil)
        capabilitiesHandler.setAppRemote(nil)
        detachHooks.forEach { $0() }
        appRemote?.delegate = nil
        appRemote = nil
        pendingRedirectURL = nil
        userStatusHandler.updateConnectionStatus(isConnected: false)
    }

    // MARK: - SPTAppRemoteDelegate

    func appRemoteDidEstablishConnection(_ appRemote: SPTAppRemote) {
        guard self.appRemote === appRemote else {
            return
        }
        attachAppRemote(appRemote)
        pendingRedirectURL = nil

        let pending = connectionCompletion
        connectionCompletion = nil
        pending?(.success(true))

        emitConnectionStatus(
            ConnectionStatusDto(
                connected: true,
                message: "Successfully connected to Spotify.",
                errorCode: nil,
                errorDetails: nil
            )
        )
    }

    func appRemote(_ appRemote: SPTAppRemote, didFailConnectionAttemptWithError error: Error?) {
        handleConnectionEnded(appRemote, error: error)
    }

    func appRemote(_ appRemote: SPTAppRemote, didDisconnectWithError error: Error?) {
        handleConnectionEnded(appRemote, error: error)
    }

    // MARK: - Scope Parsing & Helpers

    private func handleConnectionEnded(_ appRemote: SPTAppRemote, error: Error?) {
        guard self.appRemote === appRemote else {
            return
        }
        detachAppRemote()

        let mapped = SpotifyErrorMapper.mapConnectionError(error)
        emitConnectionStatus(makeDisconnectedStatus(mapped: mapped))
        failPendingConnection(with: SpotifyErrorMapper.connectionPigeonError(from: mapped))
    }

    static func parseAdditionalScopes(_ additionalScopes: String?) -> [String]? {
        let normalized = OAuthHandler.normalizeRawScope(additionalScopes)
        guard !normalized.isEmpty else {
            return nil
        }
        return normalized.components(separatedBy: " ")
    }

    private func failPendingConnection(with error: PigeonError) {
        let pending = connectionCompletion
        connectionCompletion = nil
        pendingRedirectURL = nil
        pending?(.failure(error))
    }

    private func emitConnectionStatus(_ dto: ConnectionStatusDto) {
        connectionStatusEmitter.emit(dto)
    }

    private func makeDisconnectedStatus(mapped: MappedConnectionError) -> ConnectionStatusDto {
        return ConnectionStatusDto(
            connected: false,
            message: mapped.message,
            errorCode: mapped.code,
            errorDetails: mapped.details
        )
    }

    private func matchesPendingRedirectURL(_ url: URL) -> Bool {
        guard let expected = pendingRedirectURL else {
            return true
        }
        return RedirectURLMatcher.matches(url, expected: expected)
    }
}

/// Single-listener event emitter guarded by a listener token so cancelling an
/// older subscription cannot clear a newer active listener.
final class SingleEventStreamEmitter<Event> {
    private var listenerToken: UUID?
    private var listener: ((Event) -> Void)?

    var isListening: Bool {
        return listener != nil
    }

    func listen(sink: SpotifySdkApiPigeonEventSink<Event>) -> () -> Void {
        return listen { event in
            sink.success(event)
        }
    }

    func listen(onEvent: @escaping (Event) -> Void) -> () -> Void {
        let token = UUID()
        listenerToken = token
        listener = onEvent
        return { [weak self] in
            guard let self = self, self.listenerToken == token else { return }
            self.listenerToken = nil
            self.listener = nil
        }
    }

    func emit(_ event: Event) {
        listener?(event)
    }
}

/// Shared weak-reference tracker that deduplicates `SPTAppRemote` native
/// subscriptions across reconnects and invokes teardown hooks when the active
/// `SPTAppRemote` instance changes or unsubscribes.
final class RemoteSubscriptionTracker {
    static let logSubsystem = "de.minimalme.spotify_sdk"

    static func makeLog(category: String) -> OSLog {
        return OSLog(subsystem: logSubsystem, category: category)
    }

    private(set) weak var appRemote: SPTAppRemote?
    private weak var subscribedAppRemote: SPTAppRemote?

    func isSubscribed(to remote: SPTAppRemote) -> Bool {
        return subscribedAppRemote === remote
    }

    func setAppRemote(
        _ newRemote: SPTAppRemote?,
        onDetach: (SPTAppRemote, _ wasSubscribed: Bool) -> Void
    ) {
        if let previous = appRemote, previous !== newRemote {
            let wasSubscribed = subscribedAppRemote === previous
            if wasSubscribed {
                subscribedAppRemote = nil
            }
            onDetach(previous, wasSubscribed)
        }
        appRemote = newRemote
        if newRemote == nil {
            subscribedAppRemote = nil
        }
    }

    /// Runs `subscribe` at most once per `currentRemote` instance, resetting
    /// the subscription marker if the callback reports an error so a later
    /// retry can re-subscribe cleanly.
    ///
    /// Returns `true` if a new native subscription was initiated, or `false` if
    /// `currentRemote` was already subscribed.
    @discardableResult
    func subscribeIfNeeded(
        for currentRemote: SPTAppRemote,
        subscribe: (_ onError: @escaping (Error) -> Void) -> Void
    ) -> Bool {
        if subscribedAppRemote === currentRemote {
            return false
        }
        subscribedAppRemote = currentRemote
        subscribe { [weak self, weak currentRemote] _ in
            if self?.subscribedAppRemote === currentRemote {
                self?.subscribedAppRemote = nil
            }
        }
        return true
    }

    /// Invokes `onUnsubscribe` for the currently tracked remote so callers can
    /// unsubscribe (when `wasSubscribed` is `true`) and always clear delegates
    /// even if an earlier subscribe attempt failed.
    func unsubscribeIfNeeded(
        onUnsubscribe: (SPTAppRemote, _ wasSubscribed: Bool) -> Void
    ) {
        guard let currentRemote = subscribedAppRemote ?? appRemote else {
            return
        }
        let wasSubscribed = subscribedAppRemote === currentRemote
        subscribedAppRemote = nil
        onUnsubscribe(currentRemote, wasSubscribed)
    }
}
