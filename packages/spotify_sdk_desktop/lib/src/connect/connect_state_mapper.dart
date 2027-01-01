import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';
import 'package:spotify_sdk_web_api/player.dart';

/// Builds a [StartAUsersPlaybackRequest] from a [spotifyUri] and optional
/// zero-based [trackIndex] offset.
///
/// Track and episode URIs are sent via `uris`, while container URIs (albums,
/// playlists, artists, shows) are sent via `context_uri`.
StartAUsersPlaybackRequest? buildDesktopStartPlaybackRequest({
  String? spotifyUri,
  int? trackIndex,
}) {
  final trimmed = spotifyUri?.trim() ?? '';
  if (trimmed.isEmpty && trackIndex == null) {
    return null;
  }
  final isSingleItem =
      trimmed.contains(':track:') || trimmed.contains(':episode:');
  return StartAUsersPlaybackRequest(
    uris: trimmed.isNotEmpty && isSingleItem ? <String>[trimmed] : null,
    contextUri: trimmed.isNotEmpty && !isSingleItem ? trimmed : null,
    offset: trackIndex != null
        ? <String, Object?>{'position': trackIndex}
        : null,
  );
}

/// Converts a [SpotifyRepeatMode] to Spotify Connect REST's `state` parameter.
String desktopRepeatModeToApiState(SpotifyRepeatMode repeatMode) =>
    switch (repeatMode) {
      SpotifyRepeatMode.context => 'context',
      SpotifyRepeatMode.track => 'track',
      SpotifyRepeatMode.off => 'off',
    };

/// Parses a Spotify Connect REST `repeat_state` string into
/// [SpotifyRepeatMode].
SpotifyRepeatMode parseDesktopRepeatMode(String? repeatState) =>
    switch (repeatState?.toLowerCase()) {
      'context' => SpotifyRepeatMode.context,
      'track' => SpotifyRepeatMode.track,
      _ => SpotifyRepeatMode.off,
    };

/// Maps a Spotify Connect [CurrentlyPlayingContextObject] into a
/// [PlayerState].
PlayerState mapCurrentlyPlayingToPlayerState(
  CurrentlyPlayingContextObject dto,
) {
  final item = dto.item;
  final Track? track;
  if (item != null) {
    final normalizedJson = _normalizeJsonMap(item.toJson());
    track = Track.fromJson(normalizedJson);
  } else {
    track = null;
  }

  final isPlaying = dto.isPlaying ?? false;
  final disallows = dto.actions?.disallows;

  return PlayerState(
    track,
    isPlaying ? 1.0 : 0.0,
    dto.progressMs ?? 0,
    PlayerOptions(
      parseDesktopRepeatMode(dto.repeatState),
      isShuffling: dto.shuffleState ?? false,
    ),
    PlayerRestrictions(
      canSkipNext: !(disallows?.skippingNext ?? false),
      canSkipPrevious: !(disallows?.skippingPrev ?? false),
      canRepeatTrack: !(disallows?.togglingRepeatTrack ?? false),
      canRepeatContext: !(disallows?.togglingRepeatContext ?? false),
      canToggleShuffle: !(disallows?.togglingShuffle ?? false),
      canSeek: !(disallows?.seeking ?? false),
    ),
    isPaused: !isPlaying,
  );
}

/// Maps a Spotify Connect [CurrentlyPlayingContextObject] into a
/// [PlayerContext], returning `null` when Spotify reports no active context.
///
/// When the active item's album or show matches the context URI, populates
/// `title` and `subtitle` without issuing extra Web API requests.
PlayerContext? mapCurrentlyPlayingToPlayerContext(
  CurrentlyPlayingContextObject dto,
) {
  final context = dto.context;
  final uri = context?.uri?.trim() ?? '';
  if (context == null || uri.isEmpty) {
    return null;
  }

  final type = context.type?.trim() ?? '';
  var title = '';
  var subtitle = '';

  final item = dto.item;
  if (type == 'album' && item is TrackObject) {
    final album = item.album;
    if (album != null && album.uri == uri) {
      title = album.name ?? '';
      final artists = album.artists ?? item.artists;
      if (artists != null && artists.isNotEmpty) {
        subtitle = artists.first.name ?? '';
      }
    }
  } else if (type == 'show' && item is EpisodeObject) {
    final show = item.show2;
    if (show != null && show.uri == uri) {
      title = show.name ?? '';
      subtitle = show.additionalProperties['publisher']?.toString() ?? '';
    }
  }

  return PlayerContext(title, subtitle, type, uri);
}

/// Derives [Capabilities] from a `/v1/me` profile JSON payload's `product`
/// field, returning `null` when Spotify omits `product` (such as on
/// Personal-tier profile responses).
Capabilities? parseCapabilitiesFromProfileJson(Map<String, dynamic> profile) {
  final rawProduct = profile['product'];
  if (rawProduct is! String) {
    return null;
  }
  final normalized = rawProduct.trim().toLowerCase();
  if (normalized.isEmpty) {
    return null;
  }
  if (normalized == 'premium') {
    return Capabilities(canPlayOnDemand: true);
  }
  if (normalized == 'free' || normalized == 'open') {
    return Capabilities(canPlayOnDemand: false);
  }
  return null;
}

/// Returns `true` when [a] and [b] represent identical [PlayerState] snapshots.
bool playerStatesEqual(PlayerState? a, PlayerState? b) {
  if (identical(a, b)) {
    return true;
  }
  if (a == null || b == null) {
    return false;
  }
  return a.isPaused == b.isPaused &&
      a.playbackSpeed == b.playbackSpeed &&
      a.playbackPosition == b.playbackPosition &&
      a.playbackOptions.isShuffling == b.playbackOptions.isShuffling &&
      a.playbackOptions.repeatMode == b.playbackOptions.repeatMode &&
      a.playbackRestrictions.canSkipNext ==
          b.playbackRestrictions.canSkipNext &&
      a.playbackRestrictions.canSkipPrevious ==
          b.playbackRestrictions.canSkipPrevious &&
      a.playbackRestrictions.canRepeatTrack ==
          b.playbackRestrictions.canRepeatTrack &&
      a.playbackRestrictions.canRepeatContext ==
          b.playbackRestrictions.canRepeatContext &&
      a.playbackRestrictions.canToggleShuffle ==
          b.playbackRestrictions.canToggleShuffle &&
      a.playbackRestrictions.canSeek == b.playbackRestrictions.canSeek &&
      _tracksEqual(a.track, b.track);
}

/// Returns `true` when [a] and [b] represent identical [PlayerContext] values.
bool playerContextsEqual(PlayerContext? a, PlayerContext? b) {
  if (identical(a, b)) {
    return true;
  }
  if (a == null || b == null) {
    return false;
  }
  return a.title == b.title &&
      a.subtitle == b.subtitle &&
      a.type == b.type &&
      a.uri == b.uri;
}

/// Fetches Spotify artwork bytes from `https://i.scdn.co/image/...` or an
/// explicit HTTP(S) URL, matching Web behavior.
Future<Uint8List?> fetchDesktopArtworkImage({
  required http.Client httpClient,
  required ImageUri imageUri,
  required Logger logger,
}) async {
  final rawUri = imageUri.raw.trim();
  if (rawUri.isEmpty) {
    return null;
  }

  final String imageUrl;
  if (rawUri.startsWith('http://') || rawUri.startsWith('https://')) {
    imageUrl = rawUri;
  } else if (rawUri.startsWith('spotify:image:')) {
    final imageHash = rawUri.split(':').last;
    if (imageHash.isEmpty) {
      return null;
    }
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
    logger.e('Failed to fetch Spotify artwork image: $e');
    return null;
  }
}

bool _tracksEqual(Track? a, Track? b) {
  if (identical(a, b)) {
    return true;
  }
  if (a == null || b == null) {
    return false;
  }
  return a.uri == b.uri &&
      a.name == b.name &&
      a.duration == b.duration &&
      a.imageUri.raw == b.imageUri.raw &&
      a.isEpisode == b.isEpisode &&
      a.isPodcast == b.isPodcast &&
      a.linkedFromUri == b.linkedFromUri &&
      a.album.uri == b.album.uri &&
      a.album.name == b.album.name &&
      a.artist.uri == b.artist.uri &&
      a.artist.name == b.artist.name;
}

Map<String, dynamic> _normalizeJsonMap(Map<Object?, Object?> input) {
  final result = <String, dynamic>{};
  for (final entry in input.entries) {
    final key = entry.key;
    if (key is String) {
      result[key] = _normalizeJsonValue(entry.value);
    }
  }
  return result;
}

Object? _normalizeJsonValue(Object? value) {
  if (value is Map<Object?, Object?>) {
    return _normalizeJsonMap(value);
  }
  if (value is List<Object?>) {
    return value.map(_normalizeJsonValue).toList();
  }
  return value;
}
