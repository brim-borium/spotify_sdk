import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';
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
  }) : _ownsTokenProvider = tokenProvider == null,
       _ownsHttpClient = httpClient == null,
       _ownsWebApiHttpClient = webApiHttpClient == null,
       _tokenProvider =
           tokenProvider ??
           SpotifyAuthClient(tokenStore: const BrowserSpotifyTokenStore()),
       _httpClient = httpClient ?? http.Client(),
       _logger = logger ?? Logger() {
    // Keep connectApiClient parameter for backwards compatibility with v5.0.0
    // callers while routing all REST calls through spotify_sdk_web_api.
    final _ = connectApiClient;
    _webApiHttpClient =
        webApiHttpClient ??
        SpotifyWebApiHttpClient(
          tokenProvider: _tokenProvider,
          inner: _httpClient,
          errorDomainResolver: resolveErrorDomain,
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
  static SpotifyErrorDomain resolveErrorDomain(Uri uri) {
    final path = uri.path;
    if (path.contains('/me/library')) {
      return SpotifyErrorDomain.library;
    }
    if (path == '/v1/me/player' || path == '/v1/me/player/devices') {
      return SpotifyErrorDomain.connection;
    }
    return SpotifyErrorDomain.playback;
  }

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

  String _requireDeviceId(String? deviceId) {
    if (deviceId == null || deviceId.isEmpty) {
      throw const SpotifyConnectionException(
        'Spotify player not connected!',
        code: 'errorConnection',
      );
    }
    return deviceId;
  }

  String _requireSpotifyUri(String spotifyUri) {
    final trimmed = spotifyUri.trim();
    if (trimmed.isEmpty) {
      throw const SpotifyLibraryException(
        'Spotify URI must not be empty',
        code: 'libraryError',
      );
    }
    return trimmed;
  }

  Future<T> _runPlayback<T>(
    String label,
    String code,
    Future<T> Function() action,
  ) async {
    try {
      return await action();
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

  /// Plays a given [uri] (track or context) on player device [deviceId].
  Future<void> play({required String? uri, required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    final hasUri = uri != null && uri.isNotEmpty;
    final body = StartAUsersPlaybackRequest(
      uris: hasUri && uri.contains(':track:') ? <String>[uri] : null,
      contextUri: hasUri && !uri.contains(':track:') ? uri : null,
    );
    await _runPlayback(
      'Play',
      'playError',
      () =>
          _playerApi.startAUsersPlayback(deviceId: activeDeviceId, body: body),
    );
  }

  /// Adds a given track [uri] to the playback queue on player
  /// device [deviceId].
  Future<void> queue({required String? uri, required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    await _runPlayback(
      'Queue',
      'queueError',
      () => _playerApi.addToQueue(uri: uri ?? '', deviceId: activeDeviceId),
    );
  }

  /// Pauses playback on player device [deviceId].
  Future<void> pause({required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    await _runPlayback(
      'Pause',
      'pauseError',
      () => _playerApi.pauseAUsersPlayback(deviceId: activeDeviceId),
    );
  }

  /// Resumes playback on player device [deviceId].
  Future<void> resume({required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    await _runPlayback(
      'Resume',
      'resumeError',
      () => _playerApi.startAUsersPlayback(deviceId: activeDeviceId),
    );
  }

  /// Seeks to a position in milliseconds on player device [deviceId].
  Future<void> seekTo({
    required int positionedMilliseconds,
    required String? deviceId,
  }) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    await _runPlayback(
      'Seek',
      'seekToError',
      () => _playerApi.seekToPositionInCurrentlyPlayingTrack(
        positionMs: positionedMilliseconds,
        deviceId: activeDeviceId,
      ),
    );
  }

  /// Skips to the next track on player device [deviceId].
  Future<void> skipNext({required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    await _runPlayback(
      'Skip next',
      'skipNextError',
      () => _playerApi.skipUsersPlaybackToNextTrack(deviceId: activeDeviceId),
    );
  }

  /// Skips to the previous track on player device [deviceId].
  Future<void> skipPrevious({required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    await _runPlayback(
      'Skip previous',
      'skipPreviousError',
      () =>
          _playerApi.skipUsersPlaybackToPreviousTrack(deviceId: activeDeviceId),
    );
  }

  /// Sets whether shuffle should be enabled for player device [deviceId].
  Future<void> setShuffle({
    required bool? shuffleEnabled,
    required String? deviceId,
  }) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    await _runPlayback(
      'Set shuffle',
      'setShuffleError',
      () => _playerApi.toggleShuffleForUsersPlayback(
        state: shuffleEnabled ?? true,
        deviceId: activeDeviceId,
      ),
    );
  }

  /// Sets the repeat mode for player device [deviceId].
  Future<void> setRepeatMode({
    required SpotifyRepeatMode? repeatMode,
    required String? deviceId,
  }) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    final state = switch (repeatMode) {
      SpotifyRepeatMode.context => 'context',
      SpotifyRepeatMode.track => 'track',
      SpotifyRepeatMode.off || null => 'off',
    };

    await _runPlayback(
      'Set repeat mode',
      'setRepeatModeError',
      () => _playerApi.setRepeatModeOnUsersPlayback(
        state: state,
        deviceId: activeDeviceId,
      ),
    );
  }

  /// Skips to a track at specified [trackIndex] in album/playlist or track
  /// list.
  Future<void> skipToIndex({
    required String spotifyUri,
    required int trackIndex,
    required String? deviceId,
  }) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    final isTrack = spotifyUri.contains(':track:');
    final body = StartAUsersPlaybackRequest(
      uris: isTrack ? <String>[spotifyUri] : null,
      contextUri: isTrack ? null : spotifyUri,
      offset: <String, Object?>{'position': trackIndex},
    );
    await _runPlayback(
      'Skip to index',
      'skipToIndexError',
      () =>
          _playerApi.startAUsersPlayback(deviceId: activeDeviceId, body: body),
    );
  }

  /// Switches playback to local web player device [deviceId].
  Future<void> switchToLocalDevice({required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    try {
      await _playerApi.transferAUsersPlayback(
        body: TransferAUsersPlaybackRequest(
          deviceIds: <String>[activeDeviceId],
        ),
      );
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyConnectionException(
        'Switch to local device failed: $e',
        code: 'errorConnection',
        cause: e,
      );
    }
  }

  /// Adds the given [spotifyUri] to the user's library via `/v1/me/library`.
  Future<void> addToLibrary({required String spotifyUri}) async {
    final uri = _requireSpotifyUri(spotifyUri);
    await _runLibrary(
      'Add to library',
      'addToLibraryError',
      () => _libraryApi.saveLibraryItems(uris: uri),
    );
  }

  /// Removes the given [spotifyUri] from the user's library via
  /// `/v1/me/library`.
  Future<void> removeFromLibrary({required String spotifyUri}) async {
    final uri = _requireSpotifyUri(spotifyUri);
    await _runLibrary(
      'Remove from library',
      'removeFromLibraryError',
      () => _libraryApi.removeLibraryItems(uris: uri),
    );
  }

  /// Gets the [LibraryState] for the given [spotifyUri] via
  /// `/v1/me/library/contains`.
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

/// Fetches artwork bytes from Spotify's public image CDN (`i.scdn.co`) or an
/// explicit HTTP(S) image URL.
Future<Uint8List?> fetchSpotifyArtworkImage({
  required http.Client httpClient,
  required ImageUri imageUri,
  required Logger logger,
}) async {
  final rawUri = imageUri.raw;
  if (rawUri.isEmpty) {
    return null;
  }

  final String imageUrl;
  if (rawUri.startsWith('http://') || rawUri.startsWith('https://')) {
    imageUrl = rawUri;
  } else if (rawUri.startsWith('spotify:image:')) {
    final imageHash = rawUri.split(':').last;
    imageUrl = 'https://i.scdn.co/image/$imageHash';
  } else {
    imageUrl = 'https://i.scdn.co/image/$rawUri';
  }

  try {
    final response = await httpClient.get(Uri.parse(imageUrl));
    if (response.statusCode == 200) {
      return response.bodyBytes;
    }
    return null;
  } on Object catch (e) {
    logger.e('Failed to fetch image: $e');
    return null;
  }
}
