import 'dart:convert';
import 'dart:developer';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';
import 'package:spotify_sdk_web/src/auth/spotify_auth_session.dart';

/// Deep module managing all Spotify Web REST API endpoints.
///
/// Encapsulates authentication headers, URI parsing, endpoint URLs,
/// JSON deserialization, and HTTP exception handling using standard
/// [http.Client].
class SpotifyWebApiClient {
  /// Creates a [SpotifyWebApiClient].
  new({SpotifyAuthSession? authSession, http.Client? httpClient})
    : _authSession = authSession ?? SpotifyAuthSession(),
      _httpClient = httpClient ?? http.Client();

  final SpotifyAuthSession _authSession;
  final http.Client _httpClient;

  static const String _playerBaseUrl = 'https://api.spotify.com/v1/me/player';

  Future<Map<String, String>> _getAuthHeaders() async {
    final token = await _authSession.getValidToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  void _throwIfErrorResponse(
    http.Response response, {
    required String operation,
  }) {
    if (response.statusCode >= 400) {
      throw SpotifyException.fromHttpResponse(
        statusCode: response.statusCode,
        body: response.body,
        headers: response.headers,
        operation: operation,
      );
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
    try {
      final headers = await _getAuthHeaders();
      final body = <String, dynamic>{};
      if (uri != null && uri.isNotEmpty) {
        if (uri.contains(':track:')) {
          body['uris'] = [uri];
        } else {
          body['context_uri'] = uri;
        }
      }

      final url = Uri.parse('$_playerBaseUrl/play?device_id=$activeDeviceId');
      final response = await _httpClient.put(
        url,
        headers: headers,
        body: jsonEncode(body),
      );

      _throwIfErrorResponse(response, operation: 'playback');
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyPlaybackException(
        'Play failed: $e',
        code: 'playError',
        cause: e,
      );
    }
  }

  /// Adds a given track [uri] to the playback queue on player
  /// device [deviceId].
  Future<void> queue({required String? uri, required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    try {
      final headers = await _getAuthHeaders();
      final url = Uri.parse(
        '$_playerBaseUrl/queue?uri=${Uri.encodeComponent(uri ?? '')}&device_id=$activeDeviceId',
      );
      final response = await _httpClient.post(url, headers: headers);

      _throwIfErrorResponse(response, operation: 'playback');
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyPlaybackException(
        'Queue failed: $e',
        code: 'queueError',
        cause: e,
      );
    }
  }

  /// Pauses playback on player device [deviceId].
  Future<void> pause({required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    try {
      final headers = await _getAuthHeaders();
      final url = Uri.parse('$_playerBaseUrl/pause?device_id=$activeDeviceId');
      final response = await _httpClient.put(url, headers: headers);
      _throwIfErrorResponse(response, operation: 'playback');
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyPlaybackException(
        'Pause failed: $e',
        code: 'pauseError',
        cause: e,
      );
    }
  }

  /// Resumes playback on player device [deviceId].
  Future<void> resume({required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    try {
      final headers = await _getAuthHeaders();
      final url = Uri.parse('$_playerBaseUrl/play?device_id=$activeDeviceId');
      final response = await _httpClient.put(url, headers: headers);
      _throwIfErrorResponse(response, operation: 'playback');
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyPlaybackException(
        'Resume failed: $e',
        code: 'resumeError',
        cause: e,
      );
    }
  }

  /// Seeks to a position in milliseconds on player device [deviceId].
  Future<void> seekTo({
    required int positionedMilliseconds,
    required String? deviceId,
  }) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    try {
      final headers = await _getAuthHeaders();
      final url = Uri.parse(
        '$_playerBaseUrl/seek?position_ms=$positionedMilliseconds&device_id=$activeDeviceId',
      );
      final response = await _httpClient.put(url, headers: headers);
      _throwIfErrorResponse(response, operation: 'playback');
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyPlaybackException(
        'Seek failed: $e',
        code: 'seekToError',
        cause: e,
      );
    }
  }

  /// Skips to the next track on player device [deviceId].
  Future<void> skipNext({required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    try {
      final headers = await _getAuthHeaders();
      final url = Uri.parse('$_playerBaseUrl/next?device_id=$activeDeviceId');
      final response = await _httpClient.post(url, headers: headers);
      _throwIfErrorResponse(response, operation: 'playback');
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyPlaybackException(
        'Skip next failed: $e',
        code: 'skipNextError',
        cause: e,
      );
    }
  }

  /// Skips to the previous track on player device [deviceId].
  Future<void> skipPrevious({required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    try {
      final headers = await _getAuthHeaders();
      final url = Uri.parse(
        '$_playerBaseUrl/previous?device_id=$activeDeviceId',
      );
      final response = await _httpClient.post(url, headers: headers);
      _throwIfErrorResponse(response, operation: 'playback');
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyPlaybackException(
        'Skip previous failed: $e',
        code: 'skipPreviousError',
        cause: e,
      );
    }
  }

  /// Sets whether shuffle should be enabled for player device [deviceId].
  Future<void> setShuffle({
    required bool? shuffleEnabled,
    required String? deviceId,
  }) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    try {
      final headers = await _getAuthHeaders();
      final state = (shuffleEnabled ?? true).toString();
      final url = Uri.parse(
        '$_playerBaseUrl/shuffle?state=$state&device_id=$activeDeviceId',
      );
      final response = await _httpClient.put(url, headers: headers);

      _throwIfErrorResponse(response, operation: 'playback');
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyPlaybackException(
        'Set shuffle failed: $e',
        code: 'setShuffleError',
        cause: e,
      );
    }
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

    try {
      final headers = await _getAuthHeaders();
      final url = Uri.parse(
        '$_playerBaseUrl/repeat?state=$state&device_id=$activeDeviceId',
      );
      final response = await _httpClient.put(url, headers: headers);

      _throwIfErrorResponse(response, operation: 'playback');
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyPlaybackException(
        'Set repeat mode failed: $e',
        code: 'setRepeatModeError',
        cause: e,
      );
    }
  }

  /// Skips to a track at specified [trackIndex] in album/playlist or track list.
  Future<void> skipToIndex({
    required String spotifyUri,
    required int trackIndex,
    required String? deviceId,
  }) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    try {
      final headers = await _getAuthHeaders();
      final body = <String, dynamic>{
        if (spotifyUri.contains(':track:'))
          'uris': [spotifyUri]
        else
          'context_uri': spotifyUri,
        'offset': {'position': trackIndex},
      };

      final url = Uri.parse('$_playerBaseUrl/play?device_id=$activeDeviceId');
      final response = await _httpClient.put(
        url,
        headers: headers,
        body: jsonEncode(body),
      );

      _throwIfErrorResponse(response, operation: 'playback');
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyPlaybackException(
        'Skip to index failed: $e',
        code: 'skipToIndexError',
        cause: e,
      );
    }
  }

  /// Switches playback to local web player device [deviceId].
  Future<void> switchToLocalDevice({required String? deviceId}) async {
    final activeDeviceId = _requireDeviceId(deviceId);
    try {
      final headers = await _getAuthHeaders();
      final url = Uri.parse(_playerBaseUrl);
      final response = await _httpClient.put(
        url,
        headers: headers,
        body: jsonEncode({
          'device_ids': [activeDeviceId],
        }),
      );

      _throwIfErrorResponse(response, operation: 'connection');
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
    try {
      final headers = await _getAuthHeaders();
      final url = Uri.https('api.spotify.com', '/v1/me/library', {'uris': uri});
      final response = await _httpClient.put(url, headers: headers);
      _throwIfErrorResponse(response, operation: 'library');
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyLibraryException(
        'Add to library failed: $e',
        code: 'addToLibraryError',
        cause: e,
      );
    }
  }

  /// Removes the given [spotifyUri] from the user's library via
  /// `/v1/me/library`.
  Future<void> removeFromLibrary({required String spotifyUri}) async {
    final uri = _requireSpotifyUri(spotifyUri);
    try {
      final headers = await _getAuthHeaders();
      final url = Uri.https('api.spotify.com', '/v1/me/library', {'uris': uri});
      final response = await _httpClient.delete(url, headers: headers);
      _throwIfErrorResponse(response, operation: 'library');
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyLibraryException(
        'Remove from library failed: $e',
        code: 'removeFromLibraryError',
        cause: e,
      );
    }
  }

  /// Gets the [LibraryState] for the given [spotifyUri] via
  /// `/v1/me/library/contains`.
  Future<LibraryState?> getLibraryState({required String spotifyUri}) async {
    final uri = _requireSpotifyUri(spotifyUri);
    try {
      final headers = await _getAuthHeaders();
      final url = Uri.https('api.spotify.com', '/v1/me/library/contains', {
        'uris': uri,
      });
      final response = await _httpClient.get(url, headers: headers);
      _throwIfErrorResponse(response, operation: 'library');
      final dynamic parsed = jsonDecode(response.body);
      final isSaved = parsed is List && parsed.isNotEmpty && parsed[0] == true;
      return LibraryState(uri, isSaved: isSaved, canSave: true);
    } on SpotifyException {
      rethrow;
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
      log('Failed to fetch image: $e');
      return null;
    }
  }
}
