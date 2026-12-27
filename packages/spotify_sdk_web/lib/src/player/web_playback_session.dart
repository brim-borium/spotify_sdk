import 'dart:async';
import 'dart:js_interop';

import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/models/player_options.dart'
    as options;
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart'
    hide PlayerOptions;
import 'package:spotify_sdk_web/src/interop/web_playback_sdk.dart';
import 'package:web/web.dart' as web;

abstract final class _JsPlayerEvent {
  static const String playerStateChanged = 'player_state_changed';
  static const String ready = 'ready';
  static const String notReady = 'not_ready';
  static const String initializationError = 'initialization_error';
  static const String authenticationError = 'authentication_error';
  static const String accountError = 'account_error';
  static const String playbackError = 'playback_error';

  static const List<String> all = [
    playerStateChanged,
    ready,
    notReady,
    initializationError,
    authenticationError,
    accountError,
    playbackError,
  ];
}

enum _WebPlaybackError {
  notReady('Spotify SDK not ready'),
  initialization('Initialization Error'),
  authentication('Authentication Error'),
  account('Account Error');

  new(this.code);

  final String code;
}

/// Bundle of typed event [StreamController]s driven by [WebPlaybackSession].
final class WebPlaybackEventControllers {
  /// Creates a [WebPlaybackEventControllers] bundle.
  const new({
    required this.playerContext,
    required this.playerState,
    required this.capabilities,
    required this.userStatus,
    required this.connectionStatus,
  });

  /// Player context stream controller.
  final StreamController<PlayerContext> playerContext;

  /// Player state stream controller.
  final StreamController<PlayerState> playerState;

  /// Capabilities stream controller.
  final StreamController<Capabilities> capabilities;

  /// User status stream controller.
  final StreamController<UserStatus> userStatus;

  /// Connection status stream controller.
  final StreamController<ConnectionStatus> connectionStatus;
}

/// Typed lifecycle callbacks registered on a [WebPlaybackPlayerHandle].
final class WebPlaybackPlayerEvents {
  /// Creates a set of [WebPlaybackPlayerEvents] callbacks.
  const new({
    required this.onReady,
    required this.onNotReady,
    required this.onPlayerStateChanged,
    required this.onInitializationError,
    required this.onAuthenticationError,
    required this.onAccountError,
    required this.onPlaybackError,
  });

  /// Invoked when the player is ready with its assigned Spotify Connect
  /// `deviceId`.
  final void Function(String deviceId) onReady;

  /// Invoked when the player becomes unavailable for playback commands.
  final void Function() onNotReady;

  /// Invoked when local browser playback state or context changes.
  ///
  /// Both arguments are `null` when playback has transferred away from the
  /// local browser player.
  final void Function(PlayerState? playerState, PlayerContext? playerContext)
  onPlayerStateChanged;

  /// Invoked when the Spotify Web Playback SDK fails to initialize.
  final void Function(String message) onInitializationError;

  /// Invoked when the Spotify Web Playback SDK rejects authentication.
  final void Function(String message) onAuthenticationError;

  /// Invoked when the Spotify account cannot use the Web Playback SDK (for
  /// example, a non-Premium account).
  final void Function(String message) onAccountError;

  /// Invoked when playback fails inside the browser player.
  final void Function(String message) onPlaybackError;
}

/// Handle to a single active Web Playback SDK player instance.
abstract interface class WebPlaybackPlayerHandle {
  /// Initiates connection to Spotify's Web Playback SDK backend.
  Future<bool> connect();

  /// Unregisters all event listeners and disconnects the underlying player.
  void disconnect();

  /// Returns the local player volume (`0.0`..`1.0`), or `null` when
  /// unavailable.
  Future<double?> getVolume();

  /// Sets the local player volume (`0.0`..`1.0`).
  Future<void> setVolume(double volume);

  /// Renames the browser player device visible in Spotify Connect.
  Future<void> setName(String name);

  /// Pauses local browser playback without consuming Web API quota.
  Future<void> pause();

  /// Resumes local browser playback without consuming Web API quota.
  Future<void> resume();

  /// Seeks local browser playback to [positionMs] without consuming Web API
  /// quota.
  Future<void> seek(int positionMs);

  /// Skips to the next track in local browser playback without consuming Web
  /// API quota.
  Future<void> nextTrack();

  /// Skips to the previous track in local browser playback without consuming
  /// Web API quota.
  Future<void> previousTrack();
}

/// Minimal internal JS-interop seam for loading the Spotify Web Playback SDK
/// script and creating browser player instances.
abstract interface class WebPlaybackSdkAdapter {
  /// Whether the Spotify Web Playback SDK script has already been loaded.
  bool get isSdkLoaded;

  /// Ensures the Spotify Web Playback SDK script is injected and ready.
  ///
  /// If [timeout] is supplied and script initialization does not complete
  /// before it elapses, implementations should clean up pending load state and
  /// throw a [TimeoutException].
  Future<void> ensureSdkLoaded({Duration? timeout});

  /// Creates a player instance wired to [getOAuthToken] and [events].
  WebPlaybackPlayerHandle createPlayer({
    required String playerName,
    required Future<String> Function() getOAuthToken,
    required WebPlaybackPlayerEvents events,
  });
}

/// Production browser implementation of [WebPlaybackSdkAdapter] backed by
/// `dart:js_interop` and `package:web`.
class BrowserWebPlaybackSdkAdapter implements WebPlaybackSdkAdapter {
  /// Creates a [BrowserWebPlaybackSdkAdapter].
  new({this.scriptUrl = defaultSpotifySdkUrl, Logger? logger})
    : _logger = logger ?? Logger();

  /// Default Spotify Web Playback SDK script URL.
  static const String defaultSpotifySdkUrl =
      'https://sdk.scdn.co/spotify-player.js';

  /// Script URL injected into the document body on first player connection.
  final String scriptUrl;

  final Logger _logger;
  bool _sdkLoaded = false;
  Completer<void>? _loadCompleter;
  web.HTMLScriptElement? _pendingScript;

  @override
  bool get isSdkLoaded => _sdkLoaded;

  @override
  Future<void> ensureSdkLoaded({Duration? timeout}) async {
    if (_sdkLoaded) {
      return;
    }
    if (_loadCompleter != null) {
      final pending = _loadCompleter!.future;
      await (timeout != null ? pending.timeout(timeout) : pending);
      return;
    }

    final completer = Completer<void>();
    _loadCompleter = completer;

    if (onSpotifyWebPlaybackSDKReady != null) {
      _logger.i('Reusing previously initialized Spotify Web SDK');
      _sdkLoaded = true;
      completer.complete();
      await completer.future;
      return;
    }

    _logger.i('Loading Spotify Web SDK script...');
    late final web.HTMLScriptElement script;
    onSpotifyWebPlaybackSDKReady = (() {
      _sdkLoaded = true;
      _pendingScript = null;
      if (!completer.isCompleted) {
        completer.complete();
      }
    }).toJS;

    script = web.HTMLScriptElement()
      ..src = scriptUrl
      ..onerror = ((JSAny? _) {
        if (!completer.isCompleted) {
          _resetPendingLoad(script);
          completer.completeError(
            const SpotifyConnectionException(
              'Failed to load Spotify Web Playback SDK script.',
              code: 'errorConnection',
            ),
          );
        }
      }).toJS;
    _pendingScript = script;
    web.document.body?.append(script);

    try {
      await (timeout != null
          ? completer.future.timeout(timeout)
          : completer.future);
    } on TimeoutException {
      if (!completer.isCompleted) {
        _resetPendingLoad(script);
      }
      rethrow;
    }
  }

  void _resetPendingLoad(web.HTMLScriptElement script) {
    _loadCompleter = null;
    onSpotifyWebPlaybackSDKReady = null;
    if (identical(_pendingScript, script)) {
      _pendingScript = null;
    }
    script.remove();
  }

  @override
  WebPlaybackPlayerHandle createPlayer({
    required String playerName,
    required Future<String> Function() getOAuthToken,
    required WebPlaybackPlayerEvents events,
  }) {
    final player = Player(
      PlayerOptions(
        name: playerName,
        getOAuthToken: ((JSFunction callback, JSAny? _) {
          unawaited(
            getOAuthToken().then(
              (value) => callback.callAsFunction(null, value.toJS),
              onError: (Object error, StackTrace _) {
                _logger.e('Failed to resolve Web Player OAuth token: $error');
              },
            ),
          );
        }).toJS,
      ),
    );

    player
      ..addListener(
        _JsPlayerEvent.playerStateChanged,
        ((WebPlaybackState? state) {
          if (state == null) {
            events.onPlayerStateChanged(null, null);
            return;
          }
          events.onPlayerStateChanged(
            toPlayerState(state),
            toPlayerContext(state),
          );
        }).toJS,
      )
      ..addListener(
        _JsPlayerEvent.ready,
        ((WebPlaybackPlayer readyPlayer) {
          final resolvedId = readyPlayer.device_id ?? '';
          player.deviceID = resolvedId;
          _logger.i('Spotify SDK ready!');
          events.onReady(resolvedId);
        }).toJS,
      )
      ..addListener(
        _JsPlayerEvent.notReady,
        ((JSAny? _) {
          events.onNotReady();
        }).toJS,
      )
      ..addListener(
        _JsPlayerEvent.initializationError,
        ((WebPlaybackError error) {
          events.onInitializationError(error.message ?? '');
        }).toJS,
      )
      ..addListener(
        _JsPlayerEvent.authenticationError,
        ((WebPlaybackError error) {
          events.onAuthenticationError(error.message ?? '');
        }).toJS,
      )
      ..addListener(
        _JsPlayerEvent.accountError,
        ((WebPlaybackError error) {
          events.onAccountError(error.message ?? '');
        }).toJS,
      )
      ..addListener(
        _JsPlayerEvent.playbackError,
        ((WebPlaybackError error) {
          events.onPlaybackError(error.message ?? '');
        }).toJS,
      );

    return _BrowserWebPlaybackPlayerHandle(player);
  }

  /// Converts a raw JS [WebPlaybackState] directly into a typed [PlayerState].
  static PlayerState? toPlayerState(WebPlaybackState? state) {
    if (state == null) return null;
    final trackRaw = state.track_window?.current_track;
    final albumRaw = trackRaw?.album;
    final artists = <Artist>[];

    if (trackRaw != null && trackRaw.artists != null) {
      for (final artist in trackRaw.artists!.toDart) {
        artists.add(Artist(artist.name ?? '', artist.uri ?? ''));
      }
    }

    if (artists.isEmpty) {
      artists.add(Artist('', ''));
    }

    final repeatMode = switch (state.repeat_mode) {
      1 => SpotifyRepeatMode.context,
      2 => SpotifyRepeatMode.track,
      _ => SpotifyRepeatMode.off,
    };

    final imageUrl =
        (albumRaw?.images != null && albumRaw!.images!.toDart.isNotEmpty)
        ? albumRaw.images!.toDart[0].url ?? ''
        : '';

    final duration = state.duration ?? trackRaw?.duration_ms ?? 0;

    return PlayerState(
      trackRaw != null
          ? Track(
              Album(albumRaw?.name ?? '', albumRaw?.uri ?? ''),
              artists[0],
              artists,
              duration,
              ImageUri(imageUrl),
              trackRaw.name ?? '',
              trackRaw.uri ?? '',
              trackRaw.linked_from?.uri ?? '',
              isEpisode: trackRaw.type == 'episode',
              isPodcast: trackRaw.type == 'episode',
            )
          : null,
      1,
      state.position ?? 0,
      options.PlayerOptions(repeatMode, isShuffling: state.shuffle ?? false),
      PlayerRestrictions(
        canSkipNext: true,
        canSkipPrevious: true,
        canSeek: true,
        canRepeatTrack: true,
        canRepeatContext: true,
        canToggleShuffle: true,
      ),
      isPaused: state.paused ?? true,
    );
  }

  /// Converts a raw JS [WebPlaybackState] directly into a typed
  /// [PlayerContext].
  static PlayerContext? toPlayerContext(WebPlaybackState? state) {
    if (state == null) return null;
    final context = state.context;
    final metadata = context?.metadata;
    return PlayerContext(
      metadata?.title ?? '',
      metadata?.subtitle ?? '',
      metadata?.type ?? '',
      context?.uri ?? '',
    );
  }
}

final class _BrowserWebPlaybackPlayerHandle implements WebPlaybackPlayerHandle {
  const new(this._player);

  final Player _player;

  @override
  Future<bool> connect() async {
    final result = await _player.connect().toDart;
    return result != null && (result as JSBoolean).toDart;
  }

  @override
  void disconnect() {
    _JsPlayerEvent.all.forEach(_removeListener);
    _player.disconnect();
  }

  void _removeListener(String event) => _player.removeListener(event);

  @override
  Future<double?> getVolume() async {
    final result = await _player.getVolume().toDart;
    if (result == null) {
      return null;
    }
    return (result as JSNumber).toDartDouble;
  }

  @override
  Future<void> setVolume(double volume) async {
    await _player.setVolume(volume).toDart;
  }

  @override
  Future<void> setName(String name) async {
    await _player.setName(name).toDart;
  }

  @override
  Future<void> pause() async {
    await _player.pause().toDart;
  }

  @override
  Future<void> resume() async {
    await _player.resume().toDart;
  }

  @override
  Future<void> seek(int positionMs) async {
    await _player.seek(positionMs).toDart;
  }

  @override
  Future<void> nextTrack() async {
    await _player.nextTrack().toDart;
  }

  @override
  Future<void> previousTrack() async {
    await _player.previousTrack().toDart;
  }
}

/// Deep module owning the Spotify Web Playback SDK lifecycle, typed event
/// stream dispatch, capabilities/user-status tracking, and local-vs-remote
/// playback routing.
class WebPlaybackSession {
  /// Creates a [WebPlaybackSession].
  new({
    required this._tokenProvider,
    required this._controllers,
    WebPlaybackSdkAdapter? sdkAdapter,
    Logger? logger,
    this._connectTimeout = const Duration(seconds: 10),
  }) : _logger = logger ?? Logger() {
    _sdkAdapter = sdkAdapter ?? BrowserWebPlaybackSdkAdapter(logger: _logger);
  }

  final SpotifyAccessTokenProvider _tokenProvider;
  final WebPlaybackEventControllers _controllers;
  final Logger _logger;
  final Duration _connectTimeout;
  late final WebPlaybackSdkAdapter _sdkAdapter;

  WebPlaybackPlayerHandle? _player;
  Completer<String?>? _deviceIdCompleter;
  String? _deviceId;
  bool _isLocalPlaybackActive = false;
  PlayerState? _lastPlayerState;
  Capabilities? _lastCapabilities;

  /// Whether the Spotify Web Playback SDK script is already loaded.
  bool get isSdkLoaded => _sdkAdapter.isSdkLoaded;

  /// Active browser player Spotify Connect device ID, if connected.
  String? get deviceId => _deviceId;

  /// Whether a live Web Playback SDK player instance is connected and ready
  /// with a resolved [deviceId].
  bool get hasActivePlayer =>
      _player != null && (_deviceId?.isNotEmpty ?? false);

  /// Whether playback is currently active on this local Web Playback SDK
  /// player rather than idle or transferred to a remote Connect device.
  bool get isLocalPlaybackActive => hasActivePlayer && _isLocalPlaybackActive;

  /// Most recent [PlayerState] emitted by the local browser player.
  PlayerState? get lastPlayerState => _lastPlayerState;

  /// Latest known [Capabilities] for the current Web Playback session.
  Capabilities get capabilities =>
      _lastCapabilities ?? Capabilities(canPlayOnDemand: true);

  /// Whether [targetDeviceId] matches the currently connected local browser
  /// player.
  bool isLocalDevice(String targetDeviceId) =>
      hasActivePlayer && targetDeviceId.trim() == _deviceId;

  void _emit<T>(StreamController<T> controller, T event) {
    if (!controller.isClosed) {
      controller.add(event);
    }
  }

  Duration _remainingTimeout(Stopwatch stopwatch) {
    final remaining = _connectTimeout - stopwatch.elapsed;
    return remaining.isNegative ? Duration.zero : remaining;
  }

  /// Emits a `connecting` [ConnectionStatus] transition.
  void emitConnecting() {
    _emit(
      _controllers.connectionStatus,
      const ConnectionStatus(
        'Connecting to Spotify...',
        '',
        '',
        connected: false,
        state: SpotifyConnectionState.connecting,
      ),
    );
  }

  /// Emits a logged-in [UserStatus] event after OAuth authorization completes.
  void emitAuthorized() {
    _emit(
      _controllers.userStatus,
      UserStatus(0, 'OK', 'User authenticated with Spotify'),
    );
  }

  /// Marks playback as active on the local browser player after a local
  /// playback or switch command succeeds.
  void markLocalPlaybackActive() {
    _isLocalPlaybackActive = true;
  }

  /// Updates local-vs-remote playback routing after transferring playback to
  /// [targetDeviceId].
  void updateActiveDevice(String targetDeviceId) {
    _isLocalPlaybackActive =
        _deviceId != null &&
        _deviceId!.isNotEmpty &&
        targetDeviceId.trim() == _deviceId;
  }

  /// Loads the Spotify Web Playback SDK script if needed, creates a browser
  /// player, connects it, and awaits its `ready` device ID.
  ///
  /// Cleans up the player and listeners automatically if connection fails or
  /// times out.
  Future<bool> connect({String playerName = 'Spotify SDK'}) async {
    if (hasActivePlayer) {
      return true;
    }

    _teardownPlayer();
    final stopwatch = Stopwatch()..start();

    try {
      await _sdkAdapter
          .ensureSdkLoaded(timeout: _connectTimeout)
          .timeout(_connectTimeout);
    } on TimeoutException catch (e) {
      _logger.e('Timed out loading Spotify Web Playback SDK script: $e');
      _disconnectWithError(
        _WebPlaybackError.initialization,
        'Attempt to connect to the Spotify SDK failed',
        logError: false,
      );
      return false;
    }

    final completer = Completer<String?>();
    _deviceIdCompleter = completer;

    late final WebPlaybackPlayerHandle player;
    player = _sdkAdapter.createPlayer(
      playerName: playerName,
      getOAuthToken: _tokenProvider.getValidAccessToken,
      events: WebPlaybackPlayerEvents(
        onReady: (deviceId) {
          if (!identical(_player, player)) return;
          _handleReady(deviceId);
        },
        onNotReady: () {
          if (!identical(_player, player)) return;
          _disconnectWithError(
            _WebPlaybackError.notReady,
            'Spotify SDK is not ready to take requests',
          );
        },
        onPlayerStateChanged: (playerState, playerContext) {
          if (!identical(_player, player)) return;
          _handlePlayerStateChanged(playerState, playerContext);
        },
        onInitializationError: (message) {
          if (!identical(_player, player)) return;
          _disconnectWithError(_WebPlaybackError.initialization, message);
        },
        onAuthenticationError: (message) {
          if (!identical(_player, player)) return;
          if (message.contains('Browser prevented autoplay')) {
            _logger.i('authentication_error: $message');
            return;
          }
          _disconnectWithError(_WebPlaybackError.authentication, message);
        },
        onAccountError: (message) {
          if (!identical(_player, player)) return;
          _disconnectWithError(_WebPlaybackError.account, message);
        },
        onPlaybackError: (message) {
          if (!identical(_player, player)) return;
          _logger.e('playback_error: $message');
        },
      ),
    );
    _player = player;

    final bool connected;
    try {
      connected = await player.connect().timeout(_remainingTimeout(stopwatch));
    } on TimeoutException catch (e) {
      _logger.e('Timed out connecting Spotify Web Player: $e');
      if (identical(_player, player)) {
        _disconnectWithError(
          _WebPlaybackError.initialization,
          'Attempt to connect to the Spotify SDK failed',
          logError: false,
        );
      }
      return false;
    } on Object {
      if (identical(_player, player)) {
        _teardownPlayer();
      }
      rethrow;
    }

    if (!connected) {
      if (identical(_player, player)) {
        _disconnectWithError(
          _WebPlaybackError.initialization,
          'Attempt to connect to the Spotify SDK failed',
        );
      }
      return false;
    }

    try {
      final resolvedDeviceId = await completer.future.timeout(
        _remainingTimeout(stopwatch),
      );
      return resolvedDeviceId != null && resolvedDeviceId.isNotEmpty;
    } on TimeoutException catch (e) {
      _logger.e('Timed out waiting for Web Player device ID resolution: $e');
      if (identical(_player, player)) {
        _disconnectWithError(
          _WebPlaybackError.initialization,
          'Attempt to connect to the Spotify SDK failed',
          logError: false,
        );
      }
      return false;
    }
  }

  /// Disconnects any active player, unregisters its listeners, resets local
  /// session state, and emits typed disconnect/error stream updates.
  void disconnect({
    String? errorCode,
    String? errorDetails,
    bool logError = true,
  }) {
    _disconnectInternal(
      errorCode: errorCode,
      errorDetails: errorDetails,
      logError: logError,
    );
  }

  /// Tears down any active player and listeners without emitting stream
  /// events, safe for plugin disposal even after stream controllers are
  /// closed.
  void dispose() {
    _teardownPlayer();
    _lastCapabilities = null;
  }

  void _disconnectWithError(
    _WebPlaybackError error,
    String errorDetails, {
    bool logError = true,
  }) {
    _disconnectInternal(
      playbackError: error,
      errorCode: error.code,
      errorDetails: errorDetails,
      logError: logError,
    );
  }

  void _disconnectInternal({
    _WebPlaybackError? playbackError,
    String? errorCode,
    String? errorDetails,
    bool logError = true,
  }) {
    final hadPlayer = _player != null;
    _teardownPlayer();

    if (logError && errorCode != null) {
      _logger.e('$errorCode: $errorDetails');
    }

    if (hadPlayer || errorCode != null) {
      _emit(
        _controllers.connectionStatus,
        ConnectionStatus(
          'Spotify SDK disconnected',
          errorCode ?? '',
          errorDetails ?? '',
          connected: false,
        ),
      );
    }

    switch (playbackError) {
      case _WebPlaybackError.account:
        _lastCapabilities = Capabilities(canPlayOnDemand: false);
        _emit(_controllers.capabilities, _lastCapabilities!);
        _emit(
          _controllers.userStatus,
          UserStatus(
            1,
            _WebPlaybackError.account.code,
            errorDetails ?? 'Spotify Premium account required',
          ),
        );
      case _WebPlaybackError.authentication:
        _emit(
          _controllers.userStatus,
          UserStatus(
            1,
            _WebPlaybackError.authentication.code,
            errorDetails ?? 'Spotify authentication failed',
          ),
        );
      case _WebPlaybackError.initialization:
      case _WebPlaybackError.notReady:
        break;
      case null:
        if (errorCode == null) {
          _lastCapabilities = null;
          _emit(
            _controllers.userStatus,
            UserStatus(1, 'Not Logged In', 'Disconnected from Spotify'),
          );
        }
    }
  }

  /// Resolves current playback volume by routing between the active local
  /// browser player and [getRemoteVolume].
  Future<double?> resolveVolume({
    required Future<double?> Function() getRemoteVolume,
  }) async {
    if (isLocalPlaybackActive) {
      final localVolume = await getLocalVolume();
      if (localVolume != null) {
        return localVolume;
      }
    }
    final remoteVolume = await getRemoteVolume();
    if (remoteVolume != null) {
      return remoteVolume;
    }
    if (hasActivePlayer) {
      return await getLocalVolume();
    }
    return null;
  }

  /// Applies [volume] by routing between the local browser player and
  /// [setRemoteVolume] based on [deviceId] and local playback state.
  Future<void> applyVolume(
    double volume, {
    required Future<void> Function(double volume, {String? deviceId})
    setRemoteVolume,
    String? deviceId,
  }) async {
    final trimmedDeviceId = deviceId?.trim();
    final hasExplicitDevice =
        trimmedDeviceId != null && trimmedDeviceId.isNotEmpty;
    if (hasExplicitDevice) {
      if (isLocalDevice(trimmedDeviceId)) {
        await setLocalVolume(volume);
        return;
      }
      await setRemoteVolume(volume, deviceId: trimmedDeviceId);
      return;
    }
    if (isLocalPlaybackActive) {
      await setLocalVolume(volume);
      return;
    }
    await setRemoteVolume(volume);
  }

  /// Pauses playback via the zero-quota local JS SDK when local browser
  /// playback is active, falling back to [pauseRemote] otherwise.
  Future<void> pause({required Future<void> Function() pauseRemote}) async {
    if (isLocalPlaybackActive) {
      try {
        await _player!.pause();
        return;
      } on Object catch (e) {
        throw SpotifyPlaybackException(
          'Failed to pause Spotify Web player: $e',
          code: 'pauseError',
          cause: e,
        );
      }
    }
    await pauseRemote();
  }

  /// Resumes playback via the zero-quota local JS SDK when local browser
  /// playback is active, falling back to [resumeRemote] otherwise.
  Future<void> resume({required Future<void> Function() resumeRemote}) async {
    if (isLocalPlaybackActive) {
      try {
        await _player!.resume();
        return;
      } on Object catch (e) {
        throw SpotifyPlaybackException(
          'Failed to resume Spotify Web player: $e',
          code: 'resumeError',
          cause: e,
        );
      }
    }
    await resumeRemote();
    markLocalPlaybackActive();
  }

  /// Seeks to [positionMs] via the zero-quota local JS SDK when local browser
  /// playback is active, falling back to [seekRemote] otherwise.
  Future<void> seek(
    int positionMs, {
    required Future<void> Function() seekRemote,
  }) async {
    if (isLocalPlaybackActive) {
      try {
        await _player!.seek(positionMs);
        return;
      } on Object catch (e) {
        throw SpotifyPlaybackException(
          'Failed to seek Spotify Web player: $e',
          code: 'seekToError',
          cause: e,
        );
      }
    }
    await seekRemote();
  }

  /// Skips to the next track via the zero-quota local JS SDK when local
  /// browser playback is active, falling back to [skipNextRemote] otherwise.
  Future<void> skipNext({
    required Future<void> Function() skipNextRemote,
  }) async {
    if (isLocalPlaybackActive) {
      try {
        await _player!.nextTrack();
        return;
      } on Object catch (e) {
        throw SpotifyPlaybackException(
          'Failed to skip to next track on Spotify Web player: $e',
          code: 'skipNextError',
          cause: e,
        );
      }
    }
    await skipNextRemote();
  }

  /// Skips to the previous track via the zero-quota local JS SDK when local
  /// browser playback is active, falling back to [skipPreviousRemote]
  /// otherwise.
  Future<void> skipPrevious({
    required Future<void> Function() skipPreviousRemote,
  }) async {
    if (isLocalPlaybackActive) {
      try {
        await _player!.previousTrack();
        return;
      } on Object catch (e) {
        throw SpotifyPlaybackException(
          'Failed to skip to previous track on Spotify Web player: $e',
          code: 'skipPreviousError',
          cause: e,
        );
      }
    }
    await skipPreviousRemote();
  }

  /// Gets the local volume (`0.0`..`1.0`) of the active browser player, or
  /// `null` when no player is connected.
  Future<double?> getLocalVolume() async {
    final player = _player;
    if (player == null) {
      return null;
    }
    try {
      final volume = await player.getVolume();
      return volume?.clamp(0.0, 1.0);
    } on Object catch (e) {
      throw SpotifyPlaybackException(
        'Failed to get Spotify Web player volume: $e',
        code: 'getVolumeError',
        cause: e,
      );
    }
  }

  /// Sets the local volume (`0.0`..`1.0`) of the active browser player.
  Future<void> setLocalVolume(double volume) async {
    final player = _player;
    if (player == null) {
      throw const SpotifyConnectionException(
        'Spotify player not connected!',
        code: 'errorConnection',
      );
    }
    try {
      await player.setVolume(volume);
    } on Object catch (e) {
      throw SpotifyPlaybackException(
        'Failed to set Spotify Web player volume: $e',
        code: 'setVolumeError',
        cause: e,
      );
    }
  }

  /// Renames the active Spotify Web Playback SDK player device.
  Future<void> setName(String name) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const SpotifyConnectionException(
        'Player name must not be empty.',
        code: 'setNameError',
      );
    }
    if (!hasActivePlayer) {
      throw const SpotifyConnectionException(
        'Spotify player not connected!',
        code: 'errorConnection',
      );
    }
    try {
      await _player!.setName(trimmedName);
    } on Object catch (e) {
      throw SpotifyConnectionException(
        'Failed to rename Spotify Web player: $e',
        code: 'setNameError',
        cause: e,
      );
    }
  }

  void _handleReady(String deviceId) {
    final trimmedDeviceId = deviceId.trim();
    if (trimmedDeviceId.isEmpty) {
      _disconnectWithError(
        _WebPlaybackError.initialization,
        'Spotify Web Playback SDK ready event returned an empty device ID',
      );
      return;
    }

    _deviceId = trimmedDeviceId;
    if (_deviceIdCompleter != null && !_deviceIdCompleter!.isCompleted) {
      _deviceIdCompleter!.complete(trimmedDeviceId);
    }
    _deviceIdCompleter = null;

    _emit(
      _controllers.connectionStatus,
      const ConnectionStatus('Spotify SDK connected', '', '', connected: true),
    );

    // Web Playback SDK requires Spotify Premium, so a ready player can play
    // on demand and represents a logged-in user session.
    _lastCapabilities = Capabilities(canPlayOnDemand: true);
    _emit(_controllers.capabilities, _lastCapabilities!);
    _emit(
      _controllers.userStatus,
      UserStatus(0, 'OK', 'Connected to Spotify Web Playback SDK'),
    );
  }

  void _handlePlayerStateChanged(
    PlayerState? playerState,
    PlayerContext? playerContext,
  ) {
    if (playerState == null) {
      _lastPlayerState = null;
      _isLocalPlaybackActive = false;
      return;
    }
    _isLocalPlaybackActive = true;
    _lastPlayerState = playerState;
    _emit(_controllers.playerState, playerState);
    if (playerContext != null) {
      _emit(_controllers.playerContext, playerContext);
    }
  }

  void _teardownPlayer() {
    final player = _player;
    _player = null;
    _deviceId = null;
    _isLocalPlaybackActive = false;
    _lastPlayerState = null;

    final completer = _deviceIdCompleter;
    _deviceIdCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete(null);
    }

    player?.disconnect();
  }
}
