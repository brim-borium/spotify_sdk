import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:spotify_sdk_platform_interface/enums/connection_state_enum.dart';
import 'package:spotify_sdk_platform_interface/exceptions/spotify_exceptions.dart';
import 'package:spotify_sdk_platform_interface/models/connection_status.dart';
import 'package:spotify_sdk_platform_interface/models/reconnect_policy.dart';
import 'package:spotify_sdk_platform_interface/src/generated/spotify_sdk_api.g.dart';

/// Factory creating a one-shot [Timer] for exponential backoff scheduling.
typedef ReconnectTimerFactory = Timer Function(
  Duration duration,
  void Function() callback,
);

/// Callback that performs the underlying native App Remote connection attempt.
typedef AppRemoteConnector = Future<bool> Function(ConnectRequestDto request);

/// Callback that checks whether a caller-supplied access token is managed by
/// the configured PKCE auth client and therefore eligible for automatic
/// refresh on reconnect.
typedef ManagedAccessTokenMatcher = Future<bool> Function(String accessToken);

/// Callback that attempts to obtain a fresh access token before reconnecting.
typedef AccessTokenRefresher = Future<String?> Function();

/// Structured error tuple passed through lifecycle classification and emission.
final class _ConnectionError {
  const new({this.code, this.message, this.details});

  factory fromStatus(ConnectionStatus status) => _ConnectionError(
    code: status.errorCode,
    message: status.message,
    details: status.errorDetails,
  );

  factory fromException(SpotifyException error) => _ConnectionError(
    code: error.code,
    message: error.message,
    details: error.details?.toString(),
  );

  final String? code;
  final String? message;
  final String? details;

  static const String terminalCode = 'spotifyConnectionTerminated';

  bool get isTerminalSocketOrApp =>
      AppRemoteLifecycleManager.isTerminalSocketOrAppError(
        errorCode: code,
        message: message,
        details: details,
      );

  bool get isPermanentAuthOrInstall =>
      AppRemoteLifecycleManager.isPermanentAuthOrInstallError(
        errorCode: code,
        message: message,
        details: details,
      );

  String? get effectiveErrorCode {
    if (isTerminalSocketOrApp && (code?.isEmpty ?? true)) {
      return terminalCode;
    }
    return code;
  }

  String get effectiveMessage {
    final value = message;
    if (value != null && value.isNotEmpty) {
      return value;
    }
    return isTerminalSocketOrApp
        ? 'Spotify App Remote connection terminated.'
        : 'Spotify App Remote disconnected.';
  }

  SpotifyConnectionException toTerminalException({Object? cause}) =>
      SpotifyConnectionException(
        effectiveMessage,
        code: (code != null && code!.isNotEmpty) ? code : terminalCode,
        details: details ?? code,
        cause: cause,
      );
}

/// Deep module managing App Remote connection lifecycle state transitions,
/// opt-in exponential-backoff auto-reconnect, app-resume recovery, and
/// fail-fast classification for terminal errors (such as iOS `Socket SO_ERROR`
/// or a terminated Spotify app).
class AppRemoteLifecycleManager {
  /// Creates an [AppRemoteLifecycleManager].
  new({
    required this._connectNative,
    required this._disconnectNative,
    required this._nativeConnectionStatusStream,
    required this._mapAndLogError,
    this._isManagedAccessToken,
    this._refreshAccessToken,
    this._appLifecycleStream,
    ReconnectTimerFactory? timerFactory,
  }) : _timerFactory = timerFactory ?? Timer.new {
    _statusController = StreamController<ConnectionStatus>.broadcast(
      onListen: _ensureNativeMonitoring,
      onCancel: _maybeReleaseNativeMonitoring,
    );
  }

  final AppRemoteConnector _connectNative;
  final Future<bool> Function() _disconnectNative;
  final Stream<ConnectionStatus> Function() _nativeConnectionStatusStream;
  final SpotifyException Function(String method, Exception error)
  _mapAndLogError;
  final ManagedAccessTokenMatcher? _isManagedAccessToken;
  final AccessTokenRefresher? _refreshAccessToken;
  final Stream<AppLifecycleState>? _appLifecycleStream;
  final ReconnectTimerFactory _timerFactory;

  late final StreamController<ConnectionStatus> _statusController;
  // Cancelled in _maybeReleaseNativeMonitoring and dispose.
  // ignore: cancel_subscriptions
  StreamSubscription<ConnectionStatus>? _nativeStatusSubscription;
  // Cancelled in _detachLifecycleObserver and dispose.
  // ignore: cancel_subscriptions
  StreamSubscription<AppLifecycleState>? _lifecycleStreamSubscription;
  _FlutterAppLifecycleObserver? _bindingObserver;

  ReconnectPolicy _policy = ReconnectPolicy.disabled;
  ConnectRequestDto? _lastRequest;
  SpotifyConnectionState _state = SpotifyConnectionState.disconnected;
  int _retryCount = 0;
  int _sessionGeneration = 0;
  bool _userDisconnected = false;
  bool _isConnectInFlight = false;
  bool _allowResumeReconnect = false;
  bool _usesManagedAuthToken = false;
  bool _disposed = false;
  Timer? _retryTimer;

  /// Current active [ReconnectPolicy].
  ReconnectPolicy get policy => _policy;

  /// Current deterministic [SpotifyConnectionState].
  SpotifyConnectionState get currentState => _state;

  /// Shared broadcast stream of deterministic [ConnectionStatus] updates.
  Stream<ConnectionStatus> get connectionStatusStream =>
      _statusController.stream;

  /// Updates the active [ReconnectPolicy].
  ///
  /// Disabling the policy cancels any pending retry timer and detaches app
  /// lifecycle observers without tearing down an already-connected session.
  void configureReconnectPolicy(ReconnectPolicy policy) {
    _policy = policy;
    if (!policy.enabled) {
      _cancelRetryTimer();
    }
    _syncPolicyMonitoring();
  }

  /// Connects to Spotify App Remote using [request] and optional
  /// [reconnectPolicy], emitting deterministic `connecting` -> `connected` or
  /// `disconnected` statuses and failing fast on terminal errors.
  Future<bool> connect(
    ConnectRequestDto request, {
    ReconnectPolicy? reconnectPolicy,
  }) async {
    if (reconnectPolicy != null) {
      _policy = reconnectPolicy;
    }

    _cancelRetryTimer();
    final generation = ++_sessionGeneration;
    _lastRequest = request;
    _userDisconnected = false;
    _retryCount = 0;
    _allowResumeReconnect = false;
    _usesManagedAuthToken = false;
    _isConnectInFlight = true;

    _syncPolicyMonitoring();

    _emitStatus(
      const ConnectionStatus(
        'Connecting to Spotify...',
        null,
        null,
        connected: false,
        state: SpotifyConnectionState.connecting,
      ),
    );

    _usesManagedAuthToken = await _resolveUsesManagedAuthToken(request);
    if (_disposed || generation != _sessionGeneration) {
      return false;
    }

    try {
      final connected = await _connectNative(request);
      if (_disposed || generation != _sessionGeneration) {
        return connected;
      }
      _isConnectInFlight = false;
      if (connected) {
        _retryCount = 0;
        _allowResumeReconnect = true;
        _emitStatus(
          const ConnectionStatus(
            'Successfully connected to Spotify.',
            null,
            null,
            connected: true,
            state: SpotifyConnectionState.connected,
          ),
        );
      } else {
        _allowResumeReconnect = false;
        _emitStatus(
          const ConnectionStatus(
            'Failed to connect to Spotify.',
            'errorConnection',
            null,
            connected: false,
            state: SpotifyConnectionState.disconnected,
          ),
        );
      }
      return connected;
    } on Exception catch (e) {
      final mapped = _normalizeConnectionException(
        _mapAndLogError('connectToSpotifyRemote', e),
      );
      if (!_disposed && generation == _sessionGeneration) {
        _isConnectInFlight = false;
        _failFastDisconnect(
          _ConnectionError.fromException(mapped),
          reconnectAttempt: 0,
        );
      }
      throw mapped;
    }
  }

  /// Explicitly disconnects from Spotify App Remote, cancelling any scheduled
  /// reconnect timers and detaching lifecycle observers.
  Future<bool> disconnect() async {
    _userDisconnected = true;
    _allowResumeReconnect = false;
    _usesManagedAuthToken = false;
    _retryCount = 0;
    _lastRequest = null;
    _isConnectInFlight = false;
    _sessionGeneration++;
    _cancelRetryTimer();
    _detachLifecycleObserver();

    try {
      final result = await _disconnectNative();
      if (!_disposed) {
        _emitStatus(
          const ConnectionStatus(
            'Successfully disconnected from Spotify.',
            null,
            null,
            connected: false,
            state: SpotifyConnectionState.disconnected,
          ),
        );
      }
      return result;
    } on Exception catch (e) {
      throw _mapAndLogError('disconnect', e);
    } finally {
      _maybeReleaseNativeMonitoring();
    }
  }

  /// Releases all timers, lifecycle observers, and stream subscriptions.
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _sessionGeneration++;
    _cancelRetryTimer();
    _detachLifecycleObserver();
    final sub = _nativeStatusSubscription;
    _nativeStatusSubscription = null;
    await sub?.cancel();
    await _statusController.close();
  }

  /// Returns `true` when [errorCode], [message], or [details] matches an iOS
  /// `Socket SO_ERROR`, POSIX refused/broken socket, or terminated Spotify app
  /// failure that must fail fast rather than loop reconnect retries.
  static bool isTerminalSocketOrAppError({
    String? errorCode,
    String? message,
    String? details,
  }) {
    final codeLower = (errorCode ?? '').trim().toLowerCase();
    if (codeLower == 'spotifyconnectionterminated' ||
        codeLower == 'spotifyappterminated' ||
        codeLower == 'connectionterminated' ||
        codeLower == 'econnrefused' ||
        codeLower == 'epipe' ||
        codeLower == 'so_error') {
      return true;
    }
    final combined = '${errorCode ?? ''} ${message ?? ''} ${details ?? ''}'
        .toLowerCase();
    return combined.contains('so_error') ||
        combined.contains('socket error') ||
        combined.contains('econnrefused') ||
        combined.contains('connection refused') ||
        combined.contains('epipe') ||
        combined.contains('broken pipe') ||
        combined.contains('background wakeup') ||
        combined.contains('spotify app terminated') ||
        combined.contains('app terminated') ||
        combined.contains('spotify app is not running') ||
        combined.contains('app is not running');
  }

  /// Returns `true` when [errorCode], [message], or [details] represents a
  /// permanent auth or installation failure that should not be retried even on
  /// app resume.
  static bool isPermanentAuthOrInstallError({
    String? errorCode,
    String? message,
    String? details,
  }) {
    final code = errorCode ?? '';
    if (code.isEmpty) {
      return false;
    }
    final mapped = SpotifyException.fromErrorCode(
      code: code,
      message: message,
      details: details,
    );
    return mapped is SpotifyNotInstalledException ||
        mapped is SpotifyAuthenticationException ||
        mapped is SpotifyUserCancelledException ||
        mapped is SpotifyPremiumRequiredException ||
        mapped is SpotifyUnimplementedException;
  }

  static SpotifyException _normalizeConnectionException(
    SpotifyException error,
  ) {
    if (error is SpotifyConnectionException) {
      return error;
    }
    final info = _ConnectionError.fromException(error);
    if (info.isTerminalSocketOrApp) {
      return SpotifyConnectionException(
        error.message,
        code: _ConnectionError.terminalCode,
        details: error.details ?? error.code,
        cause: error.cause ?? error,
      );
    }
    return error;
  }

  bool get _shouldMonitorNative =>
      !_disposed &&
      (_statusController.hasListener ||
          (_policy.enabled && _lastRequest != null && !_userDisconnected));

  void _syncPolicyMonitoring() {
    if (_policy.enabled && _lastRequest != null && !_userDisconnected) {
      _ensureNativeMonitoring();
      if (_policy.reconnectOnAppResume) {
        _attachLifecycleObserver();
      } else {
        _detachLifecycleObserver();
      }
    } else {
      _detachLifecycleObserver();
      _maybeReleaseNativeMonitoring();
    }
  }

  void _ensureNativeMonitoring() {
    if (_disposed || _nativeStatusSubscription != null) {
      return;
    }
    _nativeStatusSubscription = _nativeConnectionStatusStream().listen(
      _handleNativeStatus,
      onError: _handleNativeError,
    );
  }

  void _maybeReleaseNativeMonitoring() {
    if (_shouldMonitorNative) {
      return;
    }
    final sub = _nativeStatusSubscription;
    _nativeStatusSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
  }

  void _attachLifecycleObserver() {
    if (_disposed) {
      return;
    }
    final externalStream = _appLifecycleStream;
    if (externalStream != null) {
      _lifecycleStreamSubscription ??= externalStream.listen(
        _handleAppLifecycleState,
      );
      return;
    }
    _bindingObserver ??= _FlutterAppLifecycleObserver(_handleAppLifecycleState);
    _bindingObserver!.attach();
  }

  void _detachLifecycleObserver() {
    final sub = _lifecycleStreamSubscription;
    _lifecycleStreamSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    _bindingObserver?.detach();
  }

  void _failFastDisconnect(
    _ConnectionError error, {
    required int reconnectAttempt,
    SpotifyConnectionException? streamError,
  }) {
    _cancelRetryTimer();
    _allowResumeReconnect =
        error.isTerminalSocketOrApp && !error.isPermanentAuthOrInstall;
    _emitStatus(
      ConnectionStatus(
        error.effectiveMessage,
        error.effectiveErrorCode,
        error.details,
        connected: false,
        state: SpotifyConnectionState.disconnected,
        reconnectAttempt: reconnectAttempt,
      ),
    );
    if (streamError != null) {
      _emitStreamError(streamError);
    }
  }

  void _emitStreamError(Object error, [StackTrace? stackTrace]) {
    if (_disposed ||
        _statusController.isClosed ||
        !_statusController.hasListener) {
      return;
    }
    _statusController.addError(error, stackTrace);
  }

  void _handleNativeStatus(ConnectionStatus status) {
    if (_disposed) {
      return;
    }

    if (status.connected) {
      if (_userDisconnected) {
        return;
      }
      _cancelRetryTimer();
      _retryCount = 0;
      _allowResumeReconnect = true;
      _emitStatus(
        ConnectionStatus(
          status.message,
          status.errorCode,
          status.errorDetails,
          connected: true,
          state: SpotifyConnectionState.connected,
        ),
      );
      return;
    }

    // Native disconnect while connect/reconnect attempt is in flight or after
    // explicit user disconnect: let the active operation drive state cleanly.
    if (_userDisconnected || _isConnectInFlight) {
      return;
    }

    // Ignore late native disconnect callbacks once a session has already
    // settled into disconnected (e.g., async event arriving after an initial
    // connect() failure rejected the method call, or after maxRetries).
    if (_state == SpotifyConnectionState.disconnected && _lastRequest != null) {
      return;
    }

    final error = _ConnectionError.fromStatus(status);
    if (error.isPermanentAuthOrInstall || error.isTerminalSocketOrApp) {
      final streamException =
          error.isTerminalSocketOrApp && !error.isPermanentAuthOrInstall
          ? error.toTerminalException()
          : null;
      _failFastDisconnect(
        error,
        reconnectAttempt: _retryCount,
        streamError: streamException,
      );
      return;
    }

    // If a reconnect cycle is already scheduled, ignore duplicate transient
    // disconnects so we do not burn retry attempts or reset backoff.
    if (_state == SpotifyConnectionState.reconnecting || _retryTimer != null) {
      return;
    }

    if (_policy.enabled && _policy.maxRetries > 0 && _lastRequest != null) {
      _allowResumeReconnect = true;
      _scheduleReconnect(error);
      return;
    }

    _allowResumeReconnect = _policy.enabled && _lastRequest != null;
    _emitStatus(
      ConnectionStatus(
        status.message,
        status.errorCode,
        status.errorDetails,
        connected: false,
        state: SpotifyConnectionState.disconnected,
      ),
    );
  }

  void _handleNativeError(Object error, StackTrace stackTrace) {
    if (_disposed) {
      return;
    }
    if (error is SpotifyException) {
      final info = _ConnectionError.fromException(error);
      if (info.isPermanentAuthOrInstall || info.isTerminalSocketOrApp) {
        _cancelRetryTimer();
      }
    }
    _emitStreamError(error, stackTrace);
  }

  void _handleAppLifecycleState(AppLifecycleState lifecycleState) {
    if (_disposed ||
        lifecycleState != AppLifecycleState.resumed ||
        !_policy.enabled ||
        !_policy.reconnectOnAppResume ||
        _userDisconnected ||
        _lastRequest == null ||
        _isConnectInFlight ||
        _state == SpotifyConnectionState.connected) {
      return;
    }

    // If a backoff timer is already sleeping, wake it up immediately on resume.
    if (_state == SpotifyConnectionState.reconnecting && _retryTimer != null) {
      _cancelRetryTimer();
      unawaited(
        _executeReconnectAttempt(
          attempt: _retryCount > 0 ? _retryCount : 1,
          generation: _sessionGeneration,
        ),
      );
      return;
    }

    if (_state == SpotifyConnectionState.disconnected &&
        _allowResumeReconnect) {
      _retryCount = 1;
      final generation = _sessionGeneration;
      _emitStatus(
        ConnectionStatus(
          'Reconnecting to Spotify on app resume...',
          null,
          null,
          connected: false,
          state: SpotifyConnectionState.reconnecting,
          reconnectAttempt: _retryCount,
        ),
      );
      unawaited(
        _executeReconnectAttempt(attempt: _retryCount, generation: generation),
      );
    }
  }

  void _scheduleReconnect(_ConnectionError error) {
    if (_disposed ||
        !_policy.enabled ||
        _userDisconnected ||
        _lastRequest == null) {
      return;
    }

    final nextAttempt = _retryCount + 1;
    if (nextAttempt > _policy.maxRetries) {
      _cancelRetryTimer();
      _emitStatus(
        ConnectionStatus(
          'Reconnect failed after ${_policy.maxRetries} attempt(s).',
          error.code,
          error.details,
          connected: false,
          state: SpotifyConnectionState.disconnected,
          reconnectAttempt: _retryCount,
        ),
      );
      return;
    }

    _retryCount = nextAttempt;
    final generation = _sessionGeneration;
    final delay = _policy.delayForAttempt(nextAttempt);

    _emitStatus(
      ConnectionStatus(
        'Reconnecting to Spotify '
        '(attempt $nextAttempt/${_policy.maxRetries})...',
        error.code,
        error.details,
        connected: false,
        state: SpotifyConnectionState.reconnecting,
        reconnectAttempt: nextAttempt,
      ),
    );

    _cancelRetryTimer();
    _retryTimer = _timerFactory(delay, () {
      _retryTimer = null;
      if (_disposed ||
          generation != _sessionGeneration ||
          _userDisconnected ||
          !_policy.enabled ||
          _state == SpotifyConnectionState.connected) {
        return;
      }
      unawaited(
        _executeReconnectAttempt(attempt: nextAttempt, generation: generation),
      );
    });
  }

  Future<void> _executeReconnectAttempt({
    required int attempt,
    required int generation,
  }) async {
    final baseRequest = _lastRequest;
    if (_disposed ||
        baseRequest == null ||
        generation != _sessionGeneration ||
        _userDisconnected ||
        !_policy.enabled) {
      return;
    }

    _isConnectInFlight = true;
    try {
      final effectiveRequest = await _prepareReconnectRequest(
        baseRequest,
        generation: generation,
      );
      if (_disposed || generation != _sessionGeneration || _userDisconnected) {
        _isConnectInFlight = false;
        return;
      }

      final connected = await _connectNative(effectiveRequest);
      if (_disposed || generation != _sessionGeneration) {
        return;
      }
      _isConnectInFlight = false;

      if (connected) {
        _retryCount = 0;
        _allowResumeReconnect = true;
        _emitStatus(
          const ConnectionStatus(
            'Reconnected to Spotify.',
            null,
            null,
            connected: true,
            state: SpotifyConnectionState.connected,
          ),
        );
      } else if (_policy.maxRetries > 0 && attempt < _policy.maxRetries) {
        _scheduleReconnect(
          _ConnectionError(
            code: 'errorConnection',
            details: 'Reconnect attempt $attempt returned false',
          ),
        );
      } else {
        _emitStatus(
          ConnectionStatus(
            'Reconnect failed after $attempt attempt(s).',
            'errorConnection',
            null,
            connected: false,
            state: SpotifyConnectionState.disconnected,
            reconnectAttempt: attempt,
          ),
        );
      }
    } on Exception catch (e) {
      if (_disposed || generation != _sessionGeneration) {
        return;
      }
      _isConnectInFlight = false;
      final mapped = _normalizeConnectionException(
        _mapAndLogError('connectToSpotifyRemote', e),
      );
      final error = _ConnectionError.fromException(mapped);

      if (error.isPermanentAuthOrInstall || error.isTerminalSocketOrApp) {
        final streamException =
            error.isTerminalSocketOrApp && !error.isPermanentAuthOrInstall
            ? (mapped is SpotifyConnectionException
                  ? mapped
                  : error.toTerminalException(cause: mapped))
            : null;
        _failFastDisconnect(
          error,
          reconnectAttempt: attempt,
          streamError: streamException,
        );
        return;
      }

      if (_policy.maxRetries > 0 && attempt < _policy.maxRetries) {
        _scheduleReconnect(
          _ConnectionError(
            code: mapped.code,
            message: mapped.message,
            details: mapped.details?.toString() ?? mapped.message,
          ),
        );
      } else {
        _emitStatus(
          ConnectionStatus(
            mapped.message,
            mapped.code,
            mapped.details?.toString(),
            connected: false,
            state: SpotifyConnectionState.disconnected,
            reconnectAttempt: attempt,
          ),
        );
      }
    }
  }

  Future<bool> _resolveUsesManagedAuthToken(ConnectRequestDto request) async {
    final accessToken = request.accessToken;
    if (_refreshAccessToken == null ||
        accessToken == null ||
        accessToken.isEmpty) {
      return false;
    }
    final matcher = _isManagedAccessToken;
    if (matcher == null) {
      return true;
    }
    try {
      return await matcher(accessToken);
    } on Object {
      return false;
    }
  }

  Future<ConnectRequestDto> _prepareReconnectRequest(
    ConnectRequestDto request, {
    required int generation,
  }) async {
    final refresher = _refreshAccessToken;
    if (!_usesManagedAuthToken ||
        refresher == null ||
        request.accessToken == null ||
        request.accessToken!.isEmpty) {
      return request;
    }
    try {
      final freshToken = await refresher();
      if (freshToken != null && freshToken.isNotEmpty) {
        final updated = ConnectRequestDto(
          clientId: request.clientId,
          redirectUrl: request.redirectUrl,
          spotifyUri: request.spotifyUri,
          asRadio: request.asRadio,
          playerName: request.playerName,
          scope: request.scope,
          accessToken: freshToken,
        );
        if (!_disposed && generation == _sessionGeneration) {
          _lastRequest = updated;
        }
        return updated;
      }
    } on SpotifyAuthenticationException catch (e) {
      if (e.code?.toLowerCase() == 'invalid_grant') {
        rethrow;
      }
    } on Object {
      // Keep the current accessToken when refresh fails transiently (e.g.
      // offline network) so backoff retries can continue safely.
    }
    return request;
  }

  void _emitStatus(ConnectionStatus status) {
    if (_disposed || _statusController.isClosed) {
      return;
    }
    // Avoid emitting duplicate back-to-back connected states (native stream +
    // connect future) or redundant clean disconnected states (native stream +
    // disconnect future).
    if (status.state == SpotifyConnectionState.connected &&
        _state == SpotifyConnectionState.connected) {
      return;
    }
    if (status.state == SpotifyConnectionState.disconnected &&
        _state == SpotifyConnectionState.disconnected &&
        !status.hasError()) {
      return;
    }
    _state = status.state;
    _statusController.add(status);
  }

  void _cancelRetryTimer() {
    _retryTimer?.cancel();
    _retryTimer = null;
  }
}

class _FlutterAppLifecycleObserver with WidgetsBindingObserver {
  new(this._onStateChanged);

  final void Function(AppLifecycleState state) _onStateChanged;
  bool _attached = false;

  void attach() {
    if (_attached) {
      return;
    }
    try {
      WidgetsBinding.instance.addObserver(this);
      _attached = true;
    } on Object {
      // WidgetsBinding is not initialized (e.g., pure Dart VM unit tests).
    }
  }

  void detach() {
    if (!_attached) {
      return;
    }
    _attached = false;
    try {
      WidgetsBinding.instance.removeObserver(this);
    } on Object {
      // Ignore during teardown when binding is unavailable.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _onStateChanged(state);
  }
}
