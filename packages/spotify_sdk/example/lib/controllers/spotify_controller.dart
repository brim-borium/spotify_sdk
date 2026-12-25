import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:logger/logger.dart';
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_example/models/status_log_entry.dart';

/// State Controller that wraps [SpotifySdk] calls and stream providers.
class SpotifyController extends ChangeNotifier {
  /// Creates a [SpotifyController].
  new() {
    _initConnectionLogging();
    _initPlayerStateListening();
  }

  final Logger _logger = Logger(printer: PrettyPrinter());

  // State Properties
  bool _isLoading = false;
  bool _isConnected = false;
  CrossfadeState? _crossfadeState;
  LibraryState? _lastLibraryState;
  Capabilities? _userCapabilities;
  String? _accessToken;
  ConnectionStatus? _lastConnectionStatus;
  PlayerState? _lastPlayerState;
  List<SpotifyDevice> _devices = const [];
  double? _volume;
  PlaybackQueue? _playbackQueue;
  List<ContentItem> _contentItems = const [];
  final List<StatusLogEntry> _logs = [];

  StreamSubscription<ConnectionStatus>? _connectionSubscription;
  StreamSubscription<PlayerState>? _playerStateSubscription;

  // Cached Stream Singletons
  /// Stream of connection status updates.
  late final Stream<ConnectionStatus> connectionStatusStream =
      SpotifySdk.subscribeConnectionStatus().asBroadcastStream();

  /// Stream of player state updates.
  late final Stream<PlayerState> playerStateStream =
      SpotifySdk.subscribePlayerState().asBroadcastStream();

  /// Stream of player context updates.
  late final Stream<PlayerContext> playerContextStream =
      SpotifySdk.subscribePlayerContext().asBroadcastStream();

  /// Stream of user status updates.
  late final Stream<UserStatus> userStatusStream =
      SpotifySdk.subscribeUserStatus().asBroadcastStream();

  /// Stream of capabilities updates.
  late final Stream<Capabilities> capabilitiesStream =
      SpotifySdk.subscribeCapabilities().asBroadcastStream();

  // Getters
  /// Whether an async operation is currently executing.
  bool get isLoading => _isLoading;

  /// Whether Spotify Remote is connected.
  bool get isConnected => _isConnected;

  /// Cached access token.
  String? get accessToken => _accessToken;

  /// Current crossfade state.
  CrossfadeState? get crossfadeState => _crossfadeState;

  /// Last queried library state.
  LibraryState? get lastLibraryState => _lastLibraryState;

  /// User capabilities state.
  Capabilities? get userCapabilities => _userCapabilities;

  /// Last received connection status.
  ConnectionStatus? get lastConnectionStatus => _lastConnectionStatus;

  /// Last received player state.
  PlayerState? get lastPlayerState => _lastPlayerState;

  /// Last fetched Spotify Connect devices.
  List<SpotifyDevice> get devices => _devices;

  /// Last fetched or set volume (`0.0`..`1.0`).
  double? get volume => _volume;

  /// Last fetched playback queue.
  PlaybackQueue? get playbackQueue => _playbackQueue;

  /// Last fetched native App Remote content items.
  List<ContentItem> get contentItems => _contentItems;

  /// Unmodifiable view of active log entries.
  List<StatusLogEntry> get logs => List.unmodifiable(_logs);

  void _initConnectionLogging() {
    try {
      _connectionSubscription = connectionStatusStream.listen(
        (status) {
          _lastConnectionStatus = status;
          _isConnected = status.connected;

          final details = <String>[];
          if (status.message != null && status.message!.isNotEmpty) {
            details.add(status.message!);
          }
          if (status.errorCode != null && status.errorCode!.isNotEmpty) {
            details.add('[Code: ${status.errorCode}]');
          }
          if (status.errorDetails != null) {
            details.add('${status.errorDetails}');
          }

          log(
            'Connection status: '
            '${status.connected ? "Connected" : "Disconnected"}',
            detail: details.isNotEmpty ? details.join(' ') : null,
            severity: status.connected
                ? LogSeverity.success
                : (status.hasError() ? LogSeverity.error : LogSeverity.warning),
          );
          notifyListeners();
        },
        onError: (Object error) {
          log(
            'Connection status stream error: $error',
            severity: LogSeverity.error,
          );
        },
      );
    } on Object catch (e) {
      log(
        'Could not initialize connection stream: $e',
        severity: LogSeverity.error,
      );
    }
  }

  void _initPlayerStateListening() {
    try {
      _playerStateSubscription = playerStateStream.listen(
        (state) {
          _lastPlayerState = state;
          notifyListeners();
        },
        onError: (Object error) {
          log('Player state stream error: $error', severity: LogSeverity.error);
        },
      );
    } on Object catch (e) {
      log(
        'Could not initialize player state stream: $e',
        severity: LogSeverity.error,
      );
    }
  }

  /// Appends a log entry to the in-memory history.
  void log(
    String message, {
    String? detail,
    LogSeverity severity = LogSeverity.info,
  }) {
    final entry = StatusLogEntry(
      message: message,
      detail: detail,
      severity: severity,
    );
    _logs.insert(0, entry);
    if (_logs.length > 100) {
      _logs.removeLast();
    }
    _logger.i('$message ${detail ?? ""}');
    notifyListeners();
  }

  /// Clears log history.
  void clearLogs() {
    _logs.clear();
    notifyListeners();
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _logSpotifyException(String actionName, SpotifyException e) {
    if (e is SpotifyUserCancelledException) {
      log(
        'Cancelled $actionName',
        detail: e.message,
        severity: LogSeverity.warning,
      );
    } else if (e is SpotifyNotInstalledException) {
      log(
        'Spotify app not installed ($actionName)',
        detail: e.message,
        severity: LogSeverity.error,
      );
    } else if (e is SpotifyPremiumRequiredException) {
      log(
        'Spotify Premium required for $actionName',
        detail: e.message,
        severity: LogSeverity.error,
      );
    } else if (e is SpotifyQuotaExceededException) {
      final wait = e.retryAfter != null
          ? ' (retry after ${e.retryAfter!.inSeconds}s)'
          : '';
      log(
        'Quota exceeded while $actionName$wait',
        detail: e.message,
        severity: LogSeverity.error,
      );
    } else if (e is SpotifyRateLimitException) {
      final wait = e.retryAfter != null
          ? ' (retry after ${e.retryAfter!.inSeconds}s)'
          : '';
      log(
        'Rate limited while $actionName$wait',
        detail: e.message,
        severity: LogSeverity.warning,
      );
    } else if (e is SpotifyUnimplementedException) {
      log(
        '$actionName not supported on this platform',
        detail: e.message,
        severity: LogSeverity.warning,
      );
    } else {
      log(
        'Error $actionName',
        detail: '${e.code ?? e.runtimeType}: ${e.message}',
        severity: LogSeverity.error,
      );
    }
  }

  Future<T?> _runSdkCall<T>(
    String actionName,
    Future<T?> Function() call, {
    void Function(T? result)? onSuccess,
  }) async {
    try {
      final result = await call();
      onSuccess?.call(result);
      return result;
    } on SpotifyException catch (e) {
      _logSpotifyException(actionName, e);
      return null;
    } on Exception catch (e) {
      log(
        'Unexpected error $actionName',
        detail: '$e',
        severity: LogSeverity.error,
      );
      return null;
    }
  }

  /// Connects to Spotify Remote using `.env` credentials.
  Future<bool> connectToSpotifyRemote() async {
    _setLoading(true);
    try {
      final clientId = dotenv.env['CLIENT_ID'] ?? '';
      final redirectUrl = dotenv.env['REDIRECT_URL'] ?? '';

      final success = await SpotifySdk.connectToSpotifyRemote(
        clientId: clientId,
        redirectUrl: redirectUrl,
      );

      _isConnected = success;
      log(
        success ? 'Connected to Spotify Remote' : 'Connection attempt failed',
        severity: success ? LogSeverity.success : LogSeverity.error,
      );
      if (success) {
        unawaited(getPlayerState());
      }
      notifyListeners();
      return success;
    } on SpotifyException catch (e) {
      _logSpotifyException('connecting to Spotify', e);
      return false;
    } on Exception catch (e) {
      log(
        'Unexpected error connecting to Spotify',
        detail: '$e',
        severity: LogSeverity.error,
      );
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Retrieves current PlayerState on demand.
  Future<PlayerState?> getPlayerState() async {
    return await _runSdkCall(
      'getting player state',
      SpotifySdk.getPlayerState,
      onSuccess: (state) {
        if (state != null) {
          _lastPlayerState = state;
          notifyListeners();
        }
      },
    );
  }

  /// Retrieves Spotify OAuth access token via serverless PKCE.
  Future<String?> getAccessToken() async {
    _setLoading(true);
    try {
      final clientId = dotenv.env['CLIENT_ID'] ?? '';
      final redirectUrl = dotenv.env['REDIRECT_URL'] ?? '';

      const scope =
          'app-remote-control, '
          'user-read-playback-state, '
          'user-modify-playback-state, '
          'playlist-read-private, '
          'playlist-modify-public,user-read-currently-playing';

      final token = await SpotifySdk.authorize(
        clientId: clientId,
        redirectUrl: redirectUrl,
        scope: scope,
      );

      _accessToken = token.accessToken;
      log(
        'Successfully acquired Spotify PKCE Token',
        detail: token.hasRefreshToken
            ? 'Refreshable token (expires ${token.expiresAt.toIso8601String()})'
            : null,
        severity: LogSeverity.success,
      );
      notifyListeners();
      return token.accessToken;
    } on SpotifyException catch (e) {
      _logSpotifyException('getting access token', e);
      return null;
    } on Exception catch (e) {
      log(
        'Error getting access token',
        detail: '$e',
        severity: LogSeverity.error,
      );
      return null;
    } finally {
      _setLoading(false);
    }
  }

  /// Checks whether Spotify app is installed on the device.
  Future<bool> checkIsSpotifyInstalled() async {
    _setLoading(true);
    try {
      final installed = await SpotifySdk.isSpotifyInstalled();
      log(
        installed ? 'Spotify app is installed' : 'Spotify app is NOT installed',
        severity: installed ? LogSeverity.success : LogSeverity.info,
      );
      return installed;
    } on Exception catch (e) {
      log(
        'Error checking if Spotify is installed',
        detail: '$e',
        severity: LogSeverity.error,
      );
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Retrieves Spotify OAuth swap token for custom token-swap backend
  /// architectures.
  Future<String?> getSwapToken() async {
    _setLoading(true);
    try {
      final clientId = dotenv.env['CLIENT_ID'] ?? '';
      final redirectUrl = dotenv.env['REDIRECT_URL'] ?? '';

      const scope =
          'app-remote-control, '
          'user-read-playback-state, '
          'user-modify-playback-state, '
          'playlist-read-private, '
          'playlist-modify-public,user-read-currently-playing';

      final token = await SpotifySdk.getSwapToken(
        clientId: clientId,
        redirectUrl: redirectUrl,
        scope: scope,
      );

      log(
        'Acquired Swap Token / Authorization Code',
        detail: token,
        severity: LogSeverity.success,
      );
      return token;
    } on SpotifyException catch (e) {
      _logSpotifyException('getting swap token', e);
      return null;
    } on Exception catch (e) {
      log(
        'Error getting swap token',
        detail: '$e',
        severity: LogSeverity.error,
      );
      return null;
    } finally {
      _setLoading(false);
    }
  }

  /// Disconnects from Spotify Remote.
  Future<bool> disconnect() async {
    _setLoading(true);
    try {
      final success = await SpotifySdk.disconnect();
      if (success) {
        _isConnected = false;
        _lastPlayerState = null;
      }
      log(
        success ? 'Disconnected from Spotify' : 'Disconnect call failed',
        severity: success ? LogSeverity.info : LogSeverity.warning,
      );
      notifyListeners();
      return success;
    } on SpotifyException catch (e) {
      _logSpotifyException('disconnecting from Spotify', e);
      return false;
    } on Exception catch (e) {
      log(
        'Error disconnecting from Spotify',
        detail: '$e',
        severity: LogSeverity.error,
      );
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Plays track or context URI.
  Future<void> play({required String spotifyUri, bool asRadio = false}) async {
    await _runSdkCall(
      'playing URI',
      () => SpotifySdk.play(spotifyUri: spotifyUri, asRadio: asRadio),
      onSuccess: (_) async {
        log('Started playing: $spotifyUri', severity: LogSeverity.success);
        await Future<void>.delayed(const Duration(milliseconds: 300));
        await getPlayerState();
        await Future<void>.delayed(const Duration(milliseconds: 700));
        await getPlayerState();
      },
    );
  }

  /// Pauses active playback.
  Future<void> pause() async {
    await _runSdkCall(
      'pausing playback',
      SpotifySdk.pause,
      onSuccess: (_) {
        log('Playback paused');
        if (_lastPlayerState != null) {
          _lastPlayerState = PlayerState(
            _lastPlayerState!.track,
            _lastPlayerState!.playbackSpeed,
            _lastPlayerState!.playbackPosition,
            _lastPlayerState!.playbackOptions,
            _lastPlayerState!.playbackRestrictions,
            isPaused: true,
          );
          notifyListeners();
        }
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 250))
              .then((_) => getPlayerState()),
        );
      },
    );
  }

  /// Resumes paused playback.
  Future<void> resume() async {
    await _runSdkCall(
      'resuming playback',
      SpotifySdk.resume,
      onSuccess: (_) {
        log('Playback resumed');
        if (_lastPlayerState != null) {
          _lastPlayerState = PlayerState(
            _lastPlayerState!.track,
            _lastPlayerState!.playbackSpeed,
            _lastPlayerState!.playbackPosition,
            _lastPlayerState!.playbackOptions,
            _lastPlayerState!.playbackRestrictions,
            isPaused: false,
          );
          notifyListeners();
        }
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 250))
              .then((_) => getPlayerState()),
        );
      },
    );
  }

  /// Skips to next track.
  Future<void> skipNext() async {
    await _runSdkCall(
      'skipping next',
      SpotifySdk.skipNext,
      onSuccess: (_) async {
        log('Skipped to next track');
        await Future<void>.delayed(const Duration(milliseconds: 300));
        await getPlayerState();
        await Future<void>.delayed(const Duration(milliseconds: 700));
        await getPlayerState();
      },
    );
  }

  /// Skips to previous track.
  Future<void> skipPrevious() async {
    await _runSdkCall(
      'skipping previous',
      SpotifySdk.skipPrevious,
      onSuccess: (_) async {
        log('Skipped to previous track');
        await Future<void>.delayed(const Duration(milliseconds: 300));
        await getPlayerState();
        await Future<void>.delayed(const Duration(milliseconds: 700));
        await getPlayerState();
      },
    );
  }

  /// Skips to specific track index in context.
  Future<void> skipToIndex({
    required String spotifyUri,
    required int index,
  }) async {
    await _runSdkCall(
      'skipping to index',
      () => SpotifySdk.skipToIndex(spotifyUri: spotifyUri, trackIndex: index),
      onSuccess: (_) async {
        log('Skipped to index $index in $spotifyUri');
        await Future<void>.delayed(const Duration(milliseconds: 300));
        await getPlayerState();
        await Future<void>.delayed(const Duration(milliseconds: 700));
        await getPlayerState();
      },
    );
  }

  /// Queues a Spotify track URI.
  Future<void> queue({required String spotifyUri}) async {
    await _runSdkCall(
      'queueing track',
      () => SpotifySdk.queue(spotifyUri: spotifyUri),
      onSuccess: (_) {
        log('Queued URI: $spotifyUri', severity: LogSeverity.success);
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 250))
              .then((_) => getPlayerState()),
        );
      },
    );
  }

  /// Seeks to absolute milliseconds.
  Future<void> seekTo(int ms) async {
    await _runSdkCall(
      'seeking',
      () => SpotifySdk.seekTo(positionedMilliseconds: ms),
      onSuccess: (_) {
        log('Sought to ${ms}ms');
        if (_lastPlayerState != null) {
          _lastPlayerState = PlayerState(
            _lastPlayerState!.track,
            _lastPlayerState!.playbackSpeed,
            ms,
            _lastPlayerState!.playbackOptions,
            _lastPlayerState!.playbackRestrictions,
            isPaused: _lastPlayerState!.isPaused,
          );
          notifyListeners();
        }
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 250))
              .then((_) => getPlayerState()),
        );
      },
    );
  }

  /// Seeks relative milliseconds.
  Future<void> seekToRelative(int relativeMs) async {
    await _runSdkCall(
      'relative seek',
      () => SpotifySdk.seekToRelativePosition(relativeMilliseconds: relativeMs),
      onSuccess: (_) {
        log('Sought relative ${relativeMs}ms');
        if (_lastPlayerState != null) {
          final currentMs = _lastPlayerState!.playbackPosition;
          final duration = _lastPlayerState!.track?.duration ?? 0;
          final newMs = (currentMs + relativeMs).clamp(0, duration);
          _lastPlayerState = PlayerState(
            _lastPlayerState!.track,
            _lastPlayerState!.playbackSpeed,
            newMs,
            _lastPlayerState!.playbackOptions,
            _lastPlayerState!.playbackRestrictions,
            isPaused: _lastPlayerState!.isPaused,
          );
          notifyListeners();
        }
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 250))
              .then((_) => getPlayerState()),
        );
      },
    );
  }

  /// Toggles shuffle mode.
  Future<void> toggleShuffle() async {
    await _runSdkCall(
      'toggling shuffle',
      SpotifySdk.toggleShuffle,
      onSuccess: (_) {
        log('Toggled shuffle mode');
        if (_lastPlayerState != null) {
          final currentShuffle = _lastPlayerState!.playbackOptions.isShuffling;
          final newOptions = PlayerOptions(
            _lastPlayerState!.playbackOptions.repeatMode,
            isShuffling: !currentShuffle,
          );
          _lastPlayerState = PlayerState(
            _lastPlayerState!.track,
            _lastPlayerState!.playbackSpeed,
            _lastPlayerState!.playbackPosition,
            newOptions,
            _lastPlayerState!.playbackRestrictions,
            isPaused: _lastPlayerState!.isPaused,
          );
          notifyListeners();
        }
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 250))
              .then((_) => getPlayerState()),
        );
      },
    );
  }

  /// Explicitly sets shuffle status.
  Future<void> setShuffle({required bool shuffle}) async {
    await _runSdkCall(
      'setting shuffle',
      () => SpotifySdk.setShuffle(shuffle: shuffle),
      onSuccess: (_) {
        log('Set shuffle to $shuffle');
        if (_lastPlayerState != null) {
          final newOptions = PlayerOptions(
            _lastPlayerState!.playbackOptions.repeatMode,
            isShuffling: shuffle,
          );
          _lastPlayerState = PlayerState(
            _lastPlayerState!.track,
            _lastPlayerState!.playbackSpeed,
            _lastPlayerState!.playbackPosition,
            newOptions,
            _lastPlayerState!.playbackRestrictions,
            isPaused: _lastPlayerState!.isPaused,
          );
          notifyListeners();
        }
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 250))
              .then((_) => getPlayerState()),
        );
      },
    );
  }

  /// Toggles repeat mode.
  Future<void> toggleRepeat() async {
    await _runSdkCall(
      'toggling repeat',
      SpotifySdk.toggleRepeat,
      onSuccess: (_) {
        log('Toggled repeat mode');
        if (_lastPlayerState != null) {
          final currentMode = _lastPlayerState!.playbackOptions.repeatMode;
          final nextMode = currentMode == SpotifyRepeatMode.off
              ? SpotifyRepeatMode.context
              : (currentMode == SpotifyRepeatMode.context
                    ? SpotifyRepeatMode.track
                    : SpotifyRepeatMode.off);
          final newOptions = PlayerOptions(
            nextMode,
            isShuffling: _lastPlayerState!.playbackOptions.isShuffling,
          );
          _lastPlayerState = PlayerState(
            _lastPlayerState!.track,
            _lastPlayerState!.playbackSpeed,
            _lastPlayerState!.playbackPosition,
            newOptions,
            _lastPlayerState!.playbackRestrictions,
            isPaused: _lastPlayerState!.isPaused,
          );
          notifyListeners();
        }
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 250))
              .then((_) => getPlayerState()),
        );
      },
    );
  }

  /// Sets explicit repeat mode.
  Future<void> setRepeatMode(SpotifyRepeatMode mode) async {
    await _runSdkCall(
      'setting repeat mode',
      () => SpotifySdk.setRepeatMode(repeatMode: mode),
      onSuccess: (_) {
        log('Set repeat mode to ${mode.name}');
        if (_lastPlayerState != null) {
          final newOptions = PlayerOptions(
            mode,
            isShuffling: _lastPlayerState!.playbackOptions.isShuffling,
          );
          _lastPlayerState = PlayerState(
            _lastPlayerState!.track,
            _lastPlayerState!.playbackSpeed,
            _lastPlayerState!.playbackPosition,
            newOptions,
            _lastPlayerState!.playbackRestrictions,
            isPaused: _lastPlayerState!.isPaused,
          );
          notifyListeners();
        }
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 250))
              .then((_) => getPlayerState()),
        );
      },
    );
  }

  /// Sets podcast playback speed.
  Future<void> setPodcastPlaybackSpeed(PodcastPlaybackSpeed speed) async {
    await _runSdkCall(
      'setting podcast speed',
      () => SpotifySdk.setPodcastPlaybackSpeed(podcastPlaybackSpeed: speed),
      onSuccess: (_) {
        log('Set podcast speed to ${speed.name}');
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 250))
              .then((_) => getPlayerState()),
        );
      },
    );
  }

  /// Adds item to user library.
  Future<void> addToLibrary({required String spotifyUri}) async {
    await _runSdkCall(
      'adding to library',
      () => SpotifySdk.addToLibrary(spotifyUri: spotifyUri),
      onSuccess: (_) {
        log('Added $spotifyUri to library', severity: LogSeverity.success);
      },
    );
  }

  /// Removes item from user library.
  Future<void> removeFromLibrary({required String spotifyUri}) async {
    await _runSdkCall(
      'removing from library',
      () => SpotifySdk.removeFromLibrary(spotifyUri: spotifyUri),
      onSuccess: (_) {
        log('Removed $spotifyUri from library');
      },
    );
  }

  /// Gets library state of item.
  Future<LibraryState?> getLibraryState({required String spotifyUri}) async {
    return await _runSdkCall(
      'getting library state',
      () => SpotifySdk.getLibraryState(spotifyUri: spotifyUri),
      onSuccess: (state) {
        _lastLibraryState = state;
        log('Fetched library state for $spotifyUri');
        notifyListeners();
      },
    );
  }

  /// Gets user capabilities for URI.
  Future<Capabilities?> getCapabilities({required String spotifyUri}) async {
    return await _runSdkCall(
      'getting capabilities',
      () => SpotifySdk.getCapabilities(spotifyUri: spotifyUri),
      onSuccess: (capabilities) {
        _userCapabilities = capabilities;
        log('Fetched capabilities for $spotifyUri');
        notifyListeners();
      },
    );
  }

  /// Fetches current crossfade state.
  Future<CrossfadeState?> getCrossfadeState() async {
    return await _runSdkCall(
      'getting crossfade state',
      SpotifySdk.getCrossFadeState,
      onSuccess: (state) {
        _crossfadeState = state;
        log('Fetched crossfade state: enabled=${state?.isEnabled}');
        notifyListeners();
      },
    );
  }

  /// Switches playback to local device.
  Future<void> switchToLocalDevice() async {
    await _runSdkCall(
      'switching to local device',
      SpotifySdk.switchToLocalDevice,
      onSuccess: (_) {
        log('Switched playback to local device', severity: LogSeverity.success);
      },
    );
  }

  /// Fetches available Spotify Connect devices.
  Future<List<SpotifyDevice>?> getAvailableDevices() async {
    return await _runSdkCall(
      'getting available devices',
      SpotifySdk.getAvailableDevices,
      onSuccess: (devices) {
        if (devices != null) {
          _devices = devices;
          log(
            'Fetched ${devices.length} Spotify Connect device(s)',
            severity: LogSeverity.success,
          );
          notifyListeners();
        }
      },
    );
  }

  /// Transfers playback to the target Spotify Connect [deviceId].
  Future<void> transferPlayback(String deviceId, {bool play = true}) async {
    await _runSdkCall(
      'transferring playback',
      () => SpotifySdk.transferPlayback(deviceId, play: play),
      onSuccess: (_) {
        log(
          'Transferred playback to device $deviceId',
          severity: LogSeverity.success,
        );
        unawaited(getAvailableDevices());
      },
    );
  }

  /// Fetches current playback volume (`0.0`..`1.0`).
  Future<double?> getVolume() async {
    return await _runSdkCall(
      'getting volume',
      SpotifySdk.getVolume,
      onSuccess: (value) {
        _volume = value;
        log(
          value != null
              ? 'Current volume: ${(value * 100).round()}%'
              : 'No active device volume reported',
        );
        notifyListeners();
      },
    );
  }

  /// Sets playback volume (`0.0`..`1.0`).
  Future<void> setVolume(double volume, {String? deviceId}) async {
    await _runSdkCall(
      'setting volume',
      () => SpotifySdk.setVolume(volume, deviceId: deviceId),
      onSuccess: (_) {
        _volume = volume;
        log(
          'Set volume to ${(volume * 100).round()}%',
          severity: LogSeverity.success,
        );
        notifyListeners();
      },
    );
  }

  /// Fetches the user's current playback queue.
  Future<PlaybackQueue?> getQueue() async {
    return await _runSdkCall(
      'getting playback queue',
      SpotifySdk.getQueue,
      onSuccess: (queue) {
        if (queue != null) {
          _playbackQueue = queue;
          log(
            'Fetched queue (${queue.queue.length} upcoming item(s))',
            severity: LogSeverity.success,
          );
          notifyListeners();
        }
      },
    );
  }

  /// Renames the active Spotify Web Playback SDK player device.
  Future<void> setName(String name) async {
    await _runSdkCall(
      'renaming web player',
      () => SpotifySdk.setName(name),
      onSuccess: (_) {
        log('Renamed player to "$name"', severity: LogSeverity.success);
      },
    );
  }

  /// Fetches recommended native ContentApi items.
  Future<List<ContentItem>?> getRecommendedContentItems([
    ContentType contentType = ContentType.defaultType,
  ]) async {
    return await _runSdkCall(
      'getting recommended content items',
      () => SpotifySdk.getRecommendedContentItems(contentType),
      onSuccess: (items) {
        if (items != null) {
          _contentItems = items;
          log(
            'Loaded ${items.length} recommended ${contentType.name} item(s)',
            severity: LogSeverity.success,
          );
          notifyListeners();
        }
      },
    );
  }

  /// Fetches child items of a native ContentApi container.
  Future<List<ContentItem>?> getChildrenOfContentItem(ContentItem item) async {
    return await _runSdkCall(
      'getting children of content item',
      () => SpotifySdk.getChildrenOfContentItem(item),
      onSuccess: (items) {
        if (items != null) {
          _contentItems = items;
          log(
            'Loaded ${items.length} child item(s) for "${item.title}"',
            severity: LogSeverity.success,
          );
          notifyListeners();
        }
      },
    );
  }

  /// Plays a native ContentApi item.
  Future<void> playContentItem(ContentItem item) async {
    await _runSdkCall(
      'playing content item',
      () => SpotifySdk.playContentItem(item),
      onSuccess: (_) {
        log(
          'Playing content item "${item.title}"',
          severity: LogSeverity.success,
        );
      },
    );
  }

  @override
  void dispose() {
    unawaited(_connectionSubscription?.cancel());
    unawaited(_playerStateSubscription?.cancel());
    super.dispose();
  }
}
