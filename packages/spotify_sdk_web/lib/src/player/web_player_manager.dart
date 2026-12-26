import 'dart:async';
import 'dart:developer';
import 'dart:js_interop';

import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:spotify_sdk_web/src/interop/web_playback_sdk.dart';
import 'package:spotify_sdk_web/src/player/web_player_dispatcher.dart';

/// Manages Spotify Web Playback SDK Player instance lifecycle and device ID.
class WebPlayerManager {
  /// Constructor
  new({required this.tokenProvider, required this.playerDispatcher});

  /// Authentication token provider.
  final SpotifyAccessTokenProvider tokenProvider;

  /// Player event dispatcher.
  final WebPlayerDispatcher playerDispatcher;

  Player? _currentPlayer;
  Completer<String>? _deviceIdCompleter;
  String? _connectedDeviceId;
  bool _isLocalPlaybackActive = false;

  /// Active Player instance.
  Player? get currentPlayer => _currentPlayer;

  /// Whether a live Web Playback SDK player instance is connected and ready
  /// with a resolved [deviceId].
  bool get hasActivePlayer =>
      _currentPlayer != null && (deviceId?.isNotEmpty ?? false);

  /// Whether playback is currently active on this local Web Playback SDK
  /// player rather than idle or transferred to a remote Connect device.
  bool get isLocalPlaybackActive => hasActivePlayer && _isLocalPlaybackActive;

  /// Updates whether playback is currently active on the local browser player.
  set isLocalPlaybackActive(bool active) {
    _isLocalPlaybackActive = active;
  }

  /// Device ID of active player.
  String? get deviceId => _currentPlayer?.deviceID ?? _connectedDeviceId;

  /// Connects to Spotify Web Playback SDK and resolves device ID via Completer.
  Future<bool> connectPlayer({
    String playerName = 'Spotify SDK',
    Duration timeout = const Duration(seconds: 10),
  }) async {
    if (_currentPlayer != null && _currentPlayer!.deviceID != null) {
      return true;
    }

    _deviceIdCompleter = Completer<String>();

    _currentPlayer = Player(
      PlayerOptions(
        name: playerName,
        getOAuthToken: ((JSFunction callback, JSAny? t) {
          unawaited(
            tokenProvider.getValidAccessToken().then(
              (value) => callback.callAsFunction(null, value.toJS),
              onError: (Object error, StackTrace _) {
                log('Failed to resolve Web Player OAuth token: $error');
              },
            ),
          );
        }).toJS,
      ),
    );

    playerDispatcher.registerPlayerEvents(_currentPlayer!);

    final result = await _currentPlayer!.connect().toDart;
    if (result != null && (result as JSBoolean).toDart) {
      try {
        final resolvedDeviceId = await _deviceIdCompleter!.future.timeout(
          timeout,
        );
        _currentPlayer!.deviceID = resolvedDeviceId;
        _connectedDeviceId = resolvedDeviceId;
        return true;
      } on Exception catch (e) {
        log('Timed out waiting for Web Player device ID resolution: $e');
        return false;
      }
    } else {
      return false;
    }
  }

  /// Resolves device ID completer when WebPlayerDispatcher fires connected.
  void handleConnected(String deviceId) {
    _connectedDeviceId = deviceId;
    if (_currentPlayer != null) {
      _currentPlayer!.deviceID = deviceId;
    }
    if (_deviceIdCompleter != null && !_deviceIdCompleter!.isCompleted) {
      _deviceIdCompleter!.complete(deviceId);
    }
  }

  /// Renames the active Spotify Web Playback SDK player device.
  Future<void> setName(String name) async {
    final player = _currentPlayer;
    if (player == null) {
      throw const SpotifyConnectionException(
        'Spotify player not connected!',
        code: 'errorConnection',
      );
    }
    try {
      await player.setName(name).toDart;
    } on Object catch (e) {
      throw SpotifyConnectionException(
        'Failed to rename Spotify Web player: $e',
        code: 'setNameError',
        cause: e,
      );
    }
  }

  /// Gets the local volume (`0.0`..`1.0`) of the active Web Playback SDK
  /// player, or `null` when no player is connected.
  Future<double?> getVolume() async {
    final player = _currentPlayer;
    if (player == null) {
      return null;
    }
    try {
      final result = await player.getVolume().toDart;
      if (result == null) {
        return null;
      }
      return (result as JSNumber).toDartDouble.clamp(0.0, 1.0);
    } on Object catch (e) {
      throw SpotifyPlaybackException(
        'Failed to get Spotify Web player volume: $e',
        code: 'getVolumeError',
        cause: e,
      );
    }
  }

  /// Sets the local volume (`0.0`..`1.0`) of the active Web Playback SDK
  /// player.
  Future<void> setVolume(double volume) async {
    final player = _currentPlayer;
    if (player == null) {
      throw const SpotifyConnectionException(
        'Spotify player not connected!',
        code: 'errorConnection',
      );
    }
    try {
      await player.setVolume(volume).toDart;
    } on Object catch (e) {
      throw SpotifyPlaybackException(
        'Failed to set Spotify Web player volume: $e',
        code: 'setVolumeError',
        cause: e,
      );
    }
  }

  /// Disconnects active player and cleans up event listeners.
  void disconnect() {
    _connectedDeviceId = null;
    _isLocalPlaybackActive = false;
    if (_currentPlayer != null) {
      playerDispatcher.unregisterPlayerEvents(_currentPlayer!);
      _currentPlayer!.disconnect();
      _currentPlayer = null;
    }
    if (_deviceIdCompleter != null && !_deviceIdCompleter!.isCompleted) {
      _deviceIdCompleter!.completeError(StateError('Player disconnected'));
    }
    _deviceIdCompleter = null;
  }
}
