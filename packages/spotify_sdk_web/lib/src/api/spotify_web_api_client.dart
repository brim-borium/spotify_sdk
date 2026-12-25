import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';
import 'package:spotify_sdk_web/src/auth/spotify_auth_session.dart';

/// Deep module managing all Spotify Web REST API endpoints.
///
/// Encapsulates authentication headers, URI parsing, endpoint URLs,
/// JSON deserialization, and HTTP exception handling using standard
/// [http.Client].
class SpotifyWebApiClient {
  /// Creates a [SpotifyWebApiClient].
  new({
    SpotifyAccessTokenProvider? authSession,
    http.Client? httpClient,
    Logger? logger,
  }) : _authSession = authSession ?? SpotifyAuthSession(),
       _httpClient = httpClient ?? http.Client(),
       _logger = logger ?? Logger() {
    _connectApiClient = SpotifyConnectApiClient(
      tokenProvider: _authSession,
      httpClient: _httpClient,
    );
  }

  final SpotifyAccessTokenProvider _authSession;
  final http.Client _httpClient;
  final Logger _logger;
  late final SpotifyConnectApiClient _connectApiClient;

  static const String _playerBaseUrl = 'https://api.spotify.com/v1/me/player';

  Future<Map<String, String>> _getAuthHeaders() async {
    final token = await _authSession.getValidAccessToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<http.Response> _sendRequest({
    required Future<http.Response> Function(Map<String, String> headers) send,
    required SpotifyErrorDomain domain,
    required SpotifyException Function(Exception e) onError,
  }) async {
    try {
      final headers = await _getAuthHeaders();
      final response = await send(headers);
      if (response.statusCode >= 400) {
        throw SpotifyException.fromHttpResponse(
          statusCode: response.statusCode,
          body: response.body,
          headers: response.headers,
          domain: domain,
        );
      }
      return response;
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw onError(e);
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

  /// Plays a given [uri] (track or context) on player device [deviceId].
  Future<void> play({required String? uri, required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    final body = <String, dynamic>{};
    if (uri != null && uri.isNotEmpty) {
      if (uri.contains(':track:')) {
        body['uris'] = [uri];
      } else {
        body['context_uri'] = uri;
      }
    }
    final url = Uri.parse('$_playerBaseUrl/play?device_id=$activeDeviceId');
    await _sendRequest(
      send: (headers) =>
          _httpClient.put(url, headers: headers, body: jsonEncode(body)),
      domain: SpotifyErrorDomain.playback,
      onError: (e) => SpotifyPlaybackException(
        'Play failed: $e',
        code: 'playError',
        cause: e,
      ),
    );
  }

  /// Adds a given track [uri] to the playback queue on player
  /// device [deviceId].
  Future<void> queue({required String? uri, required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    final url = Uri.parse(
      '$_playerBaseUrl/queue?uri=${Uri.encodeComponent(uri ?? '')}&device_id=$activeDeviceId',
    );
    await _sendRequest(
      send: (headers) => _httpClient.post(url, headers: headers),
      domain: SpotifyErrorDomain.playback,
      onError: (e) => SpotifyPlaybackException(
        'Queue failed: $e',
        code: 'queueError',
        cause: e,
      ),
    );
  }

  /// Pauses playback on player device [deviceId].
  Future<void> pause({required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    final url = Uri.parse('$_playerBaseUrl/pause?device_id=$activeDeviceId');
    await _sendRequest(
      send: (headers) => _httpClient.put(url, headers: headers),
      domain: SpotifyErrorDomain.playback,
      onError: (e) => SpotifyPlaybackException(
        'Pause failed: $e',
        code: 'pauseError',
        cause: e,
      ),
    );
  }

  /// Resumes playback on player device [deviceId].
  Future<void> resume({required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    final url = Uri.parse('$_playerBaseUrl/play?device_id=$activeDeviceId');
    await _sendRequest(
      send: (headers) => _httpClient.put(url, headers: headers),
      domain: SpotifyErrorDomain.playback,
      onError: (e) => SpotifyPlaybackException(
        'Resume failed: $e',
        code: 'resumeError',
        cause: e,
      ),
    );
  }

  /// Seeks to a position in milliseconds on player device [deviceId].
  Future<void> seekTo({
    required int positionedMilliseconds,
    required String? deviceId,
  }) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    final url = Uri.parse(
      '$_playerBaseUrl/seek?position_ms=$positionedMilliseconds&device_id=$activeDeviceId',
    );
    await _sendRequest(
      send: (headers) => _httpClient.put(url, headers: headers),
      domain: SpotifyErrorDomain.playback,
      onError: (e) => SpotifyPlaybackException(
        'Seek failed: $e',
        code: 'seekToError',
        cause: e,
      ),
    );
  }

  /// Skips to the next track on player device [deviceId].
  Future<void> skipNext({required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    final url = Uri.parse('$_playerBaseUrl/next?device_id=$activeDeviceId');
    await _sendRequest(
      send: (headers) => _httpClient.post(url, headers: headers),
      domain: SpotifyErrorDomain.playback,
      onError: (e) => SpotifyPlaybackException(
        'Skip next failed: $e',
        code: 'skipNextError',
        cause: e,
      ),
    );
  }

  /// Skips to the previous track on player device [deviceId].
  Future<void> skipPrevious({required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    final url = Uri.parse('$_playerBaseUrl/previous?device_id=$activeDeviceId');
    await _sendRequest(
      send: (headers) => _httpClient.post(url, headers: headers),
      domain: SpotifyErrorDomain.playback,
      onError: (e) => SpotifyPlaybackException(
        'Skip previous failed: $e',
        code: 'skipPreviousError',
        cause: e,
      ),
    );
  }

  /// Sets whether shuffle should be enabled for player device [deviceId].
  Future<void> setShuffle({
    required bool? shuffleEnabled,
    required String? deviceId,
  }) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    final state = (shuffleEnabled ?? true).toString();
    final url = Uri.parse(
      '$_playerBaseUrl/shuffle?state=$state&device_id=$activeDeviceId',
    );
    await _sendRequest(
      send: (headers) => _httpClient.put(url, headers: headers),
      domain: SpotifyErrorDomain.playback,
      onError: (e) => SpotifyPlaybackException(
        'Set shuffle failed: $e',
        code: 'setShuffleError',
        cause: e,
      ),
    );
  }

  /// Sets the repeat mode for player device [deviceId].
  Future<void> setRepeatMode({
    required SpotifyRepeatMode? repeatMode,
    required String? deviceId,
  }) async {
    final activeDeviceId = _requireDeviceId(deviceId);

    late String state;
    switch (repeatMode) {
      case SpotifyRepeatMode.context:
        state = 'context';
      case SpotifyRepeatMode.track:
        state = 'track';
      case SpotifyRepeatMode.off:
      case null:
        state = 'off';
    }

    final url = Uri.parse(
      '$_playerBaseUrl/repeat?state=$state&device_id=$activeDeviceId',
    );
    await _sendRequest(
      send: (headers) => _httpClient.put(url, headers: headers),
      domain: SpotifyErrorDomain.playback,
      onError: (e) => SpotifyPlaybackException(
        'Set repeat mode failed: $e',
        code: 'setRepeatModeError',
        cause: e,
      ),
    );
  }

  /// Skips to a track at specified [trackIndex] in album/playlist or track list.
  Future<void> skipToIndex({
    required String spotifyUri,
    required int trackIndex,
    required String? deviceId,
  }) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    final body = <String, dynamic>{
      if (spotifyUri.contains(':track:'))
        'uris': [spotifyUri]
      else
        'context_uri': spotifyUri,
      'offset': {'position': trackIndex},
    };
    final url = Uri.parse('$_playerBaseUrl/play?device_id=$activeDeviceId');
    await _sendRequest(
      send: (headers) =>
          _httpClient.put(url, headers: headers, body: jsonEncode(body)),
      domain: SpotifyErrorDomain.playback,
      onError: (e) => SpotifyPlaybackException(
        'Skip to index failed: $e',
        code: 'skipToIndexError',
        cause: e,
      ),
    );
  }

  /// Switches playback to local web player device [deviceId].
  Future<void> switchToLocalDevice({required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    final url = Uri.parse(_playerBaseUrl);
    await _sendRequest(
      send: (headers) => _httpClient.put(
        url,
        headers: headers,
        body: jsonEncode({
          'device_ids': [activeDeviceId],
        }),
      ),
      domain: SpotifyErrorDomain.connection,
      onError: (e) => SpotifyConnectionException(
        'Switch to local device failed: $e',
        code: 'errorConnection',
        cause: e,
      ),
    );
  }

  /// Gets the user's available Spotify Connect devices via
  /// `GET /v1/me/player/devices`.
  Future<List<SpotifyDevice>> getAvailableDevices() =>
      _connectApiClient.getAvailableDevices();

  /// Transfers playback to [deviceId] via `PUT /v1/me/player`.
  Future<void> transferPlayback(String deviceId, {bool play = false}) =>
      _connectApiClient.transferPlayback(deviceId, play: play);

  /// Gets the active Spotify Connect device volume (`0.0`..`1.0`) via
  /// `GET /v1/me/player/devices`.
  Future<double?> getVolume() => _connectApiClient.getVolume();

  /// Sets playback volume (`0.0`..`1.0`) via `PUT /v1/me/player/volume`.
  Future<void> setVolume(double volume, {String? deviceId}) =>
      _connectApiClient.setVolume(volume, deviceId: deviceId);

  /// Gets the user's current playback queue via `GET /v1/me/player/queue`.
  Future<PlaybackQueue> getQueue() => _connectApiClient.getQueue();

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

  /// Adds the given [spotifyUri] to the user's library via `/v1/me/library`.
  ///
  /// Supports tracks, albums, episodes, shows, audiobooks, artists, users,
  /// and playlists using full `spotify:<type>:<id>` URIs.
  Future<void> addToLibrary({required String spotifyUri}) async {
    final uri = _requireSpotifyUri(spotifyUri);
    final url = Uri.https('api.spotify.com', '/v1/me/library', {'uris': uri});
    await _sendRequest(
      send: (headers) => _httpClient.put(url, headers: headers),
      domain: SpotifyErrorDomain.library,
      onError: (e) => SpotifyLibraryException(
        'Add to library failed: $e',
        code: 'addToLibraryError',
        cause: e,
      ),
    );
  }

  /// Removes the given [spotifyUri] from the user's library via
  /// `/v1/me/library`.
  Future<void> removeFromLibrary({required String spotifyUri}) async {
    final uri = _requireSpotifyUri(spotifyUri);
    final url = Uri.https('api.spotify.com', '/v1/me/library', {'uris': uri});
    await _sendRequest(
      send: (headers) => _httpClient.delete(url, headers: headers),
      domain: SpotifyErrorDomain.library,
      onError: (e) => SpotifyLibraryException(
        'Remove from library failed: $e',
        code: 'removeFromLibraryError',
        cause: e,
      ),
    );
  }

  /// Gets the [LibraryState] for the given [spotifyUri] via
  /// `/v1/me/library/contains`.
  Future<LibraryState?> getLibraryState({required String spotifyUri}) async {
    final uri = _requireSpotifyUri(spotifyUri);
    final url = Uri.https('api.spotify.com', '/v1/me/library/contains', {
      'uris': uri,
    });
    final response = await _sendRequest(
      send: (headers) => _httpClient.get(url, headers: headers),
      domain: SpotifyErrorDomain.library,
      onError: (e) => SpotifyLibraryException(
        'Get library state failed: $e',
        code: 'getLibraryStateError',
        cause: e,
      ),
    );
    try {
      final dynamic parsed = jsonDecode(response.body);
      final isSaved = parsed is List && parsed.isNotEmpty && parsed[0] == true;
      return LibraryState(uri, isSaved: isSaved, canSave: true);
    } on Exception catch (e) {
      throw SpotifyLibraryException(
        'Get library state failed: $e',
        code: 'getLibraryStateError',
        cause: e,
      );
    }
  }

  /// Gets raw image byte buffer for the specified [imageUri].
  Future<Uint8List?> getImage({
    required ImageUri imageUri,
    ImageDimension dimension = ImageDimension.medium,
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
      final response = await _httpClient.get(Uri.parse(imageUrl));
      if (response.statusCode == 200) {
        return response.bodyBytes;
      }
      return null;
    } on Object catch (e) {
      _logger.e('Failed to fetch image: $e');
      return null;
    }
  }
}
