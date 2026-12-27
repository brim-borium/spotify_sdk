/// The Web platform implementation of `spotify_sdk`.
library;

import 'dart:async';
import 'dart:core';
import 'dart:typed_data';

import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:http/http.dart' as http;
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart'
    hide PlayerOptions;
import 'package:spotify_sdk_web/src/api/spotify_web_api_client.dart';
import 'package:spotify_sdk_web/src/api/spotify_web_api_helpers.dart';
import 'package:spotify_sdk_web/src/auth/browser_window_adapter.dart';
import 'package:spotify_sdk_web/src/player/web_playback_session.dart';
import 'package:spotify_sdk_web_api/library.dart';
import 'package:spotify_sdk_web_api/player.dart';

export 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
export 'package:spotify_sdk_platform_interface/enums/image_dimension_enum.dart';
export 'package:spotify_sdk_platform_interface/enums/repeat_mode_enum.dart';
export 'package:spotify_sdk_web/src/api/spotify_web_api_client.dart';
export 'package:spotify_sdk_web/src/auth/browser_window_adapter.dart';
export 'package:spotify_sdk_web/src/interop/web_playback_sdk.dart';
export 'package:spotify_sdk_web/src/player/web_playback_session.dart'
    show
        BrowserWebPlaybackSdkAdapter,
        WebPlaybackPlayerEvents,
        WebPlaybackPlayerHandle,
        WebPlaybackSdkAdapter;

///
/// [SpotifySdkPlugin] is the web implementation of the Spotify SDK plugin.
///
class SpotifySdkPlugin extends SpotifySdkPlatform {
  /// Creates a [SpotifySdkPlugin] wired to the five broadcast event stream
  /// controllers and optional dependency overrides for authentication,
  /// Web Playback SDK interop, and Spotify Web API transport.
  ///
  /// Supply [playerApi], [libraryApi], or [webApiHttpClient] to customize
  /// Spotify Web API calls (for example in unit tests).
  ///
  /// The [webApiClient] parameter is deprecated and will be removed in
  /// `v6.0.0`; inject [playerApi], [libraryApi], or [webApiHttpClient]
  /// instead.
  new(
    this.playerContextEventController,
    this.playerStateEventController,
    this.playerCapabilitiesEventController,
    this.userStateEventController,
    this.connectionStatusEventController, {
    SpotifyAuthClient? authClient,
    SpotifyTokenStore? tokenStore,
    SpotifyOAuthAdapter? oauthAdapter,
    WebPlaybackSdkAdapter? playbackSdkAdapter,
    Duration playerConnectTimeout = const Duration(seconds: 10),
    // Deprecation introduced for the v5.1.0 minor release (tracked for v6.0.0
    // removal in #328) while workspace version is still at 5.0.0-rc.0.
    // ignore: remove_deprecations_in_breaking_versions
    @Deprecated(
      'Inject playerApi, libraryApi, or webApiHttpClient instead. '
      'Will be removed in v6.0.0.',
    )
    SpotifyWebApiClient? webApiClient,
    SpotifyConnectApiClient? connectApiClient,
    SpotifyWebApiHttpClient? webApiHttpClient,
    PlayerApi? playerApi,
    LibraryApi? libraryApi,
    Future<void> Function(Duration duration)? retryDelay,
    http.Client? httpClient,
    Logger? logger,
  }) : _oauthAdapter = oauthAdapter ?? BrowserWindowAdapter(),
       _httpClient = httpClient ?? http.Client(),
       _ownsHttpClient = httpClient == null,
       _logger = logger ?? Logger(),
       _ownsAuthClient = authClient == null,
       _ownsWebApiHttpClient = webApiHttpClient == null,
       _legacyWebApiClient = webApiClient {
    _authClient = authClient ?? _createAuthClient(tokenStore: tokenStore);
    _tokenProvider = _WebTokenProvider(
      authClientGetter: _syncAndGetAuthClient,
      externalTokenGetter: () => _externalAccessToken,
    );
    _webApiHttpClient =
        webApiHttpClient ??
        SpotifyWebApiHttpClient(
          tokenProvider: _tokenProvider,
          inner: _httpClient,
          errorDomainResolver: resolveWebErrorDomain,
          delay: retryDelay,
        );
    _playerApi =
        playerApi ??
        PlayerApi(
          _webApiHttpClient,
          baseUrl: SpotifyWebApiHttpClient.defaultBaseUri,
        );
    _libraryApi =
        libraryApi ??
        LibraryApi(
          _webApiHttpClient,
          baseUrl: SpotifyWebApiHttpClient.defaultBaseUri,
        );
    _connectApiClient =
        connectApiClient ??
        SpotifyConnectApiClient(
          tokenProvider: _tokenProvider,
          webApiHttpClient: _webApiHttpClient,
          playerApi: _playerApi,
        );
    _playbackSession = WebPlaybackSession(
      tokenProvider: _tokenProvider,
      controllers: WebPlaybackEventControllers(
        playerContext: playerContextEventController,
        playerState: playerStateEventController,
        capabilities: playerCapabilitiesEventController,
        userStatus: userStateEventController,
        connectionStatus: connectionStatusEventController,
      ),
      sdkAdapter: playbackSdkAdapter,
      logger: _logger,
      connectTimeout: playerConnectTimeout,
    );
  }

  final SpotifyOAuthAdapter _oauthAdapter;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final Logger _logger;
  late SpotifyAuthClient _authClient;
  bool _ownsAuthClient;
  final bool _ownsWebApiHttpClient;
  // Optional legacy client retained for SemVer compatibility when explicitly
  // injected by callers until v6.0.0.
  // ignore: deprecated_member_use_from_same_package
  final SpotifyWebApiClient? _legacyWebApiClient;
  late final SpotifyAccessTokenProvider _tokenProvider;
  late final SpotifyWebApiHttpClient _webApiHttpClient;
  late final PlayerApi _playerApi;
  late final LibraryApi _libraryApi;
  late final SpotifyConnectApiClient _connectApiClient;
  late final WebPlaybackSession _playbackSession;
  String? _externalAccessToken;

  /// Tears down any active Web Playback player and closes any internal HTTP,
  /// Web API, or auth clients owned by this plugin instance.
  void close() {
    _playbackSession.dispose();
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

  SpotifyAuthClient _createAuthClient({SpotifyTokenStore? tokenStore}) =>
      SpotifyAuthClient(
        tokenStore: tokenStore ?? const BrowserSpotifyTokenStore(),
        oauthAdapter: _oauthAdapter,
        httpClient: _httpClient,
        tokenSwapUrl: tokenSwapURL,
        tokenRefreshUrl: tokenRefreshURL,
      );

  SpotifyAuthClient _syncAndGetAuthClient() {
    if (_ownsAuthClient) {
      _authClient
        ..tokenSwapUrl = tokenSwapURL
        ..tokenRefreshUrl = tokenRefreshURL;
    }
    return _authClient;
  }

  String _requireConnectedDeviceId() =>
      requireConnectedDeviceId(_playbackSession.deviceId);

  /// Returns the local browser device ID when local playback is active, or
  /// `null` when playback is on a remote Spotify Connect device so REST
  /// commands target the active remote device instead of the inactive browser.
  String? _targetDeviceIdForControl() => _playbackSession.isLocalPlaybackActive
      ? _requireConnectedDeviceId()
      : null;

  /// authentication token error id
  static const String errorAuthenticationTokenError =
      'authenticationTokenError';

  /// player context event stream controller
  final StreamController<PlayerContext> playerContextEventController;

  /// player state event stream controller
  final StreamController<PlayerState> playerStateEventController;

  /// player capabilities event stream controller
  final StreamController<Capabilities> playerCapabilitiesEventController;

  /// user state event stream controller
  final StreamController<UserStatus> userStateEventController;

  /// connection status event stream controller
  final StreamController<ConnectionStatus> connectionStatusEventController;

  /// Default scopes that are required for Web SDK to work
  static const String defaultScopes = SpotifyAuthClient.defaultScopes;

  /// The URL for the token swap service.
  static String? tokenSwapURL;

  /// The URL for the token refresh service.
  static String? tokenRefreshURL;

  /// Registers the web implementation of [SpotifySdkPlatform].
  static void registerWith(Registrar registrar) {
    BrowserWindowAdapter.handlePopupCallback();

    // typed event stream controllers
    final playerContextEventController =
        StreamController<PlayerContext>.broadcast();
    final playerStateEventController =
        StreamController<PlayerState>.broadcast();
    final playerCapabilitiesEventController =
        StreamController<Capabilities>.broadcast();
    final userStatusEventController = StreamController<UserStatus>.broadcast();
    final connectionStatusEventController =
        StreamController<ConnectionStatus>.broadcast();

    final instance = SpotifySdkPlugin(
      playerContextEventController,
      playerStateEventController,
      playerCapabilitiesEventController,
      userStatusEventController,
      connectionStatusEventController,
    );

    SpotifySdkPlatform.instance = instance;
  }

  Future<T> _guard<T>(String method, Future<T> Function() action) async {
    try {
      return await action();
    } on SpotifyException catch (e) {
      _logger.e('$method failed with: ${e.message} (code: ${e.code})');
      rethrow;
    } on Exception catch (e) {
      final mapped = SpotifyPlatformExceptionMapper.fromException(e);
      _logger.e(
        '$method failed with: ${mapped.message} (code: ${mapped.code})',
      );
      throw mapped;
    }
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
  }) => _guard('connectToSpotifyRemote', () async {
    if (_playbackSession.hasActivePlayer) {
      return true;
    }
    _logger.i('Connecting to Spotify...');
    final scopes = scope ?? defaultScopes;

    SpotifyAuthClient.validateCredentials(
      clientId: clientId,
      redirectUrl: redirectUrl,
    );

    _playbackSession.emitConnecting();

    try {
      final trimmedExternalToken = accessToken?.trim();
      if (trimmedExternalToken == null || trimmedExternalToken.isEmpty) {
        _externalAccessToken = null;
        await _syncAndGetAuthClient().authorize(
          clientId: clientId,
          redirectUrl: redirectUrl,
          scopes: scopes,
          adapter: _oauthAdapter,
        );
      } else {
        final isManagedSession = await _syncAndGetAuthClient()
            .matchesStoredAccessToken(trimmedExternalToken);
        _externalAccessToken = isManagedSession ? null : trimmedExternalToken;
      }

      return await _playbackSession.connect(playerName: playerName);
    } on Exception catch (e) {
      final mapped = SpotifyPlatformExceptionMapper.fromException(e);
      _playbackSession.disconnect(
        errorCode: mapped.code ?? 'errorConnection',
        errorDetails: mapped.message,
        logError: false,
      );
      rethrow;
    }
  });

  @override
  void configureReconnectPolicy(ReconnectPolicy policy) {
    // Web Playback SDK handles browser socket recovery internally.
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

  Future<SpotifyToken> _authorizeInternal({
    required String clientId,
    required String redirectUrl,
    String? scope,
    bool showDialog = false,
  }) async {
    _externalAccessToken = null;
    final token = await _syncAndGetAuthClient().authorize(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scopes: scope ?? defaultScopes,
      showDialog: showDialog,
      adapter: _oauthAdapter,
    );
    _playbackSession.emitAuthorized();
    return token;
  }

  @override
  Future<SpotifyToken> authorize({
    required String clientId,
    required String redirectUrl,
    String? scope,
    bool showDialog = false,
    bool prefersEphemeralSession = false,
  }) => _guard(
    'authorize',
    () => _authorizeInternal(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scope: scope,
      showDialog: showDialog,
    ),
  );

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) => _guard(
    'getValidAccessToken',
    () =>
        _syncAndGetAuthClient().getValidAccessToken(forceRefresh: forceRefresh),
  );

  @override
  Future<void> clearAuth() => _guard('clearAuth', () async {
    _externalAccessToken = null;
    await _syncAndGetAuthClient().clearToken();
  });

  @override
  Future<String> getSwapToken({
    required String clientId,
    required String redirectUrl,
    String? scope,
    String? tokenSwapUrl,
  }) => _guard('getSwapToken', () async {
    final token = await _authorizeInternal(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scope: scope,
    );
    return token.accessToken;
  });

  @override
  Future<bool> isSpotifyInstalled() =>
      _guard('isSpotifyInstalled', () async => _playbackSession.isSdkLoaded);

  @override
  Future<bool> disconnect() => _guard('disconnect', () async {
    _logger.i('Disconnecting from Spotify...');
    _externalAccessToken = null;
    await _syncAndGetAuthClient().clearToken();
    _playbackSession.disconnect();
    return true;
  });

  @override
  Future<CrossfadeState?> getCrossFadeState() =>
      _guard('getCrossFadeState', () async => null);

  @override
  Future<PlayerState?> getPlayerState() =>
      _guard('getPlayerState', () async => _playbackSession.lastPlayerState);

  @override
  Future<void> play({required String spotifyUri, bool asRadio = false}) =>
      _guard('play', () async {
        final legacy = _legacyWebApiClient;
        if (legacy != null) {
          await legacy.play(
            uri: spotifyUri,
            deviceId: _playbackSession.deviceId,
          );
        } else {
          final deviceId = _requireConnectedDeviceId();
          final body = buildStartPlaybackRequest(spotifyUri: spotifyUri);
          await runWebPlayback(
            'Play',
            'playError',
            () =>
                _playerApi.startAUsersPlayback(deviceId: deviceId, body: body),
          );
        }
        _playbackSession.markLocalPlaybackActive();
      });

  @override
  Future<void> queue({required String spotifyUri}) => _guard('queue', () async {
    final legacy = _legacyWebApiClient;
    if (legacy != null) {
      await legacy.queue(uri: spotifyUri, deviceId: _playbackSession.deviceId);
      return;
    }
    final deviceId = _targetDeviceIdForControl();
    await runWebPlayback(
      'Queue',
      'queueError',
      () => _playerApi.addToQueue(uri: spotifyUri, deviceId: deviceId),
    );
  });

  @override
  Future<void> pause() => _guard(
    'pause',
    () => _playbackSession.pause(
      pauseRemote: () async {
        final legacy = _legacyWebApiClient;
        if (legacy != null) {
          await legacy.pause(deviceId: _playbackSession.deviceId);
          return;
        }
        await runWebPlayback(
          'Pause',
          'pauseError',
          _playerApi.pauseAUsersPlayback,
        );
      },
    ),
  );

  @override
  Future<void> resume() => _guard(
    'resume',
    () => _playbackSession.resume(
      resumeRemote: () async {
        final legacy = _legacyWebApiClient;
        if (legacy != null) {
          await legacy.resume(deviceId: _playbackSession.deviceId);
          return;
        }
        await runWebPlayback(
          'Resume',
          'resumeError',
          _playerApi.startAUsersPlayback,
        );
      },
    ),
  );

  Future<void> _seekToInternal({required int positionedMilliseconds}) =>
      _playbackSession.seek(
        positionedMilliseconds,
        seekRemote: () async {
          final legacy = _legacyWebApiClient;
          if (legacy != null) {
            await legacy.seekTo(
              positionedMilliseconds: positionedMilliseconds,
              deviceId: _playbackSession.deviceId,
            );
            return;
          }
          await runWebPlayback(
            'Seek',
            'seekToError',
            () => _playerApi.seekToPositionInCurrentlyPlayingTrack(
              positionMs: positionedMilliseconds,
            ),
          );
        },
      );

  @override
  Future<void> seekTo({required int positionedMilliseconds}) => _guard(
    'seekTo',
    () => _seekToInternal(positionedMilliseconds: positionedMilliseconds),
  );

  @override
  Future<void> seekToRelativePosition({required int relativeMilliseconds}) =>
      _guard('seekToRelativePosition', () async {
        final currentPosition =
            _playbackSession.lastPlayerState?.playbackPosition ?? 0;
        final targetPosition = (currentPosition + relativeMilliseconds)
            .clamp(0, double.infinity)
            .toInt();
        await _seekToInternal(positionedMilliseconds: targetPosition);
      });

  @override
  Future<void> setPodcastPlaybackSpeed({
    required PodcastPlaybackSpeed podcastPlaybackSpeed,
  }) => _guard('setPodcastPlaybackSpeed', () async {});

  @override
  Future<void> skipNext() => _guard(
    'skipNext',
    () => _playbackSession.skipNext(
      skipNextRemote: () async {
        final legacy = _legacyWebApiClient;
        if (legacy != null) {
          await legacy.skipNext(deviceId: _playbackSession.deviceId);
          return;
        }
        await runWebPlayback(
          'Skip next',
          'skipNextError',
          _playerApi.skipUsersPlaybackToNextTrack,
        );
      },
    ),
  );

  @override
  Future<void> skipPrevious() => _guard(
    'skipPrevious',
    () => _playbackSession.skipPrevious(
      skipPreviousRemote: () async {
        final legacy = _legacyWebApiClient;
        if (legacy != null) {
          await legacy.skipPrevious(deviceId: _playbackSession.deviceId);
          return;
        }
        await runWebPlayback(
          'Skip previous',
          'skipPreviousError',
          _playerApi.skipUsersPlaybackToPreviousTrack,
        );
      },
    ),
  );

  @override
  Future<void> skipToIndex({
    required String spotifyUri,
    required int trackIndex,
  }) => _guard('skipToIndex', () async {
    final legacy = _legacyWebApiClient;
    if (legacy != null) {
      await legacy.skipToIndex(
        spotifyUri: spotifyUri,
        trackIndex: trackIndex,
        deviceId: _playbackSession.deviceId,
      );
    } else {
      final deviceId = _requireConnectedDeviceId();
      final body = buildStartPlaybackRequest(
        spotifyUri: spotifyUri,
        trackIndex: trackIndex,
      );
      await runWebPlayback(
        'Skip to index',
        'skipToIndexError',
        () => _playerApi.startAUsersPlayback(deviceId: deviceId, body: body),
      );
    }
    _playbackSession.markLocalPlaybackActive();
  });

  @override
  Future<void> toggleShuffle() => _guard('toggleShuffle', () async {
    final currentShuffle =
        _playbackSession.lastPlayerState?.playbackOptions.isShuffling ?? false;
    await _setShuffleInternal(shuffle: !currentShuffle);
  });

  @override
  Future<void> toggleRepeat() => _guard('toggleRepeat', () async {
    final currentMode =
        _playbackSession.lastPlayerState?.playbackOptions.repeatMode ??
        SpotifyRepeatMode.off;
    final nextMode = currentMode == SpotifyRepeatMode.off
        ? SpotifyRepeatMode.context
        : (currentMode == SpotifyRepeatMode.context
              ? SpotifyRepeatMode.track
              : SpotifyRepeatMode.off);
    await _setRepeatModeInternal(repeatMode: nextMode);
  });

  @override
  Future<void> addToLibrary({required String spotifyUri}) =>
      _guard('addToLibrary', () async {
        final legacy = _legacyWebApiClient;
        if (legacy != null) {
          await legacy.addToLibrary(spotifyUri: spotifyUri);
          return;
        }
        final uri = requireSpotifyUri(spotifyUri);
        await runWebLibrary(
          'Add to library',
          'addToLibraryError',
          () => _libraryApi.saveLibraryItems(uris: uri),
        );
      });

  @override
  Future<void> removeFromLibrary({required String spotifyUri}) =>
      _guard('removeFromLibrary', () async {
        final legacy = _legacyWebApiClient;
        if (legacy != null) {
          await legacy.removeFromLibrary(spotifyUri: spotifyUri);
          return;
        }
        final uri = requireSpotifyUri(spotifyUri);
        await runWebLibrary(
          'Remove from library',
          'removeFromLibraryError',
          () => _libraryApi.removeLibraryItems(uris: uri),
        );
      });

  @override
  Future<Capabilities?> getCapabilities() =>
      _guard('getCapabilities', () async => _playbackSession.capabilities);

  @override
  Future<LibraryState?> getLibraryState({required String spotifyUri}) =>
      _guard('getLibraryState', () async {
        final legacy = _legacyWebApiClient;
        if (legacy != null) {
          return await legacy.getLibraryState(spotifyUri: spotifyUri);
        }
        return await fetchWebLibraryState(
          libraryApi: _libraryApi,
          spotifyUri: spotifyUri,
        );
      });

  @override
  Future<void> switchToLocalDevice() => _guard('switchToLocalDevice', () async {
    final legacy = _legacyWebApiClient;
    if (legacy != null) {
      await legacy.switchToLocalDevice(deviceId: _playbackSession.deviceId);
    } else {
      final deviceId = _requireConnectedDeviceId();
      await runWebConnection(
        'Switch to local device',
        'errorConnection',
        () => _playerApi.transferAUsersPlayback(
          body: TransferAUsersPlaybackRequest(deviceIds: <String>[deviceId]),
        ),
      );
    }
    _playbackSession.markLocalPlaybackActive();
  });

  @override
  Future<Uint8List?> getImage({
    required ImageUri imageUri,
    ImageDimension dimension = ImageDimension.medium,
  }) => _guard('getImage', () async {
    final legacy = _legacyWebApiClient;
    if (legacy != null) {
      return await legacy.getImage(imageUri: imageUri, dimension: dimension);
    }
    return await fetchSpotifyArtworkImage(
      httpClient: _httpClient,
      imageUri: imageUri,
      logger: _logger,
    );
  });

  Future<void> _setShuffleInternal({required bool shuffle}) async {
    final legacy = _legacyWebApiClient;
    if (legacy != null) {
      await legacy.setShuffle(
        shuffleEnabled: shuffle,
        deviceId: _playbackSession.deviceId,
      );
      return;
    }
    final deviceId = _targetDeviceIdForControl();
    await runWebPlayback(
      'Set shuffle',
      'setShuffleError',
      () => _playerApi.toggleShuffleForUsersPlayback(
        state: shuffle,
        deviceId: deviceId,
      ),
    );
  }

  @override
  Future<void> setShuffle({required bool shuffle}) =>
      _guard('setShuffle', () => _setShuffleInternal(shuffle: shuffle));

  Future<void> _setRepeatModeInternal({
    required SpotifyRepeatMode repeatMode,
  }) async {
    final legacy = _legacyWebApiClient;
    if (legacy != null) {
      await legacy.setRepeatMode(
        repeatMode: repeatMode,
        deviceId: _playbackSession.deviceId,
      );
      return;
    }
    final deviceId = _targetDeviceIdForControl();
    await runWebPlayback(
      'Set repeat mode',
      'setRepeatModeError',
      () => _playerApi.setRepeatModeOnUsersPlayback(
        state: repeatModeToApiState(repeatMode),
        deviceId: deviceId,
      ),
    );
  }

  @override
  Future<void> setRepeatMode({required SpotifyRepeatMode repeatMode}) => _guard(
    'setRepeatMode',
    () => _setRepeatModeInternal(repeatMode: repeatMode),
  );

  @override
  Future<List<SpotifyDevice>> getAvailableDevices() =>
      _guard('getAvailableDevices', _connectApiClient.getAvailableDevices);

  @override
  Future<void> transferPlayback(String deviceId, {bool play = false}) =>
      _guard('transferPlayback', () async {
        await _connectApiClient.transferPlayback(deviceId, play: play);
        _playbackSession.updateActiveDevice(deviceId);
      });

  @override
  Future<double?> getVolume() => _guard(
    'getVolume',
    () => _playbackSession.resolveVolume(
      getRemoteVolume: _connectApiClient.getVolume,
    ),
  );

  @override
  Future<void> setVolume(double volume, {String? deviceId}) =>
      _guard('setVolume', () async {
        SpotifyConnectApiClient.validateVolume(volume);
        await _playbackSession.applyVolume(
          volume,
          deviceId: deviceId,
          setRemoteVolume: _connectApiClient.setVolume,
        );
      });

  @override
  Future<PlaybackQueue> getQueue() =>
      _guard('getQueue', _connectApiClient.getQueue);

  @override
  Future<List<ContentItem>> getRecommendedContentItems([
    SpotifyContentType contentType = SpotifyContentType.defaultType,
  ]) => _guard('getRecommendedContentItems', () async {
    throw const SpotifyUnimplementedException(
      'getRecommendedContentItems is only supported on Android and iOS via '
      'native Spotify App Remote ContentApi.',
      code: 'unimplemented',
    );
  });

  @override
  Future<List<ContentItem>> getChildrenOfContentItem(
    ContentItem item, {
    int limit = 50,
    int offset = 0,
  }) => _guard('getChildrenOfContentItem', () async {
    throw const SpotifyUnimplementedException(
      'getChildrenOfContentItem is only supported on Android and iOS via '
      'native Spotify App Remote ContentApi.',
      code: 'unimplemented',
    );
  });

  @override
  Future<void> playContentItem(ContentItem item) =>
      _guard('playContentItem', () async {
        throw const SpotifyUnimplementedException(
          'playContentItem is only supported on Android and iOS via '
          'native Spotify App Remote ContentApi.',
          code: 'unimplemented',
        );
      });

  @override
  Future<void> setName(String name) =>
      _guard('setName', () => _playbackSession.setName(name));

  @override
  Stream<PlayerContext> subscribePlayerContext() =>
      playerContextEventController.stream;

  @override
  Stream<PlayerState> subscribePlayerState() =>
      playerStateEventController.stream;

  @override
  Stream<ConnectionStatus> subscribeConnectionStatus() =>
      connectionStatusEventController.stream;

  @override
  Stream<Capabilities> subscribeCapabilities() =>
      playerCapabilitiesEventController.stream;

  @override
  Stream<UserStatus> subscribeUserStatus() => userStateEventController.stream;
}

class _WebTokenProvider implements SpotifyAccessTokenProvider {
  const new({
    required this._authClientGetter,
    required this._externalTokenGetter,
  });

  final SpotifyAuthClient Function() _authClientGetter;
  final String? Function() _externalTokenGetter;

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async {
    final externalToken = _externalTokenGetter();
    if (externalToken != null && externalToken.isNotEmpty) {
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
}
