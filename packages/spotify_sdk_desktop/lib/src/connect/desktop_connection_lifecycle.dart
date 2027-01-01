import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:spotify_sdk_desktop/src/connect/adaptive_poller.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

/// Deterministic 4-phase connection lifecycle manager for desktop Spotify
/// drivers (`connecting`, `connected`, `reconnecting`, `disconnected`).
///
/// Honors [ReconnectPolicy] exponential backoff retries and optional
/// [AppLifecycleState.resumed] recovery while failing fast on permanent
/// authentication, cancellation, or Premium-required errors.
class DesktopConnectionLifecycle {
  /// Creates a [DesktopConnectionLifecycle].
  new({
    required this._reconnectProbe,
    required this._onReconnected,
    required this._onConnectionLost,
    this._appLifecycleStream,
    DesktopTimerFactory? timerFactory,
  }) : _timerFactory = timerFactory ?? Timer.new;

  final Future<void> Function() _reconnectProbe;
  final void Function() _onReconnected;
  final void Function() _onConnectionLost;
  final Stream<AppLifecycleState>? _appLifecycleStream;
  final DesktopTimerFactory _timerFactory;

  final StreamController<ConnectionStatus> _controller =
      StreamController<ConnectionStatus>.broadcast();

  // Cancelled in _detachLifecycleObserver and dispose.
  // ignore: cancel_subscriptions
  StreamSubscription<AppLifecycleState>? _lifecycleSubscription;
  _DesktopAppLifecycleObserver? _bindingObserver;

  ReconnectPolicy _policy = ReconnectPolicy.disabled;
  SpotifyConnectionState _state = SpotifyConnectionState.disconnected;
  int _retryCount = 0;
  int _generation = 0;
  bool _hasEstablishedSession = false;
  bool _userDisconnected = false;
  bool _reconnectInFlight = false;
  bool _allowResumeReconnect = false;
  bool _disposed = false;
  Timer? _retryTimer;

  /// Active [ReconnectPolicy].
  ReconnectPolicy get policy => _policy;

  /// Current deterministic [SpotifyConnectionState].
  SpotifyConnectionState get currentState => _state;

  /// Eager broadcast stream of deterministic [ConnectionStatus] transitions.
  Stream<ConnectionStatus> get stream => _controller.stream;

  /// Updates the active [ReconnectPolicy], cancelling pending backoff timers
  /// when disabled.
  void configureReconnectPolicy(ReconnectPolicy policy) {
    _policy = policy;
    if (!policy.enabled) {
      _cancelRetryTimer();
    }
    _syncLifecycleObserver();
  }

  /// Marks the start of a new `connectToSpotifyRemote()` attempt.
  int beginConnect({ReconnectPolicy? reconnectPolicy}) {
    if (reconnectPolicy != null) {
      _policy = reconnectPolicy;
    }
    _cancelRetryTimer();
    final generation = ++_generation;
    _userDisconnected = false;
    _retryCount = 0;
    _reconnectInFlight = false;
    _allowResumeReconnect = false;
    _syncLifecycleObserver();
    _emit(
      const ConnectionStatus(
        'Connecting to Spotify...',
        null,
        null,
        connected: false,
        state: SpotifyConnectionState.connecting,
      ),
    );
    return generation;
  }

  /// Marks the active connect attempt as succeeded.
  void markConnected(int generation, {String? message}) {
    if (_disposed || generation != _generation) {
      return;
    }
    _cancelRetryTimer();
    _retryCount = 0;
    _hasEstablishedSession = true;
    _allowResumeReconnect = true;
    _syncLifecycleObserver();
    _emit(
      ConnectionStatus(
        message ?? 'Successfully connected to Spotify.',
        null,
        null,
        connected: true,
        state: SpotifyConnectionState.connected,
      ),
    );
  }

  /// Marks the active connect attempt as failed with [error].
  void markConnectFailed(int generation, SpotifyException error) {
    if (_disposed || generation != _generation) {
      return;
    }
    _cancelRetryTimer();
    _allowResumeReconnect = false;
    _emit(
      ConnectionStatus(
        error.message,
        error.code ?? 'errorConnection',
        error.details?.toString(),
        connected: false,
        state: SpotifyConnectionState.disconnected,
      ),
    );
  }

  /// Explicitly transitions to `disconnected`, cancelling pending retry timers
  /// and detaching app lifecycle observers.
  void markUserDisconnected() {
    _userDisconnected = true;
    _hasEstablishedSession = false;
    _allowResumeReconnect = false;
    _reconnectInFlight = false;
    _retryCount = 0;
    _generation++;
    _cancelRetryTimer();
    _detachLifecycleObserver();
    _emit(
      const ConnectionStatus(
        'Successfully disconnected from Spotify.',
        null,
        null,
        connected: false,
        state: SpotifyConnectionState.disconnected,
      ),
    );
  }

  /// Reports a transient connection/network error encountered while connected.
  ///
  /// Starts exponential backoff retries when [ReconnectPolicy.enabled] is
  /// `true` and `maxRetries > 0`; otherwise settles into `disconnected`.
  void handleTransientError(SpotifyException error) {
    if (_disposed || _userDisconnected) {
      return;
    }
    if (isPermanentError(error)) {
      handlePermanentError(error);
      return;
    }
    if (_state == SpotifyConnectionState.reconnecting || _retryTimer != null) {
      return;
    }

    _onConnectionLost();

    if (_policy.enabled && _policy.maxRetries > 0 && _hasEstablishedSession) {
      _allowResumeReconnect = true;
      _scheduleReconnect(error);
      return;
    }

    _allowResumeReconnect = _policy.enabled && _hasEstablishedSession;
    _emit(
      ConnectionStatus(
        error.message,
        error.code ?? 'errorConnection',
        error.details?.toString(),
        connected: false,
        state: SpotifyConnectionState.disconnected,
      ),
    );
  }

  /// Reports a non-retryable failure (such as revoked auth or
  /// `PREMIUM_REQUIRED`), failing fast into `disconnected` and forwarding
  /// [error] to listeners when [emitStreamError] is `true`.
  void handlePermanentError(
    SpotifyException error, {
    bool emitStreamError = true,
  }) {
    if (_disposed) {
      return;
    }
    _cancelRetryTimer();
    _allowResumeReconnect = false;
    _onConnectionLost();
    _emit(
      ConnectionStatus(
        error.message,
        error.code ?? 'errorConnection',
        error.details?.toString(),
        connected: false,
        state: SpotifyConnectionState.disconnected,
        reconnectAttempt: _retryCount,
      ),
    );
    if (emitStreamError && !_controller.isClosed && _controller.hasListener) {
      _controller.addError(error);
    }
  }

  /// Emits a non-fatal stream error (such as `QUOTA_EXCEEDED`) without tearing
  /// down the connection state.
  void emitStreamError(Object error, [StackTrace? stackTrace]) {
    if (_disposed || _controller.isClosed || !_controller.hasListener) {
      return;
    }
    _controller.addError(error, stackTrace);
  }

  /// Returns `true` for errors that must fail fast instead of retrying.
  static bool isPermanentError(SpotifyException error) =>
      error is SpotifyAuthenticationException ||
      error is SpotifyUserCancelledException ||
      error is SpotifyPremiumRequiredException ||
      error is SpotifyNotInstalledException ||
      error is SpotifyUnimplementedException;

  /// Releases timers, observers, and stream resources.
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _generation++;
    _cancelRetryTimer();
    _detachLifecycleObserver();
    await _controller.close();
  }

  void _emit(ConnectionStatus status) {
    if (_disposed || _controller.isClosed) {
      return;
    }
    _state = status.state;
    _controller.add(status);
  }

  void _cancelRetryTimer() {
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  void _syncLifecycleObserver() {
    if (_policy.enabled &&
        _policy.reconnectOnAppResume &&
        _hasEstablishedSession &&
        !_userDisconnected) {
      _attachLifecycleObserver();
    } else {
      _detachLifecycleObserver();
    }
  }

  void _attachLifecycleObserver() {
    if (_disposed) {
      return;
    }
    final externalStream = _appLifecycleStream;
    if (externalStream != null) {
      _lifecycleSubscription ??= externalStream.listen(_handleAppLifecycle);
      return;
    }
    _bindingObserver ??= _DesktopAppLifecycleObserver(_handleAppLifecycle);
    _bindingObserver!.attach();
  }

  void _detachLifecycleObserver() {
    final sub = _lifecycleSubscription;
    _lifecycleSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    _bindingObserver?.detach();
  }

  void _handleAppLifecycle(AppLifecycleState lifecycleState) {
    if (_disposed ||
        lifecycleState != AppLifecycleState.resumed ||
        !_policy.enabled ||
        !_policy.reconnectOnAppResume ||
        _userDisconnected ||
        !_hasEstablishedSession ||
        _reconnectInFlight ||
        _state == SpotifyConnectionState.connected) {
      return;
    }

    if (_state == SpotifyConnectionState.reconnecting && _retryTimer != null) {
      _cancelRetryTimer();
      unawaited(
        _executeReconnectAttempt(
          attempt: _retryCount > 0 ? _retryCount : 1,
          generation: _generation,
        ),
      );
      return;
    }

    if (_state == SpotifyConnectionState.disconnected &&
        _allowResumeReconnect) {
      _retryCount = 1;
      final generation = _generation;
      _emit(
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

  void _scheduleReconnect(SpotifyException error) {
    if (_disposed || !_policy.enabled || _userDisconnected) {
      return;
    }

    final nextAttempt = _retryCount + 1;
    if (nextAttempt > _policy.maxRetries) {
      _cancelRetryTimer();
      _emit(
        ConnectionStatus(
          'Reconnect failed after ${_policy.maxRetries} attempt(s).',
          error.code,
          error.details?.toString(),
          connected: false,
          state: SpotifyConnectionState.disconnected,
          reconnectAttempt: _retryCount,
        ),
      );
      return;
    }

    _retryCount = nextAttempt;
    final generation = _generation;
    final delay = _policy.delayForAttempt(nextAttempt);

    _emit(
      ConnectionStatus(
        'Reconnecting to Spotify '
        '(attempt $nextAttempt/${_policy.maxRetries})...',
        error.code,
        error.details?.toString(),
        connected: false,
        state: SpotifyConnectionState.reconnecting,
        reconnectAttempt: nextAttempt,
      ),
    );

    _cancelRetryTimer();
    _retryTimer = _timerFactory(delay, () {
      _retryTimer = null;
      if (_disposed ||
          generation != _generation ||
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
    if (_disposed ||
        generation != _generation ||
        _userDisconnected ||
        !_policy.enabled) {
      return;
    }

    _reconnectInFlight = true;
    try {
      await _reconnectProbe();
      if (_disposed || generation != _generation || _userDisconnected) {
        _reconnectInFlight = false;
        return;
      }
      _reconnectInFlight = false;
      _retryCount = 0;
      _allowResumeReconnect = true;
      _emit(
        const ConnectionStatus(
          'Reconnected to Spotify.',
          null,
          null,
          connected: true,
          state: SpotifyConnectionState.connected,
        ),
      );
      _onReconnected();
    } on SpotifyException catch (error) {
      if (_disposed || generation != _generation) {
        return;
      }
      _reconnectInFlight = false;
      if (isPermanentError(error)) {
        handlePermanentError(error);
        return;
      }
      if (_policy.maxRetries > 0 && attempt < _policy.maxRetries) {
        _scheduleReconnect(error);
      } else {
        _emit(
          ConnectionStatus(
            error.message,
            error.code,
            error.details?.toString(),
            connected: false,
            state: SpotifyConnectionState.disconnected,
            reconnectAttempt: attempt,
          ),
        );
      }
    } on Exception catch (e) {
      if (_disposed || generation != _generation) {
        return;
      }
      _reconnectInFlight = false;
      final mapped = SpotifyConnectionException(
        'Reconnect attempt failed: $e',
        code: 'errorConnection',
        cause: e,
      );
      if (_policy.maxRetries > 0 && attempt < _policy.maxRetries) {
        _scheduleReconnect(mapped);
      } else {
        _emit(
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
}

class _DesktopAppLifecycleObserver with WidgetsBindingObserver {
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
      // Safe no-op in pure-Dart / headless tests where WidgetsBinding is not
      // initialized.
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
      // Ignore if binding was already torn down.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _onStateChanged(state);
  }
}
