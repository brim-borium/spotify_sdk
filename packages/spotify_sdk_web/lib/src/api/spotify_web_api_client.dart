import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';
import 'package:spotify_sdk_web/src/api/spotify_web_api_helpers.dart';
import 'package:spotify_sdk_web_api/library.dart';
import 'package:spotify_sdk_web_api/player.dart';

/// Legacy wrapper around Spotify Web REST API player and library endpoints.
///
/// Deprecated: use modular [PlayerApi] (`package:spotify_sdk_web_api/player.dart`)
/// and [LibraryApi] (`package:spotify_sdk_web_api/library.dart`) with
/// [SpotifyWebApiHttpClient] instead.
// Deprecation introduced for the v5.1.0 minor release (tracked for v6.0.0
// removal in #328) while workspace version is still at 5.0.0-rc.0.
// ignore: remove_deprecations_in_breaking_versions
@Deprecated(
  'Use PlayerApi and LibraryApi from package:spotify_sdk_web_api instead. '
  'Will be removed in v6.0.0.',
)
class SpotifyWebApiClient {
  /// Creates a [SpotifyWebApiClient].
  ///
  /// Deprecated: use modular [PlayerApi] (`package:spotify_sdk_web_api/player.dart`)
  /// and [LibraryApi] (`package:spotify_sdk_web_api/library.dart`) with
  /// [SpotifyWebApiHttpClient] instead. Will be removed in `v6.0.0`.
  ///
  /// Call [close] when disposing an instance that allocated its own internal
  /// [http.Client], [SpotifyWebApiHttpClient], or [SpotifyAuthClient].
  // ignore: remove_deprecations_in_breaking_versions
  @Deprecated(
    'Use PlayerApi and LibraryApi from package:spotify_sdk_web_api instead. '
    'Will be removed in v6.0.0.',
  )
  new({
    SpotifyAccessTokenProvider? tokenProvider,
    http.Client? httpClient,
    SpotifyConnectApiClient? connectApiClient,
    SpotifyWebApiHttpClient? webApiHttpClient,
    PlayerApi? playerApi,
    LibraryApi? libraryApi,
    Future<void> Function(Duration duration)? retryDelay,
    Logger? logger,
  }) : _ownsTokenProvider = tokenProvider == null && connectApiClient == null,
       _ownsHttpClient = httpClient == null,
       _ownsWebApiHttpClient =
           webApiHttpClient == null && connectApiClient == null,
       _tokenProvider =
           tokenProvider ??
           connectApiClient?.tokenProvider ??
           SpotifyAuthClient(tokenStore: const BrowserSpotifyTokenStore()),
       _httpClient = httpClient ?? http.Client(),
       _logger = logger ?? Logger() {
    _webApiHttpClient =
        webApiHttpClient ??
        connectApiClient?.httpClient ??
        SpotifyWebApiHttpClient(
          tokenProvider: _tokenProvider,
          inner: _httpClient,
          errorDomainResolver: resolveErrorDomain,
          delay: retryDelay,
        );
    _playerApi =
        playerApi ??
        connectApiClient?.playerApi ??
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
  }

  final bool _ownsTokenProvider;
  final bool _ownsHttpClient;
  final bool _ownsWebApiHttpClient;
  final SpotifyAccessTokenProvider _tokenProvider;
  final http.Client _httpClient;
  final Logger _logger;
  late final SpotifyWebApiHttpClient _webApiHttpClient;
  late final PlayerApi _playerApi;
  late final LibraryApi _libraryApi;

  /// Resolves the [SpotifyErrorDomain] for Web player and library REST paths.
  static SpotifyErrorDomain resolveErrorDomain(Uri uri) =>
      SpotifyWebApiBase.inferErrorDomain(uri);

  /// Closes any [http.Client], [SpotifyWebApiHttpClient], or
  /// [SpotifyAuthClient] allocated internally by this client.
  ///
  /// Externally supplied clients are left open for the caller to manage.
  void close() {
    if (_ownsWebApiHttpClient) {
      _webApiHttpClient.close();
    }
    if (_ownsHttpClient) {
      _httpClient.close();
    }
    if (_ownsTokenProvider && _tokenProvider is SpotifyAuthClient) {
      _tokenProvider.close();
    }
  }

  /// Plays a given [uri] (track or context) on player device [deviceId].
  Future<void> play({required String? uri, required String? deviceId}) =>
      webPlay(
        playerApi: _playerApi,
        spotifyUri: uri,
        deviceId: requireConnectedDeviceId(deviceId),
      );

  /// Adds a given track [uri] to the playback queue on player
  /// device [deviceId].
  Future<void> queue({required String? uri, required String? deviceId}) =>
      webQueue(
        playerApi: _playerApi,
        spotifyUri: uri ?? '',
        deviceId: requireConnectedDeviceId(deviceId),
      );

  /// Pauses playback on player device [deviceId].
  Future<void> pause({required String? deviceId}) => webPause(
    playerApi: _playerApi,
    deviceId: requireConnectedDeviceId(deviceId),
  );

  /// Resumes playback on player device [deviceId].
  Future<void> resume({required String? deviceId}) => webResume(
    playerApi: _playerApi,
    deviceId: requireConnectedDeviceId(deviceId),
  );

  /// Seeks to a position in milliseconds on player device [deviceId].
  Future<void> seekTo({
    required int positionedMilliseconds,
    required String? deviceId,
  }) => webSeekTo(
    playerApi: _playerApi,
    positionedMilliseconds: positionedMilliseconds,
    deviceId: requireConnectedDeviceId(deviceId),
  );

  /// Skips to the next track on player device [deviceId].
  Future<void> skipNext({required String? deviceId}) => webSkipNext(
    playerApi: _playerApi,
    deviceId: requireConnectedDeviceId(deviceId),
  );

  /// Skips to the previous track on player device [deviceId].
  Future<void> skipPrevious({required String? deviceId}) => webSkipPrevious(
    playerApi: _playerApi,
    deviceId: requireConnectedDeviceId(deviceId),
  );

  /// Sets whether shuffle should be enabled for player device [deviceId].
  Future<void> setShuffle({
    required bool? shuffleEnabled,
    required String? deviceId,
  }) => webSetShuffle(
    playerApi: _playerApi,
    shuffle: shuffleEnabled ?? true,
    deviceId: requireConnectedDeviceId(deviceId),
  );

  /// Sets the repeat mode for player device [deviceId].
  Future<void> setRepeatMode({
    required SpotifyRepeatMode? repeatMode,
    required String? deviceId,
  }) => webSetRepeatMode(
    playerApi: _playerApi,
    repeatMode: repeatMode,
    deviceId: requireConnectedDeviceId(deviceId),
  );

  /// Skips to a track at specified [trackIndex] in album/playlist or track
  /// list.
  Future<void> skipToIndex({
    required String spotifyUri,
    required int trackIndex,
    required String? deviceId,
  }) => webSkipToIndex(
    playerApi: _playerApi,
    spotifyUri: spotifyUri,
    trackIndex: trackIndex,
    deviceId: requireConnectedDeviceId(deviceId),
  );

  /// Switches playback to local web player device [deviceId].
  Future<void> switchToLocalDevice({required String? deviceId}) =>
      webSwitchToLocalDevice(
        playerApi: _playerApi,
        deviceId: requireConnectedDeviceId(deviceId),
      );

  /// Adds the given [spotifyUri] to the user's library via `/v1/me/library`.
  Future<void> addToLibrary({required String spotifyUri}) =>
      webAddToLibrary(libraryApi: _libraryApi, spotifyUri: spotifyUri);

  /// Removes the given [spotifyUri] from the user's library via
  /// `/v1/me/library`.
  Future<void> removeFromLibrary({required String spotifyUri}) =>
      webRemoveFromLibrary(libraryApi: _libraryApi, spotifyUri: spotifyUri);

  /// Gets the [LibraryState] for the given [spotifyUri] via
  /// `/v1/me/library/contains`.
  Future<LibraryState?> getLibraryState({required String spotifyUri}) =>
      fetchWebLibraryState(libraryApi: _libraryApi, spotifyUri: spotifyUri);

  /// Gets raw image byte buffer for the specified [imageUri].
  Future<Uint8List?> getImage({
    required ImageUri imageUri,
    ImageDimension dimension = ImageDimension.medium,
  }) => fetchSpotifyArtworkImage(
    httpClient: _httpClient,
    imageUri: imageUri,
    logger: _logger,
  );
}
