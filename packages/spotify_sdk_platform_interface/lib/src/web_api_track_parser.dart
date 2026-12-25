import 'package:spotify_sdk_platform_interface/models/album.dart';
import 'package:spotify_sdk_platform_interface/models/artist.dart';
import 'package:spotify_sdk_platform_interface/models/image_uri.dart';
import 'package:spotify_sdk_platform_interface/models/track.dart';

/// Parses either a Spotify Web API `TrackObject`/`EpisodeObject` payload or a
/// serialized App Remote [Track] JSON map into a domain [Track].
Track parseWebApiTrack(Map<String, dynamic> json) {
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
  }

  Artist? explicitArtist;
  if (json['artist'] is Map<String, dynamic>) {
    final artistMap = json['artist'] as Map<String, dynamic>;
    explicitArtist = Artist(
      artistMap['name']?.toString(),
      artistMap['uri']?.toString(),
    );
    if (artists.isEmpty) {
      artists.add(explicitArtist);
    }
  }

  final primaryArtist =
      explicitArtist ??
      (artists.isNotEmpty ? artists.first : Artist(null, null));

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
      linkedFromMap?['uri']?.toString() ?? json['linked_from_uri']?.toString();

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

String? _extractImageUrl(dynamic value) {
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

String? _extractFirstImageFromList(dynamic value) {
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
