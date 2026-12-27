import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_platform_interface/models/playback_queue.dart';
import 'package:spotify_sdk_platform_interface/models/spotify_device.dart';
import 'package:spotify_sdk_platform_interface/models/track.dart';
import 'package:spotify_sdk_web_api/player.dart';

/// Shared pure-Dart client for Spotify Connect & Player Web API endpoints
/// (`GET /v1/me/player/devices`, `PUT /v1/me/player`,
/// `PUT /v1/me/player/volume`, and `GET /v1/me/player/queue`).
///
/// Powered by `spotify_sdk_web_api`'s modular [PlayerApi] and
/// [SpotifyWebApiHttpClient], giving Android, iOS, and Web Connect calls
/// automatic single-flight `401` token refresh retry, HTTP `429` `Retry-After`
/// backoff, and immediate `QUOTA_EXCEEDED` error surfacing.
class SpotifyConnectApiClient {
  /// Creates a [SpotifyConnectApiClient].
  ///
  /// Supply [httpClient] to inject a custom underlying [http.Client] (for
  /// example in unit tests), or supply a preconfigured [webApiHttpClient] /
  /// [playerApi] to share transport across clients.
  new({
    required this.tokenProvider,
    http.Client? httpClient,
    SpotifyWebApiHttpClient? webApiHttpClient,
    PlayerApi? playerApi,
    Future<void> Function(Duration duration)? retryDelay,
  }) : _ownsWebApiHttpClient = webApiHttpClient == null,
       _hasCustomPlayerApi = playerApi != null {
    _webApiHttpClient =
        webApiHttpClient ??
        SpotifyWebApiHttpClient(
          tokenProvider: tokenProvider,
          inner: httpClient,
          errorDomainResolver: _resolveErrorDomain,
          delay: retryDelay,
        );
    _playerApi =
        playerApi ??
        PlayerApi(
          _webApiHttpClient,
          baseUrl: SpotifyWebApiHttpClient.defaultBaseUri,
        );
  }

  /// Token provider supplying valid Spotify OAuth bearer tokens.
  final SpotifyAccessTokenProvider tokenProvider;
  late final SpotifyWebApiHttpClient _webApiHttpClient;
  late final PlayerApi _playerApi;
  final bool _ownsWebApiHttpClient;
  final bool _hasCustomPlayerApi;

  /// The authenticated [SpotifyWebApiHttpClient] backing Connect requests.
  SpotifyWebApiHttpClient get httpClient => _webApiHttpClient;

  /// The modular [PlayerApi] backing Connect playback endpoints.
  PlayerApi get playerApi => _playerApi;

  static SpotifyErrorDomain _resolveErrorDomain(Uri uri) {
    final path = uri.path;
    if (path == '/v1/me/player/devices' || path == '/v1/me/player') {
      return SpotifyErrorDomain.connection;
    }
    return SpotifyErrorDomain.playback;
  }

  /// Validates that [volume] is a finite value in `[0.0, 1.0]`.
  ///
  /// Throws a [SpotifyPlaybackException] with code `setVolumeError` otherwise.
  static void validateVolume(double volume) {
    if (!volume.isFinite || volume < 0.0 || volume > 1.0) {
      throw const SpotifyPlaybackException(
        'Volume must be a finite value between 0.0 and 1.0.',
        code: 'setVolumeError',
      );
    }
  }

  /// Sends an authenticated Spotify Web API request using [tokenProvider],
  /// mapping HTTP `>= 400` responses and transport exceptions to typed
  /// [SpotifyException] instances.
  ///
  /// Deprecated: use [SpotifyWebApiHttpClient] from
  /// `package:spotify_sdk_web_api/transport.dart` directly instead.
  // Deprecation introduced for the v5.1.0 minor release (tracked for v6.0.0
  // removal in #328) while workspace version is still at 5.0.0-rc.0.
  // ignore: remove_deprecations_in_breaking_versions
  @Deprecated(
    'Use SpotifyWebApiHttpClient from package:spotify_sdk_web_api/transport.dart '
    'instead. Will be removed in v6.0.0.',
  )
  Future<http.Response> sendAuthorizedRequest({
    required Future<http.Response> Function(Map<String, String> headers) send,
    required SpotifyErrorDomain domain,
    required SpotifyException Function(Exception e) onError,
  }) async {
    try {
      final token = await tokenProvider.getValidAccessToken();
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };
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
    try {
      final response = await _playerApi.getAUsersAvailableDevices();
      if (response == null) {
        return const [];
      }
      return response.devices
          .map(
            (device) => SpotifyDevice(
              id: device.id,
              isActive: device.isActive ?? false,
              isPrivateSession: device.isPrivateSession ?? false,
              isRestricted: device.isRestricted ?? false,
              name: device.name ?? '',
              type: device.type ?? '',
              volumePercent: device.volumePercent,
              supportsVolume: device.supportsVolume ?? false,
            ),
          )
          .toList();
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyConnectionException(
        'Get available devices failed: $e',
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

    try {
      await _playerApi.transferAUsersPlayback(
        body: TransferAUsersPlaybackRequest(
          deviceIds: <String>[trimmedId],
          play: play,
        ),
      );
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyConnectionException(
        'Transfer playback failed: $e',
        code: 'transferPlaybackError',
        cause: e,
      );
    }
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
    validateVolume(volume);

    final volumePercent = (volume * 100).round().clamp(0, 100);
    final trimmedId = deviceId?.trim();
    try {
      await _playerApi.setVolumeForUsersPlayback(
        volumePercent: volumePercent,
        deviceId: (trimmedId != null && trimmedId.isNotEmpty)
            ? trimmedId
            : null,
      );
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyPlaybackException(
        'Set volume failed: $e',
        code: 'setVolumeError',
        cause: e,
      );
    }
  }

  /// Fetches the user's current playback queue via `GET /v1/me/player/queue`.
  ///
  /// Requires the `user-read-currently-playing` or `user-read-playback-state`
  /// OAuth scope.
  Future<PlaybackQueue> getQueue() async {
    try {
      if (_hasCustomPlayerApi) {
        final queueObject = await _playerApi.getQueue();
        if (queueObject == null) {
          return const PlaybackQueue();
        }
        final currentlyPlaying = queueObject.currentlyPlaying == null
            ? null
            : Track.fromJson(
                Map<String, dynamic>.from(
                  queueObject.currentlyPlaying!.toJson(),
                ),
              );
        final queueTracks =
            (queueObject.queue ?? const <QueueObjectQueueItem>[])
                .map(
                  (item) =>
                      Track.fromJson(Map<String, dynamic>.from(item.toJson())),
                )
                .toList();
        return PlaybackQueue(
          currentlyPlaying: currentlyPlaying,
          queue: queueTracks,
        );
      }

      // Route through SpotifyWebApiHttpClient directly so local tracks and
      // podcast episodes with sparse/null metadata parse cleanly via
      // PlaybackQueue.fromJson / parseWebApiTrack while retaining full 401
      // single-flight refresh and 429 backoff parity.
      final queueUri = SpotifyWebApiHttpClient.defaultBaseUri.replace(
        path: '${SpotifyWebApiHttpClient.defaultBaseUri.path}/me/player/queue',
      );
      final response = await _webApiHttpClient.get(
        queueUri,
        headers: const <String, String>{'Accept': 'application/json'},
      );
      if (response.statusCode == 204 || response.body.trim().isEmpty) {
        return const PlaybackQueue();
      }
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Expected JSON object from queue API.');
      }
      return PlaybackQueue.fromJson(decoded);
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyPlaybackException(
        'Get queue failed: $e',
        code: 'getQueueError',
        cause: e,
      );
    }
  }

  /// Releases the underlying HTTP client if owned by this instance.
  void close() {
    if (_ownsWebApiHttpClient) {
      _webApiHttpClient.close();
    }
  }
}
