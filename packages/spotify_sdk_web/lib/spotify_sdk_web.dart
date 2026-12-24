/// The Web platform implementation of `spotify_sdk`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:core';

import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/platform_channels.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart'
    hide PlayerOptions;
import 'package:spotify_sdk_web/src/api/spotify_web_api_client.dart';
import 'package:spotify_sdk_web/src/auth/oauth_window_adapter.dart';
import 'package:spotify_sdk_web/src/auth/spotify_auth_session.dart';
import 'package:spotify_sdk_web/src/loader/web_sdk_loader.dart';
import 'package:spotify_sdk_web/src/player/web_player_dispatcher.dart';
import 'package:spotify_sdk_web/src/player/web_player_manager.dart';

export 'package:spotify_sdk_auth/spotify_sdk_auth.dart'
    show
        BrowserSpotifyTokenStore,
        CallbackSpotifyTokenStore,
        InMemorySpotifyTokenStore,
        RedirectUriValidator,
        SpotifyAccessTokenProvider,
        SpotifyAuthClient,
        SpotifyAuthorizationResult,
        SpotifyOAuthAdapter,
        SpotifyPkce,
        SpotifyPkcePair,
        SpotifyToken,
        SpotifyTokenStore;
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
    WebSdkLoader? sdkLoader,
    WebPlayerManager? playerManager,
    Logger? logger,
  }) : _authSession = authSession ?? SpotifyAuthSession(),
       _sdkLoader = sdkLoader ?? WebSdkLoader(),
       _logger = logger ?? Logger() {
    _webApiClient =
        webApiClient ?? SpotifyWebApiClient(authSession: _authSession);
    _playerDispatcher =
        playerDispatcher ??
        WebPlayerDispatcher(
          playerContextEventController: playerContextEventController,
          playerStateEventController: playerStateEventController,
          connectionStatusEventController: connectionStatusEventController,
          onSpotifyConnected: _onSpotifyConnected,
          onSpotifyDisconnected: _onSpotifyDisconnected,
        );
    _playerManager =
        playerManager ??
        WebPlayerManager(
          authSession: _authSession,
          playerDispatcher: _playerDispatcher,
        );
  }

  final SpotifyAuthSession _authSession;
  final WebSdkLoader _sdkLoader;
  final Logger _logger;
  late final WebPlayerDispatcher _playerDispatcher;
  late final SpotifyWebApiClient _webApiClient;
  late final WebPlayerManager _playerManager;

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

  /// registers plugin method channels
  static void registerWith(Registrar registrar) {
    BrowserWindowAdapter.handlePopupCallback();

    // method channel
    final channel = MethodChannel(
      MethodChannels.spotifySdk,
      const StandardMethodCodec(),
      registrar,
    );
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
    channel.setMethodCallHandler(instance.handleMethodCall);
  }

  /// Handles legacy method channel invocations by delegating directly to typed
  /// platform interface methods.
  Future<dynamic> handleMethodCall(MethodCall call) async {
    final arguments = call.arguments as Map<dynamic, dynamic>?;

    switch (call.method) {
      case MethodNames.connectToSpotify:
        return await connectToSpotifyRemote(
          clientId: arguments?[ParamNames.clientId] as String? ?? '',
          redirectUrl: arguments?[ParamNames.redirectUrl] as String? ?? '',
          spotifyUri: arguments?[ParamNames.spotifyUri] as String? ?? '',
          asRadio: arguments?[ParamNames.asRadio] as bool? ?? false,
          scope: arguments?[ParamNames.scope] as String?,
          playerName:
              arguments?[ParamNames.playerName] as String? ?? 'Spotify SDK',
          accessToken: arguments?[ParamNames.accessToken] as String?,
        );
      case MethodNames.getAccessToken:
        return await getAccessToken(
          clientId: arguments?[ParamNames.clientId] as String? ?? '',
          redirectUrl: arguments?[ParamNames.redirectUrl] as String? ?? '',
          spotifyUri: arguments?[ParamNames.spotifyUri] as String? ?? '',
          asRadio: arguments?[ParamNames.asRadio] as bool? ?? false,
          scope: arguments?[ParamNames.scope] as String?,
        );
      case MethodNames.disconnectFromSpotify:
        return await disconnect();
      case MethodNames.getCrossfadeState:
        final crossfade = await getCrossFadeState();
        return crossfade != null ? jsonEncode(crossfade.toJson()) : null;
      case MethodNames.play:
        await play(
          spotifyUri: arguments?[ParamNames.spotifyUri] as String? ?? '',
          asRadio: arguments?[ParamNames.asRadio] as bool? ?? false,
        );
      case MethodNames.queueTrack:
        await queue(
          spotifyUri: arguments?[ParamNames.spotifyUri] as String? ?? '',
        );
      case MethodNames.setShuffle:
        await setShuffle(
          shuffle: arguments?[ParamNames.shuffle] as bool? ?? false,
        );
      case MethodNames.setRepeatMode:
        final rawMode = arguments?[ParamNames.repeatMode];
        final repeatMode = rawMode is SpotifyRepeatMode
            ? rawMode
            : (rawMode is int
                  ? SpotifyRepeatMode.values[rawMode]
                  : SpotifyRepeatMode.off);
        await setRepeatMode(repeatMode: repeatMode);
      case MethodNames.toggleShuffle:
        await toggleShuffle();
      case MethodNames.toggleRepeat:
        await toggleRepeat();
      case MethodNames.skipToIndex:
        final spotifyUri = arguments?[ParamNames.spotifyUri] as String? ?? '';
        final trackIndex = arguments?[ParamNames.trackIndex] as int? ?? 0;
        await skipToIndex(spotifyUri: spotifyUri, trackIndex: trackIndex);
      case MethodNames.resume:
        await resume();
      case MethodNames.pause:
        await pause();
      case MethodNames.skipNext:
        await skipNext();
      case MethodNames.skipPrevious:
        await skipPrevious();
      case MethodNames.getPlayerState:
        final state = await getPlayerState();
        return state != null ? jsonEncode(state.toJson()) : null;
      case MethodNames.switchToLocalDevice:
        await switchToLocalDevice();
      case MethodNames.addToLibrary:
        await addToLibrary(
          spotifyUri: arguments?[ParamNames.spotifyUri] as String? ?? '',
        );
      case MethodNames.removeFromLibrary:
        await removeFromLibrary(
          spotifyUri: arguments?[ParamNames.spotifyUri] as String? ?? '',
        );
      case MethodNames.getLibraryState:
        final libraryState = await getLibraryState(
          spotifyUri: arguments?[ParamNames.spotifyUri] as String? ?? '',
        );
        return libraryState != null ? jsonEncode(libraryState.toJson()) : null;
      case MethodNames.getImage:
        final rawDimension = arguments?[ParamNames.imageDimension];
        final dimension = rawDimension is ImageDimension
            ? rawDimension
            : (rawDimension is int
                  ? ImageDimension.values.firstWhere(
                      (d) => d.value == rawDimension,
                      orElse: () => ImageDimension.medium,
                    )
                  : ImageDimension.medium);
        return await getImage(
          imageUri: ImageUri(arguments?[ParamNames.imageUri] as String? ?? ''),
          dimension: dimension,
        );
      default:
        throw SpotifyUnimplementedException(
          "Method '${call.method}' not implemented in web spotify_sdk",
          code: 'Unimplemented',
        );
    }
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
  }) => _guard(MethodNames.connectToSpotify, () async {
    await _sdkLoader.ensureSdkLoaded();
    if (_playerManager.currentPlayer != null) {
      return true;
    }
    _logger.i('Connecting to Spotify...');
    final scopes = scope ?? defaultScopes;

    if (clientId.trim().isEmpty || redirectUrl.trim().isEmpty) {
      throw const SpotifyAuthenticationException(
        'Client id or redirectUrl are not set or have invalid format',
        code: 'authenticationError',
      );
    }

    if (accessToken == null || accessToken.isEmpty) {
      await _authSession.authorize(
        clientId: clientId,
        redirectUrl: redirectUrl,
        scopes: scopes,
      );
    }

    final success = await _playerManager.connectPlayer(playerName: playerName);

    if (!success) {
      _onSpotifyDisconnected(
        errorCode: 'Initialization Error',
        errorDetails: 'Attempt to connect to the Spotify SDK failed',
      );
    }
    return success;
  });

  Future<String> _getAccessTokenInternal({
    required String clientId,
    required String redirectUrl,
    String? scope,
  }) async {
    await _sdkLoader.ensureSdkLoaded();
    if (clientId.trim().isEmpty || redirectUrl.trim().isEmpty) {
      throw const SpotifyAuthenticationException(
        'Client id or redirectUrl are not set or have invalid format',
        code: 'authenticationError',
      );
    }
    return await _authSession.authorize(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scopes: scope ?? defaultScopes,
    );
  }

  @override
  Future<String> getAccessToken({
    required String clientId,
    required String redirectUrl,
    String spotifyUri = '',
    bool asRadio = false,
    String? scope,
  }) => _guard(
    MethodNames.getAccessToken,
    () => _getAccessTokenInternal(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scope: scope,
    ),
  );

  @override
  Future<String> getSwapToken({
    required String clientId,
    required String redirectUrl,
    String? scope,
    String? tokenSwapUrl,
  }) => _guard(
    MethodNames.getSwapToken,
    () => _getAccessTokenInternal(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scope: scope,
    ),
  );

  @override
  Future<bool> isSpotifyInstalled() =>
      _guard(MethodNames.isSpotifyInstalled, () async => _sdkLoader.isLoaded);

  @override
  Future<bool> disconnect() =>
      _guard(MethodNames.disconnectFromSpotify, () async {
        await _sdkLoader.ensureSdkLoaded();
        _logger.i('Disconnecting from Spotify...');
        _authSession.clearToken();
        if (_playerManager.currentPlayer == null) {
          return true;
        } else {
          _playerManager.disconnect();
          _onSpotifyDisconnected();
          return true;
        }
      });

  @override
  Future<CrossfadeState?> getCrossFadeState() =>
      _guard(MethodNames.getCrossfadeState, () async {
        await _sdkLoader.ensureSdkLoaded();
        return null;
      });

  Future<PlayerState?> _getPlayerStateInternal() async {
    await _sdkLoader.ensureSdkLoaded();
    return _playerDispatcher.lastPlayerState;
  }

  @override
  Future<PlayerState?> getPlayerState() =>
      _guard(MethodNames.getPlayerState, _getPlayerStateInternal);

  @override
  Future<void> play({required String spotifyUri, bool asRadio = false}) =>
      _guard(MethodNames.play, () async {
        await _sdkLoader.ensureSdkLoaded();
        await _webApiClient.play(
          uri: spotifyUri,
          deviceId: _playerManager.deviceId,
        );
      });

  @override
  Future<void> queue({required String spotifyUri}) =>
      _guard(MethodNames.queueTrack, () async {
        await _sdkLoader.ensureSdkLoaded();
        await _webApiClient.queue(
          uri: spotifyUri,
          deviceId: _playerManager.deviceId,
        );
      });

  @override
  Future<void> pause() => _guard(MethodNames.pause, () async {
    await _sdkLoader.ensureSdkLoaded();
    await _webApiClient.pause(deviceId: _playerManager.deviceId);
  });

  @override
  Future<void> resume() => _guard(MethodNames.resume, () async {
    await _sdkLoader.ensureSdkLoaded();
    await _webApiClient.resume(deviceId: _playerManager.deviceId);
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
    MethodNames.seekTo,
    () => _seekToInternal(positionedMilliseconds: positionedMilliseconds),
  );

  @override
  Future<void> seekToRelativePosition({required int relativeMilliseconds}) =>
      _guard(MethodNames.seekToRelativePosition, () async {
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
  }) => _guard(MethodNames.setPodcastPlaybackSpeed, () async {
    await _sdkLoader.ensureSdkLoaded();
  });

  @override
  Future<void> skipNext() => _guard(MethodNames.skipNext, () async {
    await _sdkLoader.ensureSdkLoaded();
    await _webApiClient.skipNext(deviceId: _playerManager.deviceId);
  });

  @override
  Future<void> skipPrevious() => _guard(MethodNames.skipPrevious, () async {
    await _sdkLoader.ensureSdkLoaded();
    await _webApiClient.skipPrevious(deviceId: _playerManager.deviceId);
  });

  @override
  Future<void> skipToIndex({
    required String spotifyUri,
    required int trackIndex,
  }) => _guard(MethodNames.skipToIndex, () async {
    await _sdkLoader.ensureSdkLoaded();
    await _webApiClient.skipToIndex(
      spotifyUri: spotifyUri,
      trackIndex: trackIndex,
      deviceId: _playerManager.deviceId,
    );
  });

  @override
  Future<void> toggleShuffle() => _guard(MethodNames.toggleShuffle, () async {
    final currentState = await _getPlayerStateInternal();
    final currentShuffle = currentState?.playbackOptions.isShuffling ?? false;
    await _setShuffleInternal(shuffle: !currentShuffle);
  });

  @override
  Future<void> toggleRepeat() => _guard(MethodNames.toggleRepeat, () async {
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
      _guard(MethodNames.addToLibrary, () async {
        await _sdkLoader.ensureSdkLoaded();
        await _webApiClient.addToLibrary(spotifyUri: spotifyUri);
      });

  @override
  Future<void> removeFromLibrary({required String spotifyUri}) =>
      _guard(MethodNames.removeFromLibrary, () async {
        await _sdkLoader.ensureSdkLoaded();
        await _webApiClient.removeFromLibrary(spotifyUri: spotifyUri);
      });

  @override
  Future<Capabilities?> getCapabilities({required String spotifyUri}) =>
      _guard(MethodNames.getCapabilities, () async {
        await _sdkLoader.ensureSdkLoaded();
        return Capabilities(canPlayOnDemand: true);
      });

  @override
  Future<LibraryState?> getLibraryState({required String spotifyUri}) =>
      _guard(MethodNames.getLibraryState, () async {
        await _sdkLoader.ensureSdkLoaded();
        return await _webApiClient.getLibraryState(spotifyUri: spotifyUri);
      });

  @override
  Future<void> switchToLocalDevice() =>
      _guard(MethodNames.switchToLocalDevice, () async {
        await _sdkLoader.ensureSdkLoaded();
        await _webApiClient.switchToLocalDevice(
          deviceId: _playerManager.deviceId,
        );
      });

  @override
  Future<Uint8List?> getImage({
    required ImageUri imageUri,
    ImageDimension dimension = ImageDimension.medium,
  }) => _guard(MethodNames.getImage, () async {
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
  Future<void> setShuffle({required bool shuffle}) => _guard(
    MethodNames.setShuffle,
    () => _setShuffleInternal(shuffle: shuffle),
  );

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
    MethodNames.setRepeatMode,
    () => _setRepeatModeInternal(repeatMode: repeatMode),
  );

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

  /// Called when the plugin successfully connects to the spotify web sdk.
  void _onSpotifyConnected(String deviceId) {
    _playerManager.handleConnected(deviceId);

    // emit connected event
    connectionStatusEventController.add(
      ConnectionStatus('Spotify SDK connected', '', '', connected: true),
    );
  }

  /// Called when the plugin disconnects from the spotify sdk.
  void _onSpotifyDisconnected({String? errorCode, String? errorDetails}) {
    if (_playerManager.currentPlayer != null) {
      _playerManager.disconnect();
    }

    if (errorCode != null) {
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
  }
}
