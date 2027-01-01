import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';
import 'package:spotify_sdk_web_api/library.dart';
import 'package:spotify_sdk_web_api/player.dart';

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

Future<T> _runWebRequest<T>(
  Future<T> Function() action,
  SpotifyException Function(Exception e) wrapError,
) async {
  try {
    return await action();
  } on SpotifyException {
    rethrow;
  } on Exception catch (e) {
    throw wrapError(e);
  }
}

/// Executes a Web playback REST [action], preserving any [SpotifyException]
/// and wrapping other exceptions in [SpotifyPlaybackException].
Future<T> runWebPlayback<T>(
  String label,
  String code,
  Future<T> Function() action,
) => _runWebRequest(
  action,
  (e) => SpotifyPlaybackException('$label failed: $e', code: code, cause: e),
);

/// Executes a Web library REST [action], preserving any [SpotifyException]
/// and wrapping other exceptions in [SpotifyLibraryException].
Future<T> runWebLibrary<T>(
  String label,
  String code,
  Future<T> Function() action,
) => _runWebRequest(
  action,
  (e) => SpotifyLibraryException('$label failed: $e', code: code, cause: e),
);

/// Executes a Web connection REST [action], preserving any [SpotifyException]
/// and wrapping other exceptions in [SpotifyConnectionException].
Future<T> runWebConnection<T>(
  String label,
  String code,
  Future<T> Function() action,
) => _runWebRequest(
  action,
  (e) => SpotifyConnectionException('$label failed: $e', code: code, cause: e),
);

/// Starts playback of [spotifyUri] on [deviceId] via [playerApi].
Future<void> webPlay({
  required PlayerApi playerApi,
  required String? spotifyUri,
  required String deviceId,
}) {
  final body = buildStartPlaybackRequest(spotifyUri: spotifyUri);
  return runWebPlayback(
    'Play',
    'playError',
    () => playerApi.startAUsersPlayback(deviceId: deviceId, body: body),
  );
}

/// Adds [spotifyUri] to the playback queue via [playerApi].
Future<void> webQueue({
  required PlayerApi playerApi,
  required String spotifyUri,
  required String? deviceId,
}) => runWebPlayback(
  'Queue',
  'queueError',
  () => playerApi.addToQueue(uri: spotifyUri, deviceId: deviceId),
);

/// Pauses playback via [playerApi].
Future<void> webPause({required PlayerApi playerApi, String? deviceId}) =>
    runWebPlayback(
      'Pause',
      'pauseError',
      () => playerApi.pauseAUsersPlayback(deviceId: deviceId),
    );

/// Resumes playback via [playerApi].
Future<void> webResume({required PlayerApi playerApi, String? deviceId}) =>
    runWebPlayback(
      'Resume',
      'resumeError',
      () => playerApi.startAUsersPlayback(deviceId: deviceId),
    );

/// Seeks to [positionedMilliseconds] via [playerApi].
Future<void> webSeekTo({
  required PlayerApi playerApi,
  required int positionedMilliseconds,
  String? deviceId,
}) => runWebPlayback(
  'Seek',
  'seekToError',
  () => playerApi.seekToPositionInCurrentlyPlayingTrack(
    positionMs: positionedMilliseconds,
    deviceId: deviceId,
  ),
);

/// Skips to the next track via [playerApi].
Future<void> webSkipNext({required PlayerApi playerApi, String? deviceId}) =>
    runWebPlayback(
      'Skip next',
      'skipNextError',
      () => playerApi.skipUsersPlaybackToNextTrack(deviceId: deviceId),
    );

/// Skips to the previous track via [playerApi].
Future<void> webSkipPrevious({
  required PlayerApi playerApi,
  String? deviceId,
}) => runWebPlayback(
  'Skip previous',
  'skipPreviousError',
  () => playerApi.skipUsersPlaybackToPreviousTrack(deviceId: deviceId),
);

/// Sets shuffle state via [playerApi].
Future<void> webSetShuffle({
  required PlayerApi playerApi,
  required bool shuffle,
  String? deviceId,
}) => runWebPlayback(
  'Set shuffle',
  'setShuffleError',
  () => playerApi.toggleShuffleForUsersPlayback(
    state: shuffle,
    deviceId: deviceId,
  ),
);

/// Sets repeat mode via [playerApi].
Future<void> webSetRepeatMode({
  required PlayerApi playerApi,
  required SpotifyRepeatMode? repeatMode,
  String? deviceId,
}) => runWebPlayback(
  'Set repeat mode',
  'setRepeatModeError',
  () => playerApi.setRepeatModeOnUsersPlayback(
    state: repeatModeToApiState(repeatMode),
    deviceId: deviceId,
  ),
);

/// Skips to [trackIndex] in [spotifyUri] on [deviceId] via [playerApi].
Future<void> webSkipToIndex({
  required PlayerApi playerApi,
  required String spotifyUri,
  required int trackIndex,
  required String deviceId,
}) {
  final body = buildStartPlaybackRequest(
    spotifyUri: spotifyUri,
    trackIndex: trackIndex,
  );
  return runWebPlayback(
    'Skip to index',
    'skipToIndexError',
    () => playerApi.startAUsersPlayback(deviceId: deviceId, body: body),
  );
}

/// Transfers playback to the local browser [deviceId] via [playerApi].
Future<void> webSwitchToLocalDevice({
  required PlayerApi playerApi,
  required String deviceId,
}) => runWebConnection(
  'Switch to local device',
  'errorConnection',
  () => playerApi.transferAUsersPlayback(
    body: TransferAUsersPlaybackRequest(deviceIds: <String>[deviceId]),
  ),
);

/// Saves [spotifyUri] to the user's library via [libraryApi].
Future<void> webAddToLibrary({
  required LibraryApi libraryApi,
  required String spotifyUri,
}) {
  final uri = requireSpotifyUri(spotifyUri);
  return runWebLibrary(
    'Add to library',
    'addToLibraryError',
    () => libraryApi.saveLibraryItems(uris: uri),
  );
}

/// Removes [spotifyUri] from the user's library via [libraryApi].
Future<void> webRemoveFromLibrary({
  required LibraryApi libraryApi,
  required String spotifyUri,
}) {
  final uri = requireSpotifyUri(spotifyUri);
  return runWebLibrary(
    'Remove from library',
    'removeFromLibraryError',
    () => libraryApi.removeLibraryItems(uris: uri),
  );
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
