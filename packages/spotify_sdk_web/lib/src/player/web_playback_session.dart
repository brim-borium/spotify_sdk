import 'dart:async';
import 'dart:developer' as developer;
import 'dart:js_interop';

import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/models/player_options.dart'
    as options;
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart'
    hide PlayerOptions;
import 'package:spotify_sdk_web/src/interop/web_playback_sdk.dart';
import 'package:web/web.dart' as web;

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
}

/// Minimal JS-interop seam for loading the Spotify Web Playback SDK script and
/// creating browser player instances.
abstract interface class WebPlaybackSdkAdapter {
  /// Whether the Spotify Web Playback SDK script has already been loaded.
  bool get isSdkLoaded;

  /// Ensures the Spotify Web Playback SDK script is injected and ready.
  Future<void> ensureSdkLoaded();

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
  new({this.scriptUrl = defaultSpotifySdkUrl});

  /// Default Spotify Web Playback SDK script URL.
  static const String defaultSpotifySdkUrl =
      'https://sdk.scdn.co/spotify-player.js';

  /// Script URL injected into the document body on first player connection.
  final String scriptUrl;

  bool _sdkLoaded = false;
  Completer<void>? _loadCompleter;

  @override
  bool get isSdkLoaded => _sdkLoaded;

  @override
  Future<void> ensureSdkLoaded() async {
    if (_sdkLoaded) {
      return;
    }
    if (_loadCompleter != null) {
      await _loadCompleter!.future;
      return;
    }

    final completer = Completer<void>();
    _loadCompleter = completer;

    if (onSpotifyWebPlaybackSDKReady != null) {
      developer.log('Reusing previously initialized Spotify Web SDK');
      _sdkLoaded = true;
      completer.complete();
      await completer.future;
      return;
    }

    developer.log('Loading Spotify Web SDK script...');
    onSpotifyWebPlaybackSDKReady = (() {
      _sdkLoaded = true;
      if (!completer.isCompleted) {
        completer.complete();
      }
    }).toJS;

    final script = web.HTMLScriptElement()
      ..src = scriptUrl
      ..onerror = ((JSAny? _) {
        if (!completer.isCompleted) {
          _loadCompleter = null;
          onSpotifyWebPlaybackSDKReady = null;
          completer.completeError(
            const SpotifyConnectionException(
              'Failed to load Spotify Web Playback SDK script.',
              code: 'errorConnection',
            ),
          );
        }
      }).toJS;
    web.document.body?.append(script);

    await completer.future;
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
                developer.log(
                  'Failed to resolve Web Player OAuth token: $error',
                );
              },
            ),
          );
        }).toJS,
      ),
    );

    player
      ..addListener(
        'player_state_changed',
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
        'ready',
        ((WebPlaybackPlayer readyPlayer) {
          final resolvedId = readyPlayer.device_id ?? '';
          player.deviceID = resolvedId;
          developer.log('Spotify SDK ready!');
          events.onReady(resolvedId);
        }).toJS,
      )
      ..addListener(
        'not_ready',
        ((JSAny? _) {
          events.onNotReady();
        }).toJS,
      )
      ..addListener(
        'initialization_error',
        ((WebPlaybackError error) {
          events.onInitializationError(error.message ?? '');
        }).toJS,
      )
      ..addListener(
        'authentication_error',
        ((WebPlaybackError error) {
          events.onAuthenticationError(error.message ?? '');
        }).toJS,
      )
      ..addListener(
        'account_error',
        ((WebPlaybackError error) {
          events.onAccountError(error.message ?? '');
        }).toJS,
      )
      ..addListener(
        'playback_error',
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
    _player
      ..removeListener('player_state_changed')
      ..removeListener('ready')
      ..removeListener('not_ready')
      ..removeListener('initialization_error')
      ..removeListener('authentication_error')
      ..removeListener('account_error')
      ..removeListener('playback_error')
      ..disconnect();
  }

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
}

/// Deep module owning the Spotify Web Playback SDK lifecycle, typed event
/// stream dispatch, capabilities/user-status tracking, and local-vs-remote
/// playback routing.
class WebPlaybackSession {
  /// Creates a [WebPlaybackSession].
  new({
    required this._tokenProvider,
    required this._playerContextEventController,
    required this._playerStateEventController,
    required this._playerCapabilitiesEventController,
    required this._userStateEventController,
    required this._connectionStatusEventController,
    WebPlaybackSdkAdapter? sdkAdapter,
    Logger? logger,
    this._connectTimeout = const Duration(seconds: 10),
  }) : _sdkAdapter = sdkAdapter ?? BrowserWebPlaybackSdkAdapter(),
       _logger = logger ?? Logger();

  final SpotifyAccessTokenProvider _tokenProvider;
  final StreamController<PlayerContext> _playerContextEventController;
  final StreamController<PlayerState> _playerStateEventController;
  final StreamController<Capabilities> _playerCapabilitiesEventController;
  final StreamController<UserStatus> _userStateEventController;
  final StreamController<ConnectionStatus> _connectionStatusEventController;
  final WebPlaybackSdkAdapter _sdkAdapter;
  final Logger _logger;
  final Duration _connectTimeout;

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

  /// Emits a `connecting` [ConnectionStatus] transition.
  void emitConnecting() {
    _connectionStatusEventController.add(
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
    _userStateEventController.add(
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
    await _sdkAdapter.ensureSdkLoaded();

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
          disconnect(
            errorCode: 'Spotify SDK not ready',
            errorDetails: 'Spotify SDK is not ready to take requests',
          );
        },
        onPlayerStateChanged: (playerState, playerContext) {
          if (!identical(_player, player)) return;
          _handlePlayerStateChanged(playerState, playerContext);
        },
        onInitializationError: (message) {
          if (!identical(_player, player)) return;
          disconnect(errorCode: 'Initialization Error', errorDetails: message);
        },
        onAuthenticationError: (message) {
          if (!identical(_player, player)) return;
          if (message.contains('Browser prevented autoplay')) {
            developer.log('authentication_error: $message');
            return;
          }
          disconnect(errorCode: 'Authentication Error', errorDetails: message);
        },
        onAccountError: (message) {
          if (!identical(_player, player)) return;
          disconnect(errorCode: 'Account Error', errorDetails: message);
        },
        onPlaybackError: (message) {
          if (!identical(_player, player)) return;
          developer.log('playback_error: $message');
        },
      ),
    );
    _player = player;

    final bool connected;
    try {
      connected = await player.connect();
    } on Object {
      if (identical(_player, player)) {
        _teardownPlayer();
      }
      rethrow;
    }

    if (!connected) {
      if (identical(_player, player)) {
        disconnect(
          errorCode: 'Initialization Error',
          errorDetails: 'Attempt to connect to the Spotify SDK failed',
        );
      }
      return false;
    }

    try {
      final resolvedDeviceId = await completer.future.timeout(_connectTimeout);
      return resolvedDeviceId != null && resolvedDeviceId.isNotEmpty;
    } on TimeoutException catch (e) {
      _logger.e('Timed out waiting for Web Player device ID resolution: $e');
      if (identical(_player, player)) {
        disconnect(
          errorCode: 'Initialization Error',
          errorDetails: 'Attempt to connect to the Spotify SDK failed',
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
    final hadPlayer = _player != null;
    _teardownPlayer();

    if (logError && errorCode != null) {
      _logger.e('$errorCode: $errorDetails');
    }

    if (hadPlayer || errorCode != null) {
      _connectionStatusEventController.add(
        ConnectionStatus(
          'Spotify SDK disconnected',
          errorCode ?? '',
          errorDetails ?? '',
          connected: false,
        ),
      );
    }

    if (errorCode == 'Account Error') {
      _lastCapabilities = Capabilities(canPlayOnDemand: false);
      _playerCapabilitiesEventController.add(_lastCapabilities!);
      _userStateEventController.add(
        UserStatus(
          1,
          'Account Error',
          errorDetails ?? 'Spotify Premium account required',
        ),
      );
    } else if (errorCode == 'Authentication Error') {
      _userStateEventController.add(
        UserStatus(
          1,
          'Authentication Error',
          errorDetails ?? 'Spotify authentication failed',
        ),
      );
    } else if (errorCode == null) {
      _lastCapabilities = null;
      _userStateEventController.add(
        UserStatus(1, 'Not Logged In', 'Disconnected from Spotify'),
      );
    }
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
    _deviceId = deviceId;
    if (_deviceIdCompleter != null && !_deviceIdCompleter!.isCompleted) {
      _deviceIdCompleter!.complete(deviceId);
    }
    _deviceIdCompleter = null;

    _connectionStatusEventController.add(
      const ConnectionStatus('Spotify SDK connected', '', '', connected: true),
    );

    // Web Playback SDK requires Spotify Premium, so a ready player can play
    // on demand and represents a logged-in user session.
    _lastCapabilities = Capabilities(canPlayOnDemand: true);
    _playerCapabilitiesEventController.add(_lastCapabilities!);
    _userStateEventController.add(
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
    _playerStateEventController.add(playerState);
    if (playerContext != null) {
      _playerContextEventController.add(playerContext);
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
