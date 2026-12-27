import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';
import 'package:spotify_sdk_web_api/library.dart';
import 'package:spotify_sdk_web_api/player.dart';

/// Resolves the [SpotifyErrorDomain] for Web player and library REST paths.
SpotifyErrorDomain resolveWebErrorDomain(Uri uri) {
  final path = uri.path;
  if (path.contains('/me/library')) {
    return SpotifyErrorDomain.library;
  }
  if (path == '/v1/me/player' || path == '/v1/me/player/devices') {
    return SpotifyErrorDomain.connection;
  }
  return SpotifyErrorDomain.playback;
}

/// Ensures [deviceId] is non-empty, throwing [SpotifyConnectionException]
/// otherwise.
String requireConnectedDeviceId(String? deviceId) {
  if (deviceId == null || deviceId.isEmpty) {
    throw const SpotifyConnectionException(
      'Spotify player not connected!',
      code: 'errorConnection',
    );
  }
  return deviceId;
}

/// Validates and trims [spotifyUri], throwing [SpotifyLibraryException] when
/// blank.
String requireSpotifyUri(String spotifyUri) {
  final trimmed = spotifyUri.trim();
  if (trimmed.isEmpty) {
    throw const SpotifyLibraryException(
      'Spotify URI must not be empty',
      code: 'libraryError',
    );
  }
  return trimmed;
}

/// Builds a [StartAUsersPlaybackRequest] for a track URI (`uris`) or context
/// URI (`contextUri`), with an optional zero-based [trackIndex] offset.
StartAUsersPlaybackRequest buildStartPlaybackRequest({
  required String? spotifyUri,
  int? trackIndex,
}) {
  final hasUri = spotifyUri != null && spotifyUri.isNotEmpty;
  final isTrack = hasUri && spotifyUri.contains(':track:');
  return StartAUsersPlaybackRequest(
    uris: isTrack ? <String>[spotifyUri] : null,
    contextUri: hasUri && !isTrack ? spotifyUri : null,
    offset: trackIndex != null
        ? <String, Object?>{'position': trackIndex}
        : null,
  );
}

/// Converts a [SpotifyRepeatMode] to Spotify Web API's `state` query value.
String repeatModeToApiState(SpotifyRepeatMode? repeatMode) =>
    switch (repeatMode) {
      SpotifyRepeatMode.context => 'context',
      SpotifyRepeatMode.track => 'track',
      SpotifyRepeatMode.off || null => 'off',
    };

/// Executes a Web playback REST [action], preserving any [SpotifyException]
/// and wrapping other exceptions in [SpotifyPlaybackException].
Future<T> runWebPlayback<T>(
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

/// Executes a Web library REST [action], preserving any [SpotifyException]
/// and wrapping other exceptions in [SpotifyLibraryException].
Future<T> runWebLibrary<T>(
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

/// Executes a Web connection REST [action], preserving any [SpotifyException]
/// and wrapping other exceptions in [SpotifyConnectionException].
Future<T> runWebConnection<T>(
  String label,
  String code,
  Future<T> Function() action,
) async {
  try {
    return await action();
  } on SpotifyException {
    rethrow;
  } on Exception catch (e) {
    throw SpotifyConnectionException('$label failed: $e', code: code, cause: e);
  }
}

/// Checks whether [spotifyUri] is saved in the user's library via [libraryApi].
Future<LibraryState> fetchWebLibraryState({
  required LibraryApi libraryApi,
  required String spotifyUri,
}) async {
  final uri = requireSpotifyUri(spotifyUri);
  return await runWebLibrary(
    'Get library state',
    'getLibraryStateError',
    () async {
      final results = await libraryApi.checkLibraryContains(uris: uri);
      final isSaved = results.isNotEmpty && results.first;
      return LibraryState(uri, isSaved: isSaved, canSave: true);
    },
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
