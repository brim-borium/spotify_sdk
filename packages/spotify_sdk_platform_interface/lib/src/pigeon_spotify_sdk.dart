import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';
import 'package:spotify_sdk_platform_interface/src/app_remote_lifecycle_manager.dart';
import 'package:spotify_sdk_platform_interface/src/generated/spotify_sdk_api.g.dart';

/// A Pigeon-backed implementation of [SpotifySdkPlatform] shared by Android
/// and iOS.
class PigeonSpotifySdk extends SpotifySdkPlatform {
  /// Creates a [PigeonSpotifySdk], optionally taking a custom [api],
  /// [authClient], [connectApiClient], [httpClient], [logger], [random],
  /// [appLifecycleStream], and [reconnectTimerFactory] for testing.
  new({
    SpotifyHostApi? api,
    SpotifyAuthClient? authClient,
    SpotifyConnectApiClient? connectApiClient,
    http.Client? httpClient,
    Logger? logger,
    math.Random? random,
    Stream<AppLifecycleState>? appLifecycleStream,
    ReconnectTimerFactory? reconnectTimerFactory,
  }) : _api = api ?? SpotifyHostApi(),
       _authClient = authClient ?? SpotifyAuthClient(random: random),
       _ownsAuthClient = authClient == null,
       _logger = logger ?? Logger(),
       _random = random {
    _connectApiClient =
        connectApiClient ??
        SpotifyConnectApiClient(tokenProvider: this, httpClient: httpClient);
    _lifecycleManager = AppRemoteLifecycleManager(
      connectNative: _api.connectToSpotifyRemote,
      disconnectNative: _api.disconnect,
      nativeConnectionStatusStream: _getNativeConnectionStatusStream,
      mapAndLogError: _mapAndLogException,
      isManagedAccessToken: _isManagedAccessToken,
      refreshAccessToken: () => _authClient.getValidAccessToken(),
      appLifecycleStream: appLifecycleStream,
      timerFactory: reconnectTimerFactory,
    );
  }

  Future<bool> _isManagedAccessToken(String accessToken) async {
    final stored = await _authClient.loadToken();
    return stored != null && stored.accessToken == accessToken;
  }

  /// Default OAuth scopes requested by [authorize] when `scope` is omitted.
  static const String defaultScopes =
      'app-remote-control ${SpotifyAuthClient.defaultScopes}';

  final SpotifyHostApi _api;
  final Logger _logger;
  final math.Random? _random;
  SpotifyAuthClient _authClient;
  bool _ownsAuthClient;
  late final SpotifyConnectApiClient _connectApiClient;
  late final AppRemoteLifecycleManager _lifecycleManager;

  Stream<PlayerContext>? _playerContextStream;
  Stream<PlayerState>? _playerStateStream;
  Stream<ConnectionStatus>? _nativeConnectionStatusStream;
  Stream<Capabilities>? _capabilitiesStream;
  Stream<UserStatus>? _userStatusStream;

  SpotifyException _mapAndLogException(String method, Exception error) {
    final mapped = SpotifyPlatformExceptionMapper.fromException(error);
    _logger.e('$method failed with: ${mapped.message} (code: ${mapped.code})');
    return mapped;
  }

  Future<T> _guard<T>(String method, Future<T> Function() action) async {
    try {
      return await action();
    } on Exception catch (e) {
      throw _mapAndLogException(method, e);
    }
  }

  Stream<TDomain> _createBroadcastStream<TDto, TDomain>({
    required String method,
    required Stream<TDto> Function() createSource,
    required TDomain Function(TDto dto) decode,
  }) {
    // Cancelled in controller.onCancel when the last broadcast listener leaves.
    // ignore: cancel_subscriptions
    StreamSubscription<TDto>? sourceSubscription;
    var consecutiveErrorCloses = 0;
    late final StreamController<TDomain> controller;

    void attach() {
      if (sourceSubscription != null || !controller.hasListener) {
        return;
      }
      var sawError = false;
      var isPermanentError = false;
      try {
        sourceSubscription = createSource().listen(
          (dto) {
            consecutiveErrorCloses = 0;
            controller.add(decode(dto));
          },
          onError: (Object error, StackTrace stackTrace) {
            sawError = true;
            if (error is Exception) {
              final mapped = _mapAndLogException(method, error);
              if (mapped is SpotifyUnimplementedException) {
                isPermanentError = true;
              }
              controller.addError(mapped, stackTrace);
            } else {
              controller.addError(error, stackTrace);
            }
          },
          onDone: () {
            sourceSubscription = null;
            if (!controller.hasListener || isPermanentError) {
              return;
            }
            if (sawError) {
              consecutiveErrorCloses++;
              // Pigeon terminates its single-subscription sink on error.
              // Re-attach once so existing broadcast listeners keep receiving
              // events after reconnect, while avoiding infinite retry loops.
              if (consecutiveErrorCloses <= 1) {
                attach();
              }
            }
          },
        );
      } on Exception catch (e, stackTrace) {
        controller.addError(_mapAndLogException(method, e), stackTrace);
      }
    }

    controller = StreamController<TDomain>.broadcast(
      onListen: () {
        consecutiveErrorCloses = 0;
        attach();
      },
      onCancel: () async {
        consecutiveErrorCloses = 0;
        final sub = sourceSubscription;
        sourceSubscription = null;
        await sub?.cancel();
      },
    );

    return controller.stream;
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
  }) => _lifecycleManager.connect(
    ConnectRequestDto(
      clientId: clientId,
      redirectUrl: redirectUrl,
      spotifyUri: spotifyUri,
      asRadio: asRadio,
      scope: scope,
      playerName: playerName,
      accessToken: accessToken,
    ),
    reconnectPolicy: reconnectPolicy,
  );

  @override
  void configureReconnectPolicy(ReconnectPolicy policy) {
    _lifecycleManager.configureReconnectPolicy(policy);
  }

  /// Releases lifecycle timers, observers, and owned resources.
  Future<void> dispose() async {
    await _lifecycleManager.dispose();
    if (_ownsAuthClient) {
      _authClient.close();
    }
  }

  @override
  void configureAuth({
    SpotifyTokenStore? tokenStore,
    SpotifyAuthClient? authClient,
  }) {
    if (_ownsAuthClient) {
      _authClient.close();
    }
    if (authClient != null) {
      _authClient = authClient;
      _ownsAuthClient = false;
    } else {
      _authClient = SpotifyAuthClient(tokenStore: tokenStore, random: _random);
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
  }) => _guard('authorize', () async {
    final trimmedClientId = clientId.trim();
    if (trimmedClientId.isEmpty) {
      throw const SpotifyAuthenticationException(
        'Client ID must not be empty.',
        code: 'authenticationError',
      );
    }

    final validatedRedirectUri = RedirectUriValidator.validate(redirectUrl);
    final pkce = SpotifyPkce.createPair(random: _random);
    final state = SpotifyPkce.createAuthState(random: _random);
    final effectiveScope = scope == null
        ? defaultScopes
        : SpotifyPkce.normalizeScopes(scope);

    final authorizationUri = _authClient.buildAuthorizationUri(
      clientId: trimmedClientId,
      redirectUri: validatedRedirectUri,
      state: state,
      scopes: effectiveScope ?? '',
      codeChallenge: pkce.codeChallenge,
      showDialog: showDialog,
    );

    final result = await _api.authorizePkce(
      PkceAuthRequestDto(
        clientId: trimmedClientId,
        redirectUrl: validatedRedirectUri.toString(),
        codeVerifier: pkce.codeVerifier,
        codeChallenge: pkce.codeChallenge,
        state: state,
        authorizationUrl: authorizationUri.toString(),
        scope: effectiveScope,
        showDialog: showDialog,
        prefersEphemeralSession: prefersEphemeralSession,
      ),
    );

    final authCode = _extractAuthorizationCode(
      result: result,
      expectedState: state,
    );

    final token = await _authClient.exchangeAuthCode(
      clientId: trimmedClientId,
      redirectUrl: validatedRedirectUri.toString(),
      authCode: authCode,
      codeVerifier: pkce.codeVerifier,
    );
    await _authClient.saveToken(token);
    return token;
  });

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) => _guard(
    'getValidAccessToken',
    () => _authClient.getValidAccessToken(forceRefresh: forceRefresh),
  );

  @override
  Future<void> clearAuth() => _guard('clearAuth', _authClient.clearToken);

  @override
  Future<String> getAccessToken({
    required String clientId,
    required String redirectUrl,
    String spotifyUri = '',
    bool asRadio = false,
    String? scope,
  }) async {
    final token = await authorize(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scope: scope,
    );
    return token.accessToken;
  }

  static String _extractAuthorizationCode({
    required PkceAuthResultDto result,
    required String expectedState,
  }) {
    final callbackUrl = result.callbackUrl;
    if (callbackUrl != null && callbackUrl.isNotEmpty) {
      final Uri parsedUri;
      try {
        parsedUri = Uri.parse(callbackUrl);
      } on FormatException catch (e) {
        throw SpotifyAuthenticationException(
          'Malformed Spotify callback URI: ${e.message}',
          code: 'authenticationError',
          cause: e,
        );
      }
      return SpotifyPkce.parseCallbackUri(
        callbackUri: parsedUri,
        expectedState: expectedState,
      );
    }

    final code = result.code;
    if (code == null || code.isEmpty) {
      throw const SpotifyAuthenticationException(
        'Missing authorization code in Spotify callback.',
        code: 'missing_code',
      );
    }

    final returnedState = result.state;
    if (returnedState != null &&
        returnedState.isNotEmpty &&
        returnedState != expectedState) {
      throw const SpotifyAuthenticationException(
        'OAuth state mismatch. Possible CSRF or stale authorization response.',
        code: 'invalid_state',
      );
    }

    return code;
  }

  @override
  Future<String> getSwapToken({
    required String clientId,
    required String redirectUrl,
    String? scope,
    String? tokenSwapUrl,
  }) => _guard(
    'getSwapToken',
    () => _api.getSwapToken(
      SwapTokenRequestDto(
        clientId: clientId,
        redirectUrl: redirectUrl,
        scope: scope,
        tokenSwapUrl: tokenSwapUrl,
      ),
    ),
  );

  @override
  Future<bool> isSpotifyInstalled() =>
      _guard('isSpotifyInstalled', _api.isSpotifyInstalled);

  @override
  Future<bool> disconnect() => _lifecycleManager.disconnect();

  @override
  Future<CrossfadeState?> getCrossFadeState() =>
      _guard('getCrossFadeState', () async {
        final dto = await _api.getCrossFadeState();
        return dto != null ? _toCrossfadeState(dto) : null;
      });

  @override
  Future<PlayerState?> getPlayerState() => _guard('getPlayerState', () async {
    final dto = await _api.getPlayerState();
    return dto != null ? _toPlayerState(dto) : null;
  });

  @override
  Future<void> queue({required String spotifyUri}) =>
      _guard('queue', () => _api.queue(spotifyUri));

  @override
  Future<void> play({required String spotifyUri, bool asRadio = false}) =>
      _guard('play', () => _api.play(spotifyUri, asRadio));

  @override
  Future<void> pause() => _guard('pause', _api.pause);

  @override
  Future<void> resume() => _guard('resume', _api.resume);

  @override
  Future<void> setPodcastPlaybackSpeed({
    required PodcastPlaybackSpeed podcastPlaybackSpeed,
  }) => _guard(
    'setPodcastPlaybackSpeed',
    () => _api.setPodcastPlaybackSpeed(
      _toPodcastPlaybackSpeedDto(podcastPlaybackSpeed),
    ),
  );

  @override
  Future<void> skipNext() => _guard('skipNext', _api.skipNext);

  @override
  Future<void> skipPrevious() => _guard('skipPrevious', _api.skipPrevious);

  @override
  Future<void> skipToIndex({
    required String spotifyUri,
    required int trackIndex,
  }) => _guard('skipToIndex', () => _api.skipToIndex(spotifyUri, trackIndex));

  @override
  Future<void> seekTo({required int positionedMilliseconds}) =>
      _guard('seekTo', () => _api.seekTo(positionedMilliseconds));

  @override
  Future<void> seekToRelativePosition({required int relativeMilliseconds}) =>
      _guard(
        'seekToRelativePosition',
        () => _api.seekToRelativePosition(relativeMilliseconds),
      );

  @override
  Future<void> switchToLocalDevice() =>
      _guard('switchToLocalDevice', _api.switchToLocalDevice);

  @override
  Future<void> toggleShuffle() => _guard('toggleShuffle', _api.toggleShuffle);

  @override
  Future<void> toggleRepeat() => _guard('toggleRepeat', _api.toggleRepeat);

  @override
  Future<void> addToLibrary({required String spotifyUri}) =>
      _guard('addToLibrary', () => _api.addToLibrary(spotifyUri));

  @override
  Future<void> removeFromLibrary({required String spotifyUri}) =>
      _guard('removeFromLibrary', () => _api.removeFromLibrary(spotifyUri));

  @override
  Future<Capabilities?> getCapabilities({String spotifyUri = ''}) =>
      _guard('getCapabilities', () async {
        final dto = await _api.getCapabilities();
        return dto != null ? _toCapabilities(dto) : null;
      });

  @override
  Future<LibraryState?> getLibraryState({required String spotifyUri}) =>
      _guard('getLibraryState', () async {
        final dto = await _api.getLibraryState(spotifyUri);
        return dto != null ? _toLibraryState(dto) : null;
      });

  @override
  Future<Uint8List?> getImage({
    required ImageUri imageUri,
    ImageDimension dimension = ImageDimension.medium,
  }) => _guard(
    'getImage',
    () => _api.getImage(imageUri.raw, _toImageDimensionDto(dimension)),
  );

  @override
  Future<void> setShuffle({required bool shuffle}) =>
      _guard('setShuffle', () => _api.setShuffle(shuffle));

  @override
  Future<void> setRepeatMode({required SpotifyRepeatMode repeatMode}) => _guard(
    'setRepeatMode',
    () => _api.setRepeatMode(_toRepeatModeDto(repeatMode)),
  );

  @override
  Future<List<SpotifyDevice>> getAvailableDevices() =>
      _guard('getAvailableDevices', _connectApiClient.getAvailableDevices);

  @override
  Future<void> transferPlayback(String deviceId, {bool play = false}) => _guard(
    'transferPlayback',
    () => _connectApiClient.transferPlayback(deviceId, play: play),
  );

  @override
  Future<double?> getVolume() =>
      _guard('getVolume', _connectApiClient.getVolume);

  @override
  Future<void> setVolume(double volume, {String? deviceId}) => _guard(
    'setVolume',
    () => _connectApiClient.setVolume(volume, deviceId: deviceId),
  );

  @override
  Future<PlaybackQueue> getQueue() =>
      _guard('getQueue', _connectApiClient.getQueue);

  @override
  Future<List<ContentItem>> getRecommendedContentItems([
    SpotifyContentType contentType = SpotifyContentType.defaultType,
  ]) => _guard('getRecommendedContentItems', () async {
    final dtos = await _api.getRecommendedContentItems(
      _toContentTypeDto(contentType),
    );
    return dtos.map(_toContentItem).toList();
  });

  @override
  Future<List<ContentItem>> getChildrenOfContentItem(
    ContentItem item, {
    int limit = 50,
    int offset = 0,
  }) => _guard('getChildrenOfContentItem', () async {
    final dtos = await _api.getChildrenOfContentItem(
      _toContentItemDto(item),
      limit,
      offset,
    );
    return dtos.map(_toContentItem).toList();
  });

  @override
  Future<void> playContentItem(ContentItem item) => _guard(
    'playContentItem',
    () => _api.playContentItem(_toContentItemDto(item)),
  );

  @override
  Future<void> setName(String name) => _guard('setName', () async {
    throw const SpotifyUnimplementedException(
      'setName is only supported on Web.',
      code: 'unimplemented',
    );
  });

  @override
  Stream<PlayerContext> subscribePlayerContext() =>
      _playerContextStream ??= _createBroadcastStream(
        method: 'subscribePlayerContext',
        createSource: _api.subscribePlayerContext,
        decode: _toPlayerContext,
      );

  @override
  Stream<PlayerState> subscribePlayerState() =>
      _playerStateStream ??= _createBroadcastStream(
        method: 'subscribePlayerState',
        createSource: _api.subscribePlayerState,
        decode: _toPlayerState,
      );

  Stream<ConnectionStatus> _getNativeConnectionStatusStream() =>
      _nativeConnectionStatusStream ??= _createBroadcastStream(
        method: 'subscribeConnectionStatus',
        createSource: _api.subscribeConnectionStatus,
        decode: _toConnectionStatus,
      );

  @override
  Stream<ConnectionStatus> subscribeConnectionStatus() =>
      _lifecycleManager.connectionStatusStream;

  @override
  Stream<Capabilities> subscribeCapabilities() =>
      _capabilitiesStream ??= _createBroadcastStream(
        method: 'subscribeCapabilities',
        createSource: _api.subscribeCapabilities,
        decode: _toCapabilities,
      );

  @override
  Stream<UserStatus> subscribeUserStatus() =>
      _userStatusStream ??= _createBroadcastStream(
        method: 'subscribeUserStatus',
        createSource: _api.subscribeUserStatus,
        decode: _toUserStatus,
      );

  static RepeatModeDto _toRepeatModeDto(SpotifyRepeatMode mode) {
    switch (mode) {
      case SpotifyRepeatMode.off:
        return RepeatModeDto.off;
      case SpotifyRepeatMode.track:
        return RepeatModeDto.track;
      case SpotifyRepeatMode.context:
        return RepeatModeDto.context;
    }
  }

  static SpotifyRepeatMode _toRepeatMode(RepeatModeDto dto) {
    switch (dto) {
      case RepeatModeDto.off:
        return SpotifyRepeatMode.off;
      case RepeatModeDto.track:
        return SpotifyRepeatMode.track;
      case RepeatModeDto.context:
        return SpotifyRepeatMode.context;
    }
  }

  static ImageDimensionDto _toImageDimensionDto(ImageDimension dimension) {
    switch (dimension) {
      case ImageDimension.large:
        return ImageDimensionDto.large;
      case ImageDimension.medium:
        return ImageDimensionDto.medium;
      case ImageDimension.small:
        return ImageDimensionDto.small;
      case ImageDimension.xSmall:
        return ImageDimensionDto.xSmall;
      case ImageDimension.thumbnail:
        return ImageDimensionDto.thumbnail;
    }
  }

  static PodcastPlaybackSpeedDto _toPodcastPlaybackSpeedDto(
    PodcastPlaybackSpeed speed,
  ) {
    switch (speed) {
      case PodcastPlaybackSpeed.playbackSpeed_50:
        return PodcastPlaybackSpeedDto.speed50;
      case PodcastPlaybackSpeed.playbackSpeed_80:
        return PodcastPlaybackSpeedDto.speed80;
      case PodcastPlaybackSpeed.playbackSpeed_100:
        return PodcastPlaybackSpeedDto.speed100;
      case PodcastPlaybackSpeed.playbackSpeed_120:
        return PodcastPlaybackSpeedDto.speed120;
      case PodcastPlaybackSpeed.playbackSpeed_150:
        return PodcastPlaybackSpeedDto.speed150;
      case PodcastPlaybackSpeed.playbackSpeed_200:
        return PodcastPlaybackSpeedDto.speed200;
      case PodcastPlaybackSpeed.playbackSpeed_300:
        return PodcastPlaybackSpeedDto.speed300;
    }
  }

  static Album _toAlbum(AlbumDto dto) => Album(dto.name, dto.uri);

  static Artist _toArtist(ArtistDto dto) => Artist(dto.name, dto.uri);

  static Capabilities _toCapabilities(CapabilitiesDto dto) =>
      Capabilities(canPlayOnDemand: dto.canPlayOnDemand);

  static ConnectionStatus _toConnectionStatus(ConnectionStatusDto dto) =>
      ConnectionStatus(
        dto.message,
        dto.errorCode,
        dto.errorDetails,
        connected: dto.connected,
      );

  static CrossfadeState _toCrossfadeState(CrossfadeStateDto dto) =>
      CrossfadeState(dto.duration, isEnabled: dto.isEnabled);

  static LibraryState _toLibraryState(LibraryStateDto dto) =>
      LibraryState(dto.uri, isSaved: dto.isSaved, canSave: dto.canSave);

  static PlayerContext _toPlayerContext(PlayerContextDto dto) =>
      PlayerContext(dto.title, dto.subtitle, dto.type, dto.uri);

  static PlayerOptions _toPlayerOptions(PlayerOptionsDto dto) => PlayerOptions(
    _toRepeatMode(dto.repeatMode),
    isShuffling: dto.isShuffling,
  );

  static PlayerRestrictions _toPlayerRestrictions(PlayerRestrictionsDto dto) =>
      PlayerRestrictions(
        canSkipNext: dto.canSkipNext,
        canSkipPrevious: dto.canSkipPrevious,
        canRepeatTrack: dto.canRepeatTrack,
        canRepeatContext: dto.canRepeatContext,
        canToggleShuffle: dto.canToggleShuffle,
        canSeek: dto.canSeek,
      );

  static Track _toTrack(TrackDto dto) => Track(
    _toAlbum(dto.album),
    _toArtist(dto.artist),
    dto.artists.map(_toArtist).toList(),
    dto.duration,
    ImageUri(dto.imageUri),
    dto.name,
    dto.uri,
    dto.linkedFromUri,
    isEpisode: dto.isEpisode,
    isPodcast: dto.isPodcast,
  );

  static PlayerState _toPlayerState(PlayerStateDto dto) => PlayerState(
    dto.track != null ? _toTrack(dto.track!) : null,
    dto.playbackSpeed,
    dto.playbackPosition,
    _toPlayerOptions(dto.playbackOptions),
    _toPlayerRestrictions(dto.playbackRestrictions),
    isPaused: dto.isPaused,
  );

  static UserStatus _toUserStatus(UserStatusDto dto) =>
      UserStatus(dto.code, dto.shortMessage, dto.longMessage);

  static ContentTypeDto _toContentTypeDto(SpotifyContentType contentType) {
    switch (contentType) {
      case SpotifyContentType.defaultType:
        return ContentTypeDto.defaultType;
      case SpotifyContentType.navigation:
        return ContentTypeDto.navigation;
      case SpotifyContentType.fitness:
        return ContentTypeDto.fitness;
      case SpotifyContentType.automotive:
        return ContentTypeDto.automotive;
      case SpotifyContentType.wake:
        return ContentTypeDto.wake;
      case SpotifyContentType.sleep:
        return ContentTypeDto.sleep;
      case SpotifyContentType.gaming:
        return ContentTypeDto.gaming;
    }
  }

  static ContentItem _toContentItem(ContentItemDto dto) => ContentItem(
    id: dto.id,
    uri: dto.uri,
    imageUri: ImageUri(dto.imageUri),
    title: dto.title,
    subtitle: dto.subtitle,
    playable: dto.playable,
    hasChildren: dto.hasChildren,
    contentDescription: dto.contentDescription,
    isAvailableOffline: dto.isAvailableOffline,
  );

  static ContentItemDto _toContentItemDto(ContentItem item) => ContentItemDto(
    id: item.id,
    uri: item.uri,
    imageUri: item.imageUri.raw,
    title: item.title,
    subtitle: item.subtitle,
    playable: item.playable,
    hasChildren: item.hasChildren,
    contentDescription: item.contentDescription,
    isAvailableOffline: item.isAvailableOffline,
  );
}
