import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:spotify_sdk_platform_interface/models/album.dart';
import 'package:spotify_sdk_platform_interface/models/artist.dart';
import 'package:spotify_sdk_platform_interface/models/image_uri.dart';
import 'package:spotify_sdk_platform_interface/models/playback_queue.dart';
import 'package:spotify_sdk_platform_interface/models/spotify_device.dart';
import 'package:spotify_sdk_platform_interface/models/track.dart';

/// Shared pure-Dart client for Spotify Connect & Player Web API endpoints
/// (`GET /v1/me/player/devices`, `PUT /v1/me/player`,
/// `PUT /v1/me/player/volume`, and `GET /v1/me/player/queue`).
///
/// Reused across Android, iOS, and Web using any [SpotifyAccessTokenProvider]
/// (such as the serverless PKCE session from `spotify_sdk_auth`).
class SpotifyConnectApiClient {
  /// Creates a [SpotifyConnectApiClient].
  new({required this.tokenProvider, http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client(),
      _ownsHttpClient = httpClient == null;

  /// Token provider supplying valid Spotify OAuth bearer tokens.
  final SpotifyAccessTokenProvider tokenProvider;
  final http.Client _httpClient;
  final bool _ownsHttpClient;

  static const String _apiHost = 'api.spotify.com';

  Future<Map<String, String>> _getAuthHeaders() async {
    final token = await tokenProvider.getValidAccessToken();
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

  /// Fetches the user's available Spotify Connect devices via
  /// `GET /v1/me/player/devices`.
  ///
  /// Requires the `user-read-playback-state` OAuth scope.
  Future<List<SpotifyDevice>> getAvailableDevices() async {
    final url = Uri.https(_apiHost, '/v1/me/player/devices');
    final response = await _sendRequest(
      send: (headers) => _httpClient.get(url, headers: headers),
      domain: SpotifyErrorDomain.connection,
      onError: (e) => SpotifyConnectionException(
        'Get available devices failed: $e',
        code: 'getAvailableDevicesError',
        cause: e,
      ),
    );

    if (response.statusCode == 204 || response.body.trim().isEmpty) {
      return const [];
    }

    try {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Expected JSON object from devices API.');
      }
      final dynamic rawDevices = decoded['devices'];
      if (rawDevices is! List) {
        return const [];
      }
      return rawDevices
          .whereType<Map<String, dynamic>>()
          .map(SpotifyDevice.fromJson)
          .toList();
    } on Exception catch (e) {
      throw SpotifyConnectionException(
        'Failed to parse available devices: $e',
        code: 'getAvailableDevicesError',
        cause: e,
      );
    }
  }

  /// Transfers playback to the target Spotify Connect [deviceId] via
  /// `PUT /v1/me/player`.
  ///
  /// When [play] is `true`, playback starts immediately on the target device;
  /// when `false`, the current playback state (playing or paused) is preserved.
  ///
  /// Requires the `user-modify-playback-state` OAuth scope.
  Future<void> transferPlayback(String deviceId, {bool play = false}) async {
    final trimmedId = deviceId.trim();
    if (trimmedId.isEmpty) {
      throw const SpotifyConnectionException(
        'Device ID must not be empty.',
        code: 'transferPlaybackError',
      );
    }

    final url = Uri.https(_apiHost, '/v1/me/player');
    await _sendRequest(
      send: (headers) => _httpClient.put(
        url,
        headers: headers,
        body: jsonEncode({
          'device_ids': [trimmedId],
          'play': play,
        }),
      ),
      domain: SpotifyErrorDomain.connection,
      onError: (e) => SpotifyConnectionException(
        'Transfer playback failed: $e',
        code: 'transferPlaybackError',
        cause: e,
      ),
    );
  }

  /// Gets the current volume (`0.0`..`1.0`) of the active Spotify Connect
  /// device, or `null` if no active device reports a volume percentage.
  ///
  /// Backed by `GET /v1/me/player/devices` and requires the
  /// `user-read-playback-state` OAuth scope.
  Future<double?> getVolume() async {
    final devices = await getAvailableDevices();
    for (final device in devices) {
      if (device.isActive) {
        final percent = device.volumePercent;
        if (percent == null) {
          return null;
        }
        return (percent / 100.0).clamp(0.0, 1.0);
      }
    }
    return null;
  }

  /// Sets the playback volume (`0.0`..`1.0`) on the active device (or optional
  /// target [deviceId]) via `PUT /v1/me/player/volume`.
  ///
  /// Requires the `user-modify-playback-state` OAuth scope.
  Future<void> setVolume(double volume, {String? deviceId}) async {
    if (!volume.isFinite || volume < 0.0 || volume > 1.0) {
      throw const SpotifyPlaybackException(
        'Volume must be a finite value between 0.0 and 1.0.',
        code: 'setVolumeError',
      );
    }

    final volumePercent = (volume * 100).round().clamp(0, 100);
    final queryParams = <String, String>{
      'volume_percent': '$volumePercent',
      if (deviceId != null && deviceId.trim().isNotEmpty)
        'device_id': deviceId.trim(),
    };
    final url = Uri.https(_apiHost, '/v1/me/player/volume', queryParams);
    await _sendRequest(
      send: (headers) => _httpClient.put(url, headers: headers),
      domain: SpotifyErrorDomain.playback,
      onError: (e) => SpotifyPlaybackException(
        'Set volume failed: $e',
        code: 'setVolumeError',
        cause: e,
      ),
    );
  }

  /// Fetches the user's current playback queue via `GET /v1/me/player/queue`.
  ///
  /// Requires the `user-read-currently-playing` or `user-read-playback-state`
  /// OAuth scope.
  Future<PlaybackQueue> getQueue() async {
    final url = Uri.https(_apiHost, '/v1/me/player/queue');
    final response = await _sendRequest(
      send: (headers) => _httpClient.get(url, headers: headers),
      domain: SpotifyErrorDomain.playback,
      onError: (e) => SpotifyPlaybackException(
        'Get queue failed: $e',
        code: 'getQueueError',
        cause: e,
      ),
    );

    if (response.statusCode == 204 || response.body.trim().isEmpty) {
      return PlaybackQueue();
    }

    try {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Expected JSON object from queue API.');
      }

      final dynamic rawCurrent = decoded['currently_playing'];
      final currentlyPlaying = rawCurrent is Map<String, dynamic>
          ? parseWebApiTrack(rawCurrent)
          : null;

      final dynamic rawQueue = decoded['queue'];
      final upcoming = rawQueue is List
          ? rawQueue
                .whereType<Map<String, dynamic>>()
                .map(parseWebApiTrack)
                .toList()
          : const <Track>[];

      return PlaybackQueue(currentlyPlaying: currentlyPlaying, queue: upcoming);
    } on Exception catch (e) {
      throw SpotifyPlaybackException(
        'Failed to parse playback queue: $e',
        code: 'getQueueError',
        cause: e,
      );
    }
  }

  /// Parses a Spotify Web API `TrackObject` or `EpisodeObject` JSON map into a
  /// domain [Track].
  static Track parseWebApiTrack(Map<String, dynamic> json) {
    final type = json['type']?.toString();
    final isEpisode = type == 'episode' || json['is_episode'] == true;
    final isPodcast = isEpisode || json['is_podcast'] == true;

    final albumMap = json['album'] is Map<String, dynamic>
        ? json['album'] as Map<String, dynamic>
        : null;
    final showMap = json['show'] is Map<String, dynamic>
        ? json['show'] as Map<String, dynamic>
        : null;

    final Album album;
    if (albumMap != null) {
      album = Album(albumMap['name']?.toString(), albumMap['uri']?.toString());
    } else if (showMap != null) {
      album = Album(showMap['name']?.toString(), showMap['uri']?.toString());
    } else {
      album = Album(null, null);
    }

    final artists = <Artist>[];
    final dynamic rawArtists = json['artists'];
    if (rawArtists is List) {
      for (final item in rawArtists.whereType<Map<String, dynamic>>()) {
        artists.add(Artist(item['name']?.toString(), item['uri']?.toString()));
      }
    } else if (showMap != null) {
      artists.add(
        Artist(
          showMap['publisher']?.toString() ?? showMap['name']?.toString(),
          showMap['uri']?.toString(),
        ),
      );
    } else if (json['artist'] is Map<String, dynamic>) {
      final artistMap = json['artist'] as Map<String, dynamic>;
      artists.add(
        Artist(artistMap['name']?.toString(), artistMap['uri']?.toString()),
      );
    }
    final primaryArtist = artists.isNotEmpty
        ? artists.first
        : Artist(null, null);

    final imageUrl =
        _extractImageUrl(json['image_id']) ??
        _extractImageUrl(json['imageUri']) ??
        _extractFirstImageFromList(json['images']) ??
        _extractFirstImageFromList(albumMap?['images']) ??
        _extractFirstImageFromList(showMap?['images']) ??
        '';

    final duration =
        (json['duration_ms'] as num?)?.toInt() ??
        (json['duration'] as num?)?.toInt() ??
        0;

    final linkedFromMap = json['linked_from'] is Map<String, dynamic>
        ? json['linked_from'] as Map<String, dynamic>
        : null;
    final linkedFromUri =
        linkedFromMap?['uri']?.toString() ??
        json['linked_from_uri']?.toString();

    return Track(
      album,
      primaryArtist,
      artists,
      duration,
      ImageUri(imageUrl),
      json['name']?.toString() ?? '',
      json['uri']?.toString() ?? '',
      linkedFromUri,
      isEpisode: isEpisode,
      isPodcast: isPodcast,
    );
  }

  static String? _extractImageUrl(dynamic value) {
    if (value is String && value.isNotEmpty) {
      return value;
    }
    if (value is Map<String, dynamic>) {
      final raw = value['raw']?.toString();
      if (raw != null && raw.isNotEmpty) {
        return raw;
      }
    }
    return null;
  }

  static String? _extractFirstImageFromList(dynamic value) {
    if (value is! List) {
      return null;
    }
    for (final entry in value.whereType<Map<String, dynamic>>()) {
      final url = entry['url']?.toString();
      if (url != null && url.isNotEmpty) {
        return url;
      }
    }
    return null;
  }

  /// Releases the underlying HTTP client if owned by this instance.
  void close() {
    if (_ownsHttpClient) {
      _httpClient.close();
    }
  }
}
