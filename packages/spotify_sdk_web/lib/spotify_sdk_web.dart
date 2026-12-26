/// The Web platform implementation of `spotify_sdk`.
library;

import 'dart:async';
import 'dart:core';

import 'package:flutter/foundation.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:http/http.dart' as http;
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart'
    hide PlayerOptions;
import 'package:spotify_sdk_web/src/api/spotify_web_api_client.dart';
import 'package:spotify_sdk_web/src/auth/oauth_window_adapter.dart';
import 'package:spotify_sdk_web/src/auth/spotify_auth_session.dart';
import 'package:spotify_sdk_web/src/loader/web_sdk_loader.dart';
import 'package:spotify_sdk_web/src/player/web_player_dispatcher.dart';
import 'package:spotify_sdk_web/src/player/web_player_manager.dart';

export 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
export 'package:spotify_sdk_platform_interface/enums/image_dimension_enum.dart';
export 'package:spotify_sdk_platform_interface/enums/repeat_mode_enum.dart';
export 'package:spotify_sdk_platform_interface/extensions/image_dimension_extension.dart';
export 'package:spotify_sdk_web/src/api/spotify_web_api_client.dart';
export 'package:spotify_sdk_web/src/auth/auth_session_storage.dart';
export 'package:spotify_sdk_web/src/auth/oauth_window_adapter.dart';
export 'package:spotify_sdk_web/src/auth/spotify_auth_session.dart';
export 'package:spotify_sdk_web/src/interop/web_playback_sdk.dart';
export 'package:spotify_sdk_web/src/loader/web_sdk_loader.dart';
export 'package:spotify_sdk_web/src/player/web_player_dispatcher.dart';
export 'package:spotify_sdk_web/src/player/web_player_manager.dart';

///
/// [SpotifySdkPlugin] is the web implementation of the Spotify SDK plugin.
///
class SpotifySdkPlugin extends SpotifySdkPlatform {
  /// constructor
  new(
    this.playerContextEventController,
    this.playerStateEventController,
    this.playerCapabilitiesEventController,
    this.userStateEventController,
    this.connectionStatusEventController, {
    SpotifyAuthSession? authSession,
    WebPlayerDispatcher? playerDispatcher,
    SpotifyWebApiClient? webApiClient,
    SpotifyConnectApiClient? connectApiClient,
    http.Client? httpClient,
    WebSdkLoader? sdkLoader,
    WebPlayerManager? playerManager,
    Logger? logger,
  }) : _authSession = authSession ?? SpotifyAuthSession(),
       _sdkLoader = sdkLoader ?? WebSdkLoader(),
       _logger = logger ?? Logger() {
    _tokenProvider = _WebTokenProvider(
      authSession: _authSession,
      externalTokenGetter: () => _externalAccessToken,
    );
    _connectApiClient =
        connectApiClient ??
        SpotifyConnectApiClient(
          tokenProvider: _tokenProvider,
          httpClient: httpClient,
        );
    _webApiClient =
        webApiClient ??
        SpotifyWebApiClient(
          authSession: _tokenProvider,
          connectApiClient: _connectApiClient,
        );
    _playerDispatcher =
        playerDispatcher ??
        WebPlayerDispatcher(
          playerContextEventController: playerContextEventController,
          playerStateEventController: playerStateEventController,
          connectionStatusEventController: connectionStatusEventController,
          onSpotifyConnected: _onSpotifyConnected,
          onSpotifyDisconnected: _onSpotifyDisconnected,
          onPlaybackActiveChanged: (isActive) =>
              _playerManager.isLocalPlaybackActive = isActive,
        );
    _playerManager =
        playerManager ??
        WebPlayerManager(
          authSession: _tokenProvider,
          playerDispatcher: _playerDispatcher,
        );
  }

  final SpotifyAuthSession _authSession;
  final WebSdkLoader _sdkLoader;
  final Logger _logger;
  late final SpotifyAccessTokenProvider _tokenProvider;
  late final WebPlayerDispatcher _playerDispatcher;
  late final SpotifyConnectApiClient _connectApiClient;
  late final SpotifyWebApiClient _webApiClient;
  late final WebPlayerManager _playerManager;
  String? _externalAccessToken;
  Capabilities? _lastCapabilities;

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
  static const String defaultScopes =
      'streaming user-read-email user-read-private '
      'user-modify-playback-state user-read-playback-state '
      'user-library-modify user-library-read';

  /// The URL for the token swap service.
  static String? get tokenSwapURL => SpotifyAuthSession.tokenSwapURL;
  static set tokenSwapURL(String? value) =>
      SpotifyAuthSession.tokenSwapURL = value;

  /// The URL for the token refresh service.
  static String? get tokenRefreshURL => SpotifyAuthSession.tokenRefreshURL;
  static set tokenRefreshURL(String? value) =>
      SpotifyAuthSession.tokenRefreshURL = value;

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
    await _sdkLoader.ensureSdkLoaded();
    if (_playerManager.currentPlayer != null) {
      return true;
    }
    _logger.i('Connecting to Spotify...');
    final scopes = scope ?? defaultScopes;

    _validateCredentials(clientId, redirectUrl);

    connectionStatusEventController.add(
      const ConnectionStatus(
        'Connecting to Spotify...',
        '',
        '',
        connected: false,
        state: SpotifyConnectionState.connecting,
      ),
    );

    try {
      final trimmedExternalToken = accessToken?.trim();
      if (trimmedExternalToken == null || trimmedExternalToken.isEmpty) {
        _externalAccessToken = null;
        await _authSession.authorize(
          clientId: clientId,
          redirectUrl: redirectUrl,
          scopes: scopes,
        );
      } else {
        final isManagedSession = await _isManagedSessionToken(
          trimmedExternalToken,
        );
        _externalAccessToken = isManagedSession ? null : trimmedExternalToken;
      }

      final success = await _playerManager.connectPlayer(
        playerName: playerName,
      );

      if (!success) {
        _onSpotifyDisconnected(
          errorCode: 'Initialization Error',
          errorDetails: 'Attempt to connect to the Spotify SDK failed',
        );
      }
      return success;
    } on Exception catch (e) {
      final mapped = SpotifyPlatformExceptionMapper.fromException(e);
      _onSpotifyDisconnected(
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

  Future<bool> _isManagedSessionToken(String accessToken) async {
    if (_authSession.currentToken?.accessToken == accessToken) {
      return true;
    }
    try {
      final managed = await _authSession.getValidAccessToken();
      return managed == accessToken;
    } on Object {
      return false;
    }
  }

  @override
  void configureAuth({
    SpotifyTokenStore? tokenStore,
    SpotifyAuthClient? authClient,
  }) {
    _externalAccessToken = null;
    _authSession.configureAuth(tokenStore: tokenStore, authClient: authClient);
  }

  void _validateCredentials(String clientId, String redirectUrl) {
    if (clientId.trim().isEmpty || redirectUrl.trim().isEmpty) {
      throw const SpotifyAuthenticationException(
        'Client id or redirectUrl are not set or have invalid format',
        code: 'authenticationError',
      );
    }
  }

  Future<SpotifyToken> _authorizeInternal({
    required String clientId,
    required String redirectUrl,
    String? scope,
    bool showDialog = false,
  }) async {
    _validateCredentials(clientId, redirectUrl);
    _externalAccessToken = null;
    final token = await _authSession.authorize(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scopes: scope ?? defaultScopes,
      showDialog: showDialog,
    );
    userStateEventController.add(
      UserStatus(0, 'OK', 'User authenticated with Spotify'),
    );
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
    () => _authSession.getValidAccessToken(forceRefresh: forceRefresh),
  );

  @override
  Future<void> clearAuth() => _guard('clearAuth', () async {
    _externalAccessToken = null;
    await _authSession.clearAuth();
  });

  @override
  Future<String> getAccessToken({
    required String clientId,
    required String redirectUrl,
    String spotifyUri = '',
    bool asRadio = false,
    String? scope,
  }) => _guard('getAccessToken', () async {
    final token = await _authorizeInternal(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scope: scope,
    );
    return token.accessToken;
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
      _guard('isSpotifyInstalled', () async => _sdkLoader.isLoaded);

  @override
  Future<bool> disconnect() => _guard('disconnect', () async {
    await _sdkLoader.ensureSdkLoaded();
    _logger.i('Disconnecting from Spotify...');
    _externalAccessToken = null;
    _authSession.clearToken();
    if (_playerManager.currentPlayer == null) {
      _lastCapabilities = null;
      userStateEventController.add(
        UserStatus(1, 'Not Logged In', 'Disconnected from Spotify'),
      );
      return true;
    } else {
      _playerManager.disconnect();
      _onSpotifyDisconnected();
      return true;
    }
  });

  @override
  Future<CrossfadeState?> getCrossFadeState() =>
      _guard('getCrossFadeState', () async {
        await _sdkLoader.ensureSdkLoaded();
        return null;
      });

  Future<PlayerState?> _getPlayerStateInternal() async {
    await _sdkLoader.ensureSdkLoaded();
    return _playerDispatcher.lastPlayerState;
  }

  @override
  Future<PlayerState?> getPlayerState() =>
      _guard('getPlayerState', _getPlayerStateInternal);

  @override
  Future<void> play({required String spotifyUri, bool asRadio = false}) =>
      _guard('play', () async {
        await _sdkLoader.ensureSdkLoaded();
        await _webApiClient.play(
          uri: spotifyUri,
          deviceId: _playerManager.deviceId,
        );
        _playerManager.isLocalPlaybackActive = true;
      });

  @override
  Future<void> queue({required String spotifyUri}) => _guard('queue', () async {
    await _sdkLoader.ensureSdkLoaded();
    await _webApiClient.queue(
      uri: spotifyUri,
      deviceId: _playerManager.deviceId,
    );
  });

  @override
  Future<void> pause() => _guard('pause', () async {
    await _sdkLoader.ensureSdkLoaded();
    await _webApiClient.pause(deviceId: _playerManager.deviceId);
  });

  @override
  Future<void> resume() => _guard('resume', () async {
    await _sdkLoader.ensureSdkLoaded();
    await _webApiClient.resume(deviceId: _playerManager.deviceId);
    _playerManager.isLocalPlaybackActive = true;
  });

  Future<void> _seekToInternal({required int positionedMilliseconds}) async {
    await _sdkLoader.ensureSdkLoaded();
    await _webApiClient.seekTo(
      positionedMilliseconds: positionedMilliseconds,
      deviceId: _playerManager.deviceId,
    );
  }

  @override
  Future<void> seekTo({required int positionedMilliseconds}) => _guard(
    'seekTo',
    () => _seekToInternal(positionedMilliseconds: positionedMilliseconds),
  );

  @override
  Future<void> seekToRelativePosition({required int relativeMilliseconds}) =>
      _guard('seekToRelativePosition', () async {
        final currentState = await _getPlayerStateInternal();
        final currentPosition = currentState?.playbackPosition ?? 0;
        final targetPosition = (currentPosition + relativeMilliseconds)
            .clamp(0, double.infinity)
            .toInt();
        await _seekToInternal(positionedMilliseconds: targetPosition);
      });

  @override
  Future<void> setPodcastPlaybackSpeed({
    required PodcastPlaybackSpeed podcastPlaybackSpeed,
  }) => _guard('setPodcastPlaybackSpeed', () async {
    await _sdkLoader.ensureSdkLoaded();
  });

  @override
  Future<void> skipNext() => _guard('skipNext', () async {
    await _sdkLoader.ensureSdkLoaded();
    await _webApiClient.skipNext(deviceId: _playerManager.deviceId);
  });

  @override
  Future<void> skipPrevious() => _guard('skipPrevious', () async {
    await _sdkLoader.ensureSdkLoaded();
    await _webApiClient.skipPrevious(deviceId: _playerManager.deviceId);
  });

  @override
  Future<void> skipToIndex({
    required String spotifyUri,
    required int trackIndex,
  }) => _guard('skipToIndex', () async {
    await _sdkLoader.ensureSdkLoaded();
    await _webApiClient.skipToIndex(
      spotifyUri: spotifyUri,
      trackIndex: trackIndex,
      deviceId: _playerManager.deviceId,
    );
    _playerManager.isLocalPlaybackActive = true;
  });

  @override
  Future<void> toggleShuffle() => _guard('toggleShuffle', () async {
    final currentState = await _getPlayerStateInternal();
    final currentShuffle = currentState?.playbackOptions.isShuffling ?? false;
    await _setShuffleInternal(shuffle: !currentShuffle);
  });

  @override
  Future<void> toggleRepeat() => _guard('toggleRepeat', () async {
    final currentState = await _getPlayerStateInternal();
    final currentMode =
        currentState?.playbackOptions.repeatMode ?? SpotifyRepeatMode.off;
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
        await _sdkLoader.ensureSdkLoaded();
        await _webApiClient.addToLibrary(spotifyUri: spotifyUri);
      });

  @override
  Future<void> removeFromLibrary({required String spotifyUri}) =>
      _guard('removeFromLibrary', () async {
        await _sdkLoader.ensureSdkLoaded();
        await _webApiClient.removeFromLibrary(spotifyUri: spotifyUri);
      });

  @override
  Future<Capabilities?> getCapabilities({String spotifyUri = ''}) =>
      _guard('getCapabilities', () async {
        await _sdkLoader.ensureSdkLoaded();
        return _lastCapabilities ?? Capabilities(canPlayOnDemand: true);
      });

  @override
  Future<LibraryState?> getLibraryState({required String spotifyUri}) =>
      _guard('getLibraryState', () async {
        await _sdkLoader.ensureSdkLoaded();
        return await _webApiClient.getLibraryState(spotifyUri: spotifyUri);
      });

  @override
  Future<void> switchToLocalDevice() => _guard('switchToLocalDevice', () async {
    await _sdkLoader.ensureSdkLoaded();
    await _webApiClient.switchToLocalDevice(deviceId: _playerManager.deviceId);
    _playerManager.isLocalPlaybackActive = true;
  });

  @override
  Future<Uint8List?> getImage({
    required ImageUri imageUri,
    ImageDimension dimension = ImageDimension.medium,
  }) => _guard('getImage', () async {
    await _sdkLoader.ensureSdkLoaded();
    return await _webApiClient.getImage(
      imageUri: imageUri,
      dimension: dimension,
    );
  });

  Future<void> _setShuffleInternal({required bool shuffle}) async {
    await _sdkLoader.ensureSdkLoaded();
    await _webApiClient.setShuffle(
      shuffleEnabled: shuffle,
      deviceId: _playerManager.deviceId,
    );
  }

  @override
  Future<void> setShuffle({required bool shuffle}) =>
      _guard('setShuffle', () => _setShuffleInternal(shuffle: shuffle));

  Future<void> _setRepeatModeInternal({
    required SpotifyRepeatMode repeatMode,
  }) async {
    await _sdkLoader.ensureSdkLoaded();
    await _webApiClient.setRepeatMode(
      repeatMode: repeatMode,
      deviceId: _playerManager.deviceId,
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
        final localDeviceId = _playerManager.deviceId;
        _playerManager.isLocalPlaybackActive =
            localDeviceId != null &&
            localDeviceId.isNotEmpty &&
            deviceId.trim() == localDeviceId;
      });

  @override
  Future<double?> getVolume() => _guard('getVolume', () async {
    if (_playerManager.isLocalPlaybackActive) {
      final localVolume = await _playerManager.getVolume();
      if (localVolume != null) {
        return localVolume;
      }
    }
    final remoteVolume = await _connectApiClient.getVolume();
    if (remoteVolume != null) {
      return remoteVolume;
    }
    if (_playerManager.hasActivePlayer) {
      return await _playerManager.getVolume();
    }
    return null;
  });

  @override
  Future<void> setVolume(double volume, {String? deviceId}) =>
      _guard('setVolume', () async {
        SpotifyConnectApiClient.validateVolume(volume);
        final trimmedDeviceId = deviceId?.trim();
        final hasExplicitDevice =
            trimmedDeviceId != null && trimmedDeviceId.isNotEmpty;
        if (hasExplicitDevice) {
          if (trimmedDeviceId == _playerManager.deviceId &&
              _playerManager.hasActivePlayer) {
            await _playerManager.setVolume(volume);
            return;
          }
          await _connectApiClient.setVolume(volume, deviceId: trimmedDeviceId);
          return;
        }
        if (_playerManager.isLocalPlaybackActive) {
          await _playerManager.setVolume(volume);
          return;
        }
        await _connectApiClient.setVolume(volume);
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
  Future<void> setName(String name) => _guard('setName', () async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const SpotifyConnectionException(
        'Player name must not be empty.',
        code: 'setNameError',
      );
    }
    await _sdkLoader.ensureSdkLoaded();
    if (!_playerManager.hasActivePlayer) {
      throw const SpotifyConnectionException(
        'Spotify player not connected!',
        code: 'errorConnection',
      );
    }
    await _playerManager.setName(trimmedName);
  });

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

  /// Exposed for unit tests to verify Web player connected stream emissions.
  @visibleForTesting
  void handleSpotifyConnectedForTesting(String deviceId) =>
      _onSpotifyConnected(deviceId);

  /// Exposed for unit tests to verify Web player disconnect/error emissions.
  @visibleForTesting
  void handleSpotifyDisconnectedForTesting({
    String? errorCode,
    String? errorDetails,
  }) =>
      _onSpotifyDisconnected(errorCode: errorCode, errorDetails: errorDetails);

  /// Called when the plugin successfully connects to the spotify web sdk.
  void _onSpotifyConnected(String deviceId) {
    _playerManager.handleConnected(deviceId);

    // emit connected event
    connectionStatusEventController.add(
      const ConnectionStatus('Spotify SDK connected', '', '', connected: true),
    );

    // Web Playback SDK requires Spotify Premium, so a ready player can play
    // on demand and represents a logged-in user session.
    _lastCapabilities = Capabilities(canPlayOnDemand: true);
    playerCapabilitiesEventController.add(_lastCapabilities!);
    userStateEventController.add(
      UserStatus(0, 'OK', 'Connected to Spotify Web Playback SDK'),
    );
  }

  /// Called when the plugin disconnects from the spotify sdk.
  void _onSpotifyDisconnected({
    String? errorCode,
    String? errorDetails,
    bool logError = true,
  }) {
    if (_playerManager.currentPlayer != null) {
      _playerManager.disconnect();
    }

    if (logError && errorCode != null) {
      _logger.e('$errorCode: $errorDetails');
    }

    // emit not connected event
    connectionStatusEventController.add(
      ConnectionStatus(
        'Spotify SDK disconnected',
        errorCode ?? '',
        errorDetails ?? '',
        connected: false,
      ),
    );

    if (errorCode == 'Account Error') {
      _lastCapabilities = Capabilities(canPlayOnDemand: false);
      playerCapabilitiesEventController.add(_lastCapabilities!);
      userStateEventController.add(
        UserStatus(
          1,
          'Account Error',
          errorDetails ?? 'Spotify Premium account required',
        ),
      );
    } else if (errorCode == 'Authentication Error') {
      userStateEventController.add(
        UserStatus(
          1,
          'Authentication Error',
          errorDetails ?? 'Spotify authentication failed',
        ),
      );
    } else if (errorCode == null) {
      _lastCapabilities = null;
      userStateEventController.add(
        UserStatus(1, 'Not Logged In', 'Disconnected from Spotify'),
      );
    }
  }
}

class _WebTokenProvider implements SpotifyAccessTokenProvider {
  const new({required this._authSession, required this._externalTokenGetter});

  final SpotifyAuthSession _authSession;
  final String? Function() _externalTokenGetter;

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async {
    final externalToken = _externalTokenGetter();
    if (externalToken != null && externalToken.isNotEmpty) {
      return externalToken;
    }
    return await _authSession.getValidAccessToken(forceRefresh: forceRefresh);
  }
}
