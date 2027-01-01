import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:spotify_sdk_desktop/src/connect/adaptive_poller.dart';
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
  /// [availabilityChecker], [authClient], [tokenStore], [webApiHttpClient],
  /// [playerApi], [libraryApi], [connectApiClient], [timerFactory],
  /// [retryDelay], [appLifecycleStream], `localHostname`) are injectable for
  /// deterministic testing and custom desktop apps.
  new({
    SpotifyAuthClient? authClient,
    SpotifyTokenStore? tokenStore,
    SpotifyOAuthAdapter? oauthAdapter,
    DesktopBrowserLauncher? browserLauncher,
    DesktopSpotifyAvailabilityChecker? availabilityChecker,
    http.Client? httpClient,
    SpotifyWebApiHttpClient? webApiHttpClient,
    PlayerApi? playerApi,
    LibraryApi? libraryApi,
    SpotifyConnectApiClient? connectApiClient,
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
       _ownsAuthClient = authClient == null,
       _ownsWebApiHttpClient = webApiHttpClient == null,
       _logger = logger ?? Logger() {
    _oauthAdapter =
        oauthAdapter ??
        LoopbackOAuthAdapter(launchUrl: _browserLauncher.launch);
    _authClient = authClient ?? _createAuthClient(tokenStore: tokenStore);
    _tokenProvider = _DesktopTokenProvider(
      authClientGetter: () => _authClient,
      externalTokenGetter: () => _externalAccessToken,
    );
    _webApiHttpClient =
        webApiHttpClient ??
        SpotifyWebApiHttpClient(
          tokenProvider: _tokenProvider,
          options: SpotifyWebApiClientOptions(
            inner: _httpClient,
            delay: retryDelay,
          ),
        );
    _playerApi = playerApi ?? PlayerApi(_webApiHttpClient);
    _libraryApi = libraryApi ?? LibraryApi(_webApiHttpClient);
    _connectApiClient =
        connectApiClient ??
        SpotifyConnectApiClient(
          tokenProvider: _tokenProvider,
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

  static final Uri _currentUserProfileUri = Uri.https(
    'api.spotify.com',
    '/v1/me',
  );

  final DesktopBrowserLauncher _browserLauncher;
  final DesktopSpotifyAvailabilityChecker _availabilityChecker;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final bool _ownsWebApiHttpClient;
  final DesktopPollingConfig _pollingConfig;
  final String? _localHostname;
  final Logger _logger;

  late final SpotifyOAuthAdapter _oauthAdapter;
  late SpotifyAuthClient _authClient;
  bool _ownsAuthClient;
  late final SpotifyAccessTokenProvider _tokenProvider;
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

  String? _externalAccessToken;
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

  SpotifyAuthClient _createAuthClient({
    SpotifyTokenStore? tokenStore,
    String? tokenSwapUrl,
  }) => SpotifyAuthClient(
    tokenStore: tokenStore,
    oauthAdapter: _oauthAdapter,
    httpClient: _httpClient,
    tokenSwapUrl: tokenSwapUrl,
  );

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
    }
  }

  void _handleReconnected() {
    if (_disposed) {
      return;
    }
    _emitUserStatus(UserStatus(0, 'OK', 'Reconnected to Spotify'));
    _poller.start();
  }

  void _handleConnectionLost() {
    _poller.stop();
  }

  Future<void> _probeSessionForReconnect() async {
    try {
      final dto = await _playerApi.getInformationAboutTheUsersCurrentPlayback(
        additionalTypes: 'track,episode',
      );
      if (dto != null) {
        final state = mapCurrentlyPlayingToPlayerState(dto);
        final context = mapCurrentlyPlayingToPlayerContext(dto);
        _emitPlayerSnapshot(state, context, forceEmit: false);
      }
      if (_lastCapabilities == null) {
        _emitCapabilities(Capabilities(canPlayOnDemand: true));
      }
    } on SpotifyPremiumRequiredException {
      _emitCapabilities(Capabilities(canPlayOnDemand: false));
      rethrow;
    } on SpotifyAuthenticationException catch (e) {
      _emitUserStatus(UserStatus(1, 'Not Logged In', e.message));
      rethrow;
    }
  }

  Future<AdaptivePollOutcome> _pollPlaybackState() async {
    try {
      final dto = await _playerApi.getInformationAboutTheUsersCurrentPlayback(
        additionalTypes: 'track,episode',
      );
      if (_lastCapabilities == null) {
        _emitCapabilities(Capabilities(canPlayOnDemand: true));
      }
      if (dto == null) {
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
      _emitUserStatus(UserStatus(1, 'Not Logged In', e.message));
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

  Future<Capabilities?> _fetchProfileCapabilities({
    required bool rethrowAuth401,
  }) async {
    try {
      final response = await _webApiHttpClient.get(_currentUserProfileUri);
      if (response.body.trim().isEmpty) {
        return null;
      }
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return parseCapabilitiesFromProfileJson(decoded);
      }
      return null;
    } on SpotifyPremiumRequiredException {
      return Capabilities(canPlayOnDemand: false);
    } on SpotifyAuthenticationException catch (e) {
      final isScope403 = (e.code ?? '').toUpperCase() == 'HTTP_403';
      if (isScope403 || !rethrowAuth401) {
        return null;
      }
      rethrow;
    } on SpotifyException {
      if (rethrowAuth401) {
        rethrow;
      }
      return null;
    } on FormatException {
      return null;
    } on Exception {
      if (rethrowAuth401) {
        rethrow;
      }
      return null;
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
      final trimmedExternalToken = accessToken?.trim();
      if (trimmedExternalToken != null && trimmedExternalToken.isNotEmpty) {
        final isManaged = await _authClient.matchesStoredAccessToken(
          trimmedExternalToken,
        );
        _externalAccessToken = isManaged ? null : trimmedExternalToken;
      } else {
        _externalAccessToken = null;
        final hasStoredSession = await _tryReuseStoredSession();
        if (!hasStoredSession) {
          await authorize(
            clientId: clientId,
            redirectUrl: redirectUrl,
            scope: scope,
          );
        }
      }

      final profileCapabilities = await _fetchProfileCapabilities(
        rethrowAuth401: true,
      );
      if (profileCapabilities != null) {
        _emitCapabilities(profileCapabilities);
      }

      CurrentlyPlayingContextObject? initialDto;
      try {
        initialDto = await _playerApi
            .getInformationAboutTheUsersCurrentPlayback(
              additionalTypes: 'track,episode',
            );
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
      }

      if (spotifyUri.trim().isNotEmpty) {
        await play(spotifyUri: spotifyUri.trim(), asRadio: asRadio);
      }

      _lifecycle.markConnected(generation);
      _emitUserStatus(UserStatus(0, 'OK', 'Connected to Spotify'));

      final initialDelay = initialDto == null
          ? _pollingConfig.idleInterval
          : ((initialDto.isPlaying ?? false)
                ? _pollingConfig.playingInterval
                : _pollingConfig.pausedInterval);
      _poller.start(initialDelay: initialDelay);
      return true;
    } on SpotifyException catch (e) {
      if (e is SpotifyAuthenticationException) {
        _emitUserStatus(UserStatus(1, 'Not Logged In', e.message));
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

  Future<bool> _tryReuseStoredSession() async {
    final stored = await _authClient.loadToken();
    if (stored == null || stored.accessToken.isEmpty) {
      return false;
    }
    try {
      await _authClient.getValidAccessToken();
      return true;
    } on SpotifyAuthenticationException {
      return false;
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
    _externalAccessToken = null;
    if (_ownsAuthClient) {
      _authClient.close();
    }
    if (authClient != null) {
      _authClient = authClient;
      _ownsAuthClient = false;
    } else {
      _authClient = _createAuthClient(tokenStore: tokenStore);
      _ownsAuthClient = true;
    }
  }

  @override
  Future<SpotifyToken> authorize({
    required String clientId,
    required String redirectUrl,
    String? scope,
    bool showDialog = false,
    bool prefersEphemeralSession = false,
  }) async {
    _externalAccessToken = null;
    final token = await _authClient.authorize(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scopes: scope ?? defaultScopes,
      showDialog: showDialog,
      prefersEphemeralSession: prefersEphemeralSession,
      adapter: _oauthAdapter,
    );
    _emitUserStatus(UserStatus(0, 'OK', 'User authenticated with Spotify'));
    return token;
  }

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) =>
      _authClient.getValidAccessToken(forceRefresh: forceRefresh);

  @override
  Future<void> clearAuth() async {
    _externalAccessToken = null;
    _lastCapabilities = null;
    await _authClient.clearToken();
    _emitUserStatus(
      UserStatus(1, 'Not Logged In', 'Cleared Spotify authentication session'),
    );
  }

  @override
  Future<String> getSwapToken({
    required String clientId,
    required String redirectUrl,
    String? scope,
    String? tokenSwapUrl,
  }) async {
    final trimmedSwapUrl = tokenSwapUrl?.trim();
    if (trimmedSwapUrl != null && trimmedSwapUrl.isNotEmpty) {
      final previousSwapUrl = _authClient.tokenSwapUrl;
      _authClient.tokenSwapUrl = trimmedSwapUrl;
      try {
        final token = await authorize(
          clientId: clientId,
          redirectUrl: redirectUrl,
          scope: scope,
        );
        return token.accessToken;
      } finally {
        _authClient.tokenSwapUrl = previousSwapUrl;
      }
    }

    final token = await authorize(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scope: scope,
    );
    return token.accessToken;
  }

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
    _externalAccessToken = null;
    _lastPlayerState = null;
    _lastPlayerContext = null;
    _lifecycle.markUserDisconnected();
    return true;
  }

  @override
  Future<CrossfadeState?> getCrossFadeState() async => null;

  @override
  Future<PlayerState?> getPlayerState() =>
      _runPlayback('Get player state', 'getPlayerStateError', () async {
        final dto = await _playerApi.getInformationAboutTheUsersCurrentPlayback(
          additionalTypes: 'track,episode',
        );
        if (dto == null) {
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
        final currentState = _lastPlayerState ?? await getPlayerState();
        final currentPosition = currentState?.playbackPosition ?? 0;
        final target = currentPosition + relativeMilliseconds;
        await _playerApi.seekToPositionInCurrentlyPlayingTrack(
          positionMs: target < 0 ? 0 : target,
        );
      }, refreshAfter: true);

  @override
  Future<void> switchToLocalDevice() async {
    final devices = await getAvailableDevices();
    final hostname = (_localHostname ?? _safeLocalHostname()).toLowerCase();

    SpotifyDevice? computerMatch;
    SpotifyDevice? hostnameComputerMatch;
    for (final device in devices) {
      final id = device.id?.trim() ?? '';
      if (id.isEmpty) {
        continue;
      }
      if (device.type.toLowerCase() == 'computer') {
        computerMatch ??= device;
        if (hostname.isNotEmpty &&
            device.name.toLowerCase().contains(hostname)) {
          hostnameComputerMatch = device;
          break;
        }
      }
    }

    final target = hostnameComputerMatch ?? computerMatch;
    if (target == null || target.id == null) {
      throw const SpotifyConnectionException(
        'No local computer Spotify Connect device found. Open Spotify on this '
        'desktop or call transferPlayback() with getAvailableDevices().',
        code: 'switchToLocalDeviceError',
      );
    }

    await transferPlayback(target.id!);
  }

  static String _safeLocalHostname() {
    try {
      return Platform.localHostname;
    } on Object {
      return '';
    }
  }

  @override
  Future<void> toggleShuffle() => _runPlayback(
    'Toggle shuffle',
    'setShuffleError',
    () async {
      final currentState = _lastPlayerState ?? await getPlayerState();
      final currentShuffle = currentState?.playbackOptions.isShuffling ?? false;
      await _playerApi.toggleShuffleForUsersPlayback(state: !currentShuffle);
    },
    refreshAfter: true,
  );

  @override
  Future<void> toggleRepeat() =>
      _runPlayback('Toggle repeat', 'setRepeatModeError', () async {
        final currentState = _lastPlayerState ?? await getPlayerState();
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
    final fromProfile = await _fetchProfileCapabilities(rethrowAuth401: false);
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
    if (_ownsWebApiHttpClient) {
      _webApiHttpClient.close();
    }
    if (_ownsAuthClient) {
      _authClient.close();
    }
    if (_ownsHttpClient) {
      _httpClient.close();
    }
  }
}

class _DesktopTokenProvider implements SpotifyAccessTokenProvider {
  const new({
    required this._authClientGetter,
    required this._externalTokenGetter,
  });

  final SpotifyAuthClient Function() _authClientGetter;
  final String? Function() _externalTokenGetter;

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async {
    final externalToken = _externalAccessTokenOrNull();
    if (externalToken != null) {
      if (forceRefresh) {
        throw const SpotifyAuthenticationException(
          'External Spotify access token cannot be refreshed automatically. '
          'Provide a fresh accessToken or authenticate via authorize().',
          code: 'token_refresh_failed',
        );
      }
      return externalToken;
    }
    return await _authClientGetter().getValidAccessToken(
      forceRefresh: forceRefresh,
    );
  }

  String? _externalAccessTokenOrNull() {
    final token = _externalTokenGetter()?.trim();
    return (token != null && token.isNotEmpty) ? token : null;
  }
}
