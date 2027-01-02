import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:spotify_sdk_desktop/src/connect/adaptive_poller.dart';
import 'package:spotify_sdk_desktop/src/connect/connect_artwork_fetcher.dart';
import 'package:spotify_sdk_desktop/src/connect/connect_auth_session.dart';
import 'package:spotify_sdk_desktop/src/connect/connect_device_selector.dart';
import 'package:spotify_sdk_desktop/src/connect/connect_profile_probe.dart';
import 'package:spotify_sdk_desktop/src/connect/connect_state_mapper.dart';
import 'package:spotify_sdk_desktop/src/connect/desktop_connection_lifecycle.dart';
import 'package:spotify_sdk_desktop/src/connect/desktop_polling_config.dart';
import 'package:spotify_sdk_desktop/src/driver/spotify_desktop_driver.dart';
import 'package:spotify_sdk_desktop/src/platform/desktop_browser_launcher.dart';
import 'package:spotify_sdk_desktop/src/platform/desktop_spotify_availability.dart';
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';
import 'package:spotify_sdk_web_api/library.dart';
import 'package:spotify_sdk_web_api/player.dart';

/// Default pure-Dart desktop driver backed by Spotify Connect Web API
/// (`spotify_sdk_web_api` [PlayerApi] + [LibraryApi]) and serverless loopback
/// PKCE (`spotify_sdk_auth` [SpotifyAuthClient] + [LoopbackOAuthAdapter]).
class ConnectDesktopDriver implements SpotifyDesktopDriver {
  /// Creates a [ConnectDesktopDriver].
  ///
  /// All I/O boundaries ([httpClient], [oauthAdapter], [browserLauncher],
  /// [availabilityChecker], [authClient], [tokenStore], [timerFactory],
  /// [retryDelay], [appLifecycleStream], `localHostname`) are injectable for
  /// deterministic testing and custom desktop apps.
  new({
    SpotifyAuthClient? authClient,
    SpotifyTokenStore? tokenStore,
    SpotifyOAuthAdapter? oauthAdapter,
    DesktopBrowserLauncher? browserLauncher,
    DesktopSpotifyAvailabilityChecker? availabilityChecker,
    http.Client? httpClient,
    this._pollingConfig = const DesktopPollingConfig(),
    Future<void> Function(Duration duration)? retryDelay,
    DesktopTimerFactory? timerFactory,
    Stream<AppLifecycleState>? appLifecycleStream,
    this._localHostname,
    Logger? logger,
  }) : _browserLauncher =
           browserLauncher ?? const SystemDesktopBrowserLauncher(),
       _availabilityChecker =
           availabilityChecker ??
           const DefaultDesktopSpotifyAvailabilityChecker(),
       _httpClient = httpClient ?? http.Client(),
       _ownsHttpClient = httpClient == null,
       _logger = logger ?? Logger() {
    final effectiveOAuthAdapter =
        oauthAdapter ??
        LoopbackOAuthAdapter(launchUrl: _browserLauncher.launch);
    _authSession = ConnectAuthSession(
      oauthAdapter: effectiveOAuthAdapter,
      httpClient: _httpClient,
      defaultScopes: defaultScopes,
      authClient: authClient,
      tokenStore: tokenStore,
      onAuthorized: (detail) => _emitUserStatus(_loggedInUserStatus(detail)),
      onCleared: (detail) => _emitUserStatus(_loggedOutUserStatus(detail)),
    );
    _webApiHttpClient = SpotifyWebApiHttpClient(
      tokenProvider: _authSession,
      options: SpotifyWebApiClientOptions(
        inner: _httpClient,
        delay: retryDelay,
      ),
    );
    _playerApi = PlayerApi(_webApiHttpClient);
    _libraryApi = LibraryApi(_webApiHttpClient);
    _connectApiClient = SpotifyConnectApiClient(
      tokenProvider: _authSession,
      webApiHttpClient: _webApiHttpClient,
      playerApi: _playerApi,
    );

    _playerStateController = StreamController<PlayerState>.broadcast(
      onListen: _notifyPlaybackObserversChanged,
      onCancel: _notifyPlaybackObserversChanged,
    );
    _playerContextController = StreamController<PlayerContext>.broadcast(
      onListen: _notifyPlaybackObserversChanged,
      onCancel: _notifyPlaybackObserversChanged,
    );

    _lifecycle = DesktopConnectionLifecycle(
      reconnectProbe: _probeSessionForReconnect,
      onReconnected: _handleReconnected,
      onConnectionLost: _handleConnectionLost,
      appLifecycleStream: appLifecycleStream,
      timerFactory: timerFactory,
    );

    _poller = AdaptivePlaybackPoller(
      config: _pollingConfig,
      poll: _pollPlaybackState,
      isObserved: _hasPlaybackObservers,
      timerFactory: timerFactory,
    );
  }

  /// Default OAuth scopes requested by [authorize] and [connectToSpotifyRemote]
  /// when `scope` is omitted.
  static const String defaultScopes =
      'user-read-email user-read-private user-read-playback-state '
      'user-modify-playback-state user-read-currently-playing '
      'user-library-read user-library-modify';

  static const String _additionalPlaybackTypes = 'track,episode';
  static const int _userStatusOkCode = 0;
  static const String _userStatusOkShortMessage = 'OK';
  static const int _userStatusNotLoggedInCode = 1;
  static const String _userStatusNotLoggedInShortMessage = 'Not Logged In';

  static UserStatus _loggedInUserStatus(String detail) =>
      UserStatus(_userStatusOkCode, _userStatusOkShortMessage, detail);

  static UserStatus _loggedOutUserStatus(String detail) => UserStatus(
    _userStatusNotLoggedInCode,
    _userStatusNotLoggedInShortMessage,
    detail,
  );

  final DesktopBrowserLauncher _browserLauncher;
  final DesktopSpotifyAvailabilityChecker _availabilityChecker;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final DesktopPollingConfig _pollingConfig;
  final String? _localHostname;
  final Logger _logger;

  late final ConnectAuthSession _authSession;
  late final SpotifyWebApiHttpClient _webApiHttpClient;
  late final PlayerApi _playerApi;
  late final LibraryApi _libraryApi;
  late final SpotifyConnectApiClient _connectApiClient;
  late final DesktopConnectionLifecycle _lifecycle;
  late final AdaptivePlaybackPoller _poller;

  late final StreamController<PlayerState> _playerStateController;
  late final StreamController<PlayerContext> _playerContextController;
  final StreamController<Capabilities> _capabilitiesController =
      StreamController<Capabilities>.broadcast();
  final StreamController<UserStatus> _userStatusController =
      StreamController<UserStatus>.broadcast();

  PlayerState? _lastPlayerState;
  PlayerContext? _lastPlayerContext;
  Capabilities? _lastCapabilities;
  UserStatus? _lastUserStatus;
  bool _disposed = false;

  /// Active polling configuration.
  DesktopPollingConfig get pollingConfig => _pollingConfig;

  /// Current deterministic [SpotifyConnectionState].
  SpotifyConnectionState get connectionState => _lifecycle.currentState;

  /// Most recent timer interval scheduled by the adaptive poller.
  Duration? get currentPollDelay => _poller.lastScheduledDelay;

  /// Whether playback polling is currently suspended due to `QUOTA_EXCEEDED`.
  bool get isPollingPausedForQuota => _poller.isPausedForQuota;

  bool _hasPlaybackObservers() =>
      _playerStateController.hasListener ||
      _playerContextController.hasListener;

  void _notifyPlaybackObserversChanged() {
    if (_disposed) {
      return;
    }
    _poller.onObservedChanged(observed: _hasPlaybackObservers());
  }

  void _emitCapabilities(Capabilities capabilities) {
    if (_disposed || _capabilitiesController.isClosed) {
      return;
    }
    if (_lastCapabilities?.canPlayOnDemand == capabilities.canPlayOnDemand) {
      return;
    }
    _lastCapabilities = capabilities;
    _capabilitiesController.add(capabilities);
  }

  void _emitUserStatus(UserStatus status) {
    if (_disposed || _userStatusController.isClosed) {
      return;
    }
    final previous = _lastUserStatus;
    if (previous != null &&
        previous.code == status.code &&
        previous.shortMessage == status.shortMessage &&
        previous.longMessage == status.longMessage) {
      return;
    }
    _lastUserStatus = status;
    _userStatusController.add(status);
  }

  void _clearCachedPlaybackSnapshot() {
    _lastPlayerState = null;
    _lastPlayerContext = null;
  }

  void _emitPlayerSnapshot(
    PlayerState state,
    PlayerContext? context, {
    required bool forceEmit,
  }) {
    final stateChanged = !playerStatesEqual(_lastPlayerState, state);
    _lastPlayerState = state;
    if ((forceEmit || stateChanged) &&
        !_disposed &&
        !_playerStateController.isClosed) {
      _playerStateController.add(state);
    }

    if (context != null) {
      final contextChanged = !playerContextsEqual(_lastPlayerContext, context);
      _lastPlayerContext = context;
      if ((forceEmit || contextChanged) &&
          !_disposed &&
          !_playerContextController.isClosed) {
        _playerContextController.add(context);
      }
    } else {
      _lastPlayerContext = null;
    }
  }

  void _handleReconnected() {
    if (_disposed) {
      return;
    }
    _emitUserStatus(_loggedInUserStatus('Reconnected to Spotify'));
    _poller.start();
  }

  void _handleConnectionLost() {
    _poller.stop();
  }

  Future<CurrentlyPlayingContextObject?> _fetchCurrentPlaybackDto() =>
      _playerApi.getInformationAboutTheUsersCurrentPlayback(
        additionalTypes: _additionalPlaybackTypes,
      );

  Future<void> _probeSessionForReconnect() async {
    try {
      final dto = await _fetchCurrentPlaybackDto();
      if (dto != null) {
        final state = mapCurrentlyPlayingToPlayerState(dto);
        final context = mapCurrentlyPlayingToPlayerContext(dto);
        _emitPlayerSnapshot(state, context, forceEmit: false);
      } else {
        _clearCachedPlaybackSnapshot();
      }
      if (_lastCapabilities == null) {
        _emitCapabilities(Capabilities(canPlayOnDemand: true));
      }
    } on SpotifyPremiumRequiredException {
      _emitCapabilities(Capabilities(canPlayOnDemand: false));
      rethrow;
    } on SpotifyAuthenticationException catch (e) {
      _emitUserStatus(_loggedOutUserStatus(e.message));
      rethrow;
    }
  }

  Future<AdaptivePollOutcome> _pollPlaybackState() async {
    try {
      final dto = await _fetchCurrentPlaybackDto();
      if (_lastCapabilities == null) {
        _emitCapabilities(Capabilities(canPlayOnDemand: true));
      }
      if (dto == null) {
        _clearCachedPlaybackSnapshot();
        return const AdaptivePollOutcome.idle();
      }
      final state = mapCurrentlyPlayingToPlayerState(dto);
      final context = mapCurrentlyPlayingToPlayerContext(dto);
      final changed = !playerStatesEqual(_lastPlayerState, state);
      _emitPlayerSnapshot(state, context, forceEmit: false);
      if (!state.isPaused) {
        return const AdaptivePollOutcome.playing();
      }
      return AdaptivePollOutcome.paused(changed: changed);
    } on SpotifyQuotaExceededException catch (e) {
      _logger.e('Desktop playback polling paused: ${e.guidance}');
      _lifecycle.emitStreamError(e);
      return AdaptivePollOutcome.quotaExceeded(retryAfter: e.retryAfter);
    } on SpotifyRateLimitException catch (e) {
      _logger.e(
        'Desktop playback polling rate limited (retryAfter=${e.retryAfter}).',
      );
      return AdaptivePollOutcome.rateLimited(retryAfter: e.retryAfter);
    } on SpotifyPremiumRequiredException catch (e) {
      _emitCapabilities(Capabilities(canPlayOnDemand: false));
      _logger.e('Desktop playback polling paused: ${e.message}');
      return const AdaptivePollOutcome.stop();
    } on SpotifyAuthenticationException catch (e) {
      _emitUserStatus(_loggedOutUserStatus(e.message));
      _lifecycle.handlePermanentError(e);
      return const AdaptivePollOutcome.stop();
    } on SpotifyException catch (e) {
      _lifecycle.handleTransientError(e);
      return const AdaptivePollOutcome.stop();
    } on Exception catch (e) {
      _lifecycle.handleTransientError(
        SpotifyConnectionException(
          'Desktop playback poll failed: $e',
          code: 'errorConnection',
          cause: e,
        ),
      );
      return const AdaptivePollOutcome.stop();
    }
  }

  void _triggerPostCommandRefresh() {
    if (_lifecycle.currentState == SpotifyConnectionState.connected) {
      _poller.schedulePostCommandRefresh();
    }
  }

  Future<T> _runPlayback<T>(
    String label,
    String code,
    Future<T> Function() action, {
    bool refreshAfter = false,
  }) async {
    try {
      final result = await action();
      if (refreshAfter) {
        _triggerPostCommandRefresh();
      }
      return result;
    } on SpotifyPremiumRequiredException {
      _emitCapabilities(Capabilities(canPlayOnDemand: false));
      rethrow;
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyPlaybackException('$label failed: $e', code: code, cause: e);
    }
  }

  Future<T> _runLibrary<T>(
    String label,
    String code,
    Future<T> Function() action,
  ) async {
    try {
      return await action();
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyLibraryException('$label failed: $e', code: code, cause: e);
    }
  }

  String _requireSpotifyUri(String spotifyUri) {
    final trimmed = spotifyUri.trim();
    if (trimmed.isEmpty) {
      throw const SpotifyLibraryException(
        'Spotify URI must not be empty.',
        code: 'libraryError',
      );
    }
    return trimmed;
  }

  @override
  Future<bool> connectToSpotifyRemote({
    required String clientId,
    required String redirectUrl,
    String spotifyUri = '',
    bool asRadio = false,
    String? scope,
    String playerName = 'Spotify SDK',
    String? accessToken,
    ReconnectPolicy? reconnectPolicy,
  }) async {
    if (_lifecycle.currentState == SpotifyConnectionState.connected) {
      if (reconnectPolicy != null) {
        _lifecycle.configureReconnectPolicy(reconnectPolicy);
      }
      return true;
    }

    SpotifyAuthClient.validateCredentials(
      clientId: clientId,
      redirectUrl: redirectUrl,
    );

    final generation = _lifecycle.beginConnect(
      reconnectPolicy: reconnectPolicy,
    );

    try {
      await _authSession.prepareForConnect(
        clientId: clientId,
        redirectUrl: redirectUrl,
        scope: scope,
        accessToken: accessToken,
      );

      final profileCapabilities = await fetchDesktopProfileCapabilities(
        webApiHttpClient: _webApiHttpClient,
        rethrowAuth401: true,
      );
      if (profileCapabilities != null) {
        _emitCapabilities(profileCapabilities);
      }

      CurrentlyPlayingContextObject? initialDto;
      try {
        initialDto = await _fetchCurrentPlaybackDto();
      } on SpotifyPremiumRequiredException {
        _emitCapabilities(Capabilities(canPlayOnDemand: false));
        rethrow;
      }

      if (profileCapabilities == null) {
        _emitCapabilities(Capabilities(canPlayOnDemand: true));
      }

      if (initialDto != null) {
        final state = mapCurrentlyPlayingToPlayerState(initialDto);
        final context = mapCurrentlyPlayingToPlayerContext(initialDto);
        _emitPlayerSnapshot(state, context, forceEmit: true);
      } else {
        _clearCachedPlaybackSnapshot();
      }

      final trimmedUri = spotifyUri.trim();
      final startedInitialPlayback = trimmedUri.isNotEmpty;
      if (startedInitialPlayback) {
        await play(spotifyUri: trimmedUri, asRadio: asRadio);
      }

      _lifecycle.markConnected(generation);
      _emitUserStatus(_loggedInUserStatus('Connected to Spotify'));

      final initialDelay = startedInitialPlayback
          ? _pollingConfig.postCommandRefreshDelay
          : initialDto == null
          ? _pollingConfig.idleInterval
          : ((initialDto.isPlaying ?? false)
                ? _pollingConfig.playingInterval
                : _pollingConfig.pausedInterval);
      _poller.start(initialDelay: initialDelay);
      return true;
    } on SpotifyException catch (e) {
      if (e is SpotifyAuthenticationException) {
        _emitUserStatus(_loggedOutUserStatus(e.message));
      }
      _lifecycle.markConnectFailed(generation, e);
      rethrow;
    } on Exception catch (e) {
      final mapped = SpotifyConnectionException(
        'Failed to connect to Spotify Connect on desktop: $e',
        code: 'errorConnection',
        cause: e,
      );
      _lifecycle.markConnectFailed(generation, mapped);
      throw mapped;
    }
  }

  @override
  void configureReconnectPolicy(ReconnectPolicy policy) {
    _lifecycle.configureReconnectPolicy(policy);
  }

  @override
  void configureAuth({
    SpotifyTokenStore? tokenStore,
    SpotifyAuthClient? authClient,
  }) {
    _authSession.configureAuth(tokenStore: tokenStore, authClient: authClient);
  }

  @override
  Future<SpotifyToken> authorize({
    required String clientId,
    required String redirectUrl,
    String? scope,
    bool showDialog = false,
    bool prefersEphemeralSession = false,
  }) => _authSession.authorize(
    clientId: clientId,
    redirectUrl: redirectUrl,
    scope: scope,
    showDialog: showDialog,
    prefersEphemeralSession: prefersEphemeralSession,
  );

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) =>
      _authSession.getManagedAccessToken(forceRefresh: forceRefresh);

  @override
  Future<void> clearAuth() async {
    _lastCapabilities = null;
    await _authSession.clearAuth();
  }

  @override
  Future<String> getSwapToken({
    required String clientId,
    required String redirectUrl,
    String? scope,
    String? tokenSwapUrl,
  }) => _authSession.getSwapToken(
    clientId: clientId,
    redirectUrl: redirectUrl,
    scope: scope,
    tokenSwapUrl: tokenSwapUrl,
  );

  @override
  Future<bool> isSpotifyInstalled() async {
    if (await _availabilityChecker.isSpotifyAppInstalled()) {
      return true;
    }
    return _lifecycle.currentState == SpotifyConnectionState.connected;
  }

  @override
  Future<bool> disconnect() async {
    // Match mobile semantics: stop polling and emit disconnected without
    // wiping cached or persisted PKCE tokens.
    _poller.stop();
    _authSession.clearExternalAccessToken();
    _clearCachedPlaybackSnapshot();
    _lifecycle.markUserDisconnected();
    return true;
  }

  @override
  Future<CrossfadeState?> getCrossFadeState() async => null;

  @override
  Future<PlayerState?> getPlayerState() =>
      _runPlayback('Get player state', 'getPlayerStateError', () async {
        final dto = await _fetchCurrentPlaybackDto();
        if (dto == null) {
          _clearCachedPlaybackSnapshot();
          return null;
        }
        final state = mapCurrentlyPlayingToPlayerState(dto);
        final context = mapCurrentlyPlayingToPlayerContext(dto);
        _emitPlayerSnapshot(state, context, forceEmit: false);
        return state;
      });

  @override
  Future<void> play({required String spotifyUri, bool asRadio = false}) =>
      _runPlayback(
        'Play',
        'playError',
        () => _playerApi.startAUsersPlayback(
          body: buildDesktopStartPlaybackRequest(spotifyUri: spotifyUri),
        ),
        refreshAfter: true,
      );

  @override
  Future<void> queue({required String spotifyUri}) => _runPlayback(
    'Queue',
    'queueError',
    () => _playerApi.addToQueue(uri: spotifyUri),
  );

  @override
  Future<void> pause() => _runPlayback(
    'Pause',
    'pauseError',
    _playerApi.pauseAUsersPlayback,
    refreshAfter: true,
  );

  @override
  Future<void> resume() => _runPlayback(
    'Resume',
    'resumeError',
    _playerApi.startAUsersPlayback,
    refreshAfter: true,
  );

  @override
  Future<void> setPodcastPlaybackSpeed({
    required PodcastPlaybackSpeed podcastPlaybackSpeed,
  }) async {
    throw const SpotifyUnimplementedException(
      'setPodcastPlaybackSpeed is not supported by the Spotify Connect Web '
      'API on desktop.',
      code: 'unimplemented',
    );
  }

  @override
  Future<void> skipNext() => _runPlayback(
    'Skip next',
    'skipNextError',
    _playerApi.skipUsersPlaybackToNextTrack,
    refreshAfter: true,
  );

  @override
  Future<void> skipPrevious() => _runPlayback(
    'Skip previous',
    'skipPreviousError',
    _playerApi.skipUsersPlaybackToPreviousTrack,
    refreshAfter: true,
  );

  @override
  Future<void> skipToIndex({
    required String spotifyUri,
    required int trackIndex,
  }) => _runPlayback(
    'Skip to index',
    'skipToIndexError',
    () => _playerApi.startAUsersPlayback(
      body: buildDesktopStartPlaybackRequest(
        spotifyUri: spotifyUri,
        trackIndex: trackIndex,
      ),
    ),
    refreshAfter: true,
  );

  @override
  Future<void> seekTo({required int positionedMilliseconds}) => _runPlayback(
    'Seek',
    'seekToError',
    () => _playerApi.seekToPositionInCurrentlyPlayingTrack(
      positionMs: positionedMilliseconds < 0 ? 0 : positionedMilliseconds,
    ),
    refreshAfter: true,
  );

  @override
  Future<void> seekToRelativePosition({required int relativeMilliseconds}) =>
      _runPlayback('Seek relative', 'seekToRelativePositionError', () async {
        final currentState = await getPlayerState();
        final currentPosition = currentState?.playbackPosition ?? 0;
        final target = currentPosition + relativeMilliseconds;
        await _playerApi.seekToPositionInCurrentlyPlayingTrack(
          positionMs: target < 0 ? 0 : target,
        );
      }, refreshAfter: true);

  @override
  Future<void> switchToLocalDevice() async {
    final devices = await getAvailableDevices();
    final target = selectLocalDesktopDevice(
      devices,
      localHostname: _localHostname,
    );
    await transferPlayback(target.id!);
  }

  @override
  Future<void> toggleShuffle() => _runPlayback(
    'Toggle shuffle',
    'setShuffleError',
    () async {
      final currentState = await getPlayerState();
      final currentShuffle = currentState?.playbackOptions.isShuffling ?? false;
      await _playerApi.toggleShuffleForUsersPlayback(state: !currentShuffle);
    },
    refreshAfter: true,
  );

  @override
  Future<void> toggleRepeat() =>
      _runPlayback('Toggle repeat', 'setRepeatModeError', () async {
        final currentState = await getPlayerState();
        final currentMode =
            currentState?.playbackOptions.repeatMode ?? SpotifyRepeatMode.off;
        final nextMode = switch (currentMode) {
          SpotifyRepeatMode.off => SpotifyRepeatMode.context,
          SpotifyRepeatMode.context => SpotifyRepeatMode.track,
          SpotifyRepeatMode.track => SpotifyRepeatMode.off,
        };
        await _playerApi.setRepeatModeOnUsersPlayback(
          state: desktopRepeatModeToApiState(nextMode),
        );
      }, refreshAfter: true);

  @override
  Future<void> addToLibrary({required String spotifyUri}) async {
    final uri = _requireSpotifyUri(spotifyUri);
    await _runLibrary(
      'Add to library',
      'addToLibraryError',
      () => _libraryApi.saveLibraryItems(uris: uri),
    );
  }

  @override
  Future<void> removeFromLibrary({required String spotifyUri}) async {
    final uri = _requireSpotifyUri(spotifyUri);
    await _runLibrary(
      'Remove from library',
      'removeFromLibraryError',
      () => _libraryApi.removeLibraryItems(uris: uri),
    );
  }

  @override
  Future<Capabilities?> getCapabilities() async {
    final fromProfile = await fetchDesktopProfileCapabilities(
      webApiHttpClient: _webApiHttpClient,
      rethrowAuth401: false,
    );
    if (fromProfile != null) {
      _emitCapabilities(fromProfile);
      return fromProfile;
    }
    if (_lastCapabilities != null) {
      return _lastCapabilities;
    }
    return null;
  }

  @override
  Future<LibraryState?> getLibraryState({required String spotifyUri}) async {
    final uri = _requireSpotifyUri(spotifyUri);
    return await _runLibrary(
      'Get library state',
      'getLibraryStateError',
      () async {
        final results = await _libraryApi.checkLibraryContains(uris: uri);
        final isSaved = results.isNotEmpty && results.first;
        return LibraryState(uri, isSaved: isSaved, canSave: true);
      },
    );
  }

  @override
  Future<Uint8List?> getImage({
    required ImageUri imageUri,
    ImageDimension dimension = ImageDimension.medium,
  }) => fetchDesktopArtworkImage(
    httpClient: _httpClient,
    imageUri: imageUri,
    logger: _logger,
  );

  @override
  Future<void> setShuffle({required bool shuffle}) => _runPlayback(
    'Set shuffle',
    'setShuffleError',
    () => _playerApi.toggleShuffleForUsersPlayback(state: shuffle),
    refreshAfter: true,
  );

  @override
  Future<void> setRepeatMode({required SpotifyRepeatMode repeatMode}) =>
      _runPlayback(
        'Set repeat mode',
        'setRepeatModeError',
        () => _playerApi.setRepeatModeOnUsersPlayback(
          state: desktopRepeatModeToApiState(repeatMode),
        ),
        refreshAfter: true,
      );

  @override
  Future<List<SpotifyDevice>> getAvailableDevices() =>
      _connectApiClient.getAvailableDevices();

  @override
  Future<void> transferPlayback(String deviceId, {bool play = false}) async {
    try {
      await _connectApiClient.transferPlayback(deviceId, play: play);
      _triggerPostCommandRefresh();
    } on SpotifyPremiumRequiredException {
      _emitCapabilities(Capabilities(canPlayOnDemand: false));
      rethrow;
    }
  }

  @override
  Future<double?> getVolume() => _connectApiClient.getVolume();

  @override
  Future<void> setVolume(double volume, {String? deviceId}) async {
    try {
      await _connectApiClient.setVolume(volume, deviceId: deviceId);
    } on SpotifyPremiumRequiredException {
      _emitCapabilities(Capabilities(canPlayOnDemand: false));
      rethrow;
    }
  }

  @override
  Future<PlaybackQueue> getQueue() => _connectApiClient.getQueue();

  @override
  Future<List<ContentItem>> getRecommendedContentItems([
    SpotifyContentType contentType = SpotifyContentType.defaultType,
  ]) async {
    throw const SpotifyUnimplementedException(
      'getRecommendedContentItems is only supported on Android and iOS via '
      'native Spotify App Remote ContentApi.',
      code: 'unimplemented',
    );
  }

  @override
  Future<List<ContentItem>> getChildrenOfContentItem(
    ContentItem item, {
    int limit = 50,
    int offset = 0,
  }) async {
    throw const SpotifyUnimplementedException(
      'getChildrenOfContentItem is only supported on Android and iOS via '
      'native Spotify App Remote ContentApi.',
      code: 'unimplemented',
    );
  }

  @override
  Future<void> playContentItem(ContentItem item) async {
    throw const SpotifyUnimplementedException(
      'playContentItem is only supported on Android and iOS via native '
      'Spotify App Remote ContentApi.',
      code: 'unimplemented',
    );
  }

  @override
  Future<void> setName(String name) async {
    throw const SpotifyUnimplementedException(
      'setName is only supported on Web.',
      code: 'unimplemented',
    );
  }

  @override
  Stream<PlayerContext> get playerContextStream =>
      _playerContextController.stream;

  @override
  Stream<PlayerState> get playerStateStream => _playerStateController.stream;

  @override
  Stream<ConnectionStatus> get connectionStatusStream => _lifecycle.stream;

  @override
  Stream<Capabilities> get capabilitiesStream => _capabilitiesController.stream;

  @override
  Stream<UserStatus> get userStatusStream => _userStatusController.stream;

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _poller.dispose();
    await _lifecycle.dispose();
    await _playerStateController.close();
    await _playerContextController.close();
    await _capabilitiesController.close();
    await _userStatusController.close();
    _webApiHttpClient.close();
    _authSession.dispose();
    if (_ownsHttpClient) {
      _httpClient.close();
    }
  }
}
