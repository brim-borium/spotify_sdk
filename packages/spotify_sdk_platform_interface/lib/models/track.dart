import 'package:json_annotation/json_annotation.dart';
import 'package:spotify_sdk_platform_interface/models/album.dart';
import 'package:spotify_sdk_platform_interface/models/artist.dart';
import 'package:spotify_sdk_platform_interface/models/image_uri.dart';

part 'track.g.dart';

/// A track or podcast episode in the Spotify library.
@JsonSerializable(createFactory: false)
class Track {
  /// Constructor for [Track].
  new(
    this.album,
    this.artist,
    this.artists,
    this.duration,
    this.imageUri,
    this.name,
    this.uri,
    this.linkedFromUri, {
    required this.isEpisode,
    required this.isPodcast,
  });

  /// Converts either an App Remote [Track] JSON map (snake_case or camelCase)
  /// or a Spotify Web API `TrackObject`/`EpisodeObject` payload to a [Track].
  factory fromJson(Map<String, dynamic> json) {
    final type = json['type']?.toString();
    final isEpisode =
        type == 'episode' ||
        json['isEpisode'] == true ||
        json['is_episode'] == true;
    final isPodcast =
        isEpisode || json['isPodcast'] == true || json['is_podcast'] == true;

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
    }
    if (artists.isEmpty && showMap != null) {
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
        _extractImageUrl(json['imageUri']) ??
        _extractImageUrl(json['image_id']) ??
        _extractImageUrl(json['imageId']) ??
        _extractFirstImageFromList(json['images']) ??
        _extractFirstImageFromList(albumMap?['images']) ??
        _extractFirstImageFromList(showMap?['images']) ??
        '';

    final duration =
        (json['duration_ms'] as num?)?.toInt() ??
        (json['duration'] as num?)?.toInt() ??
        (json['durationMs'] as num?)?.toInt() ??
        0;

    final linkedFromMap = json['linked_from'] is Map<String, dynamic>
        ? json['linked_from'] as Map<String, dynamic>
        : null;
    final linkedFromUri =
        linkedFromMap?['uri']?.toString() ??
        json['linked_from_uri']?.toString() ??
        json['linkedFromUri']?.toString();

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

  /// The album this track belongs to.
  final Album album;

  /// The main artist of this track.
  final Artist artist;

  /// The list of artists of this track.
  final List<Artist> artists;

  /// The duration of the track in milliseconds.
  @JsonKey(name: 'duration_ms')
  final int duration;

  /// The URI for the track image.
  @JsonKey(name: 'image_id')
  final ImageUri imageUri;

  /// Whether the track is an episode.
  @JsonKey(name: 'is_episode')
  final bool isEpisode;

  /// Whether the track is a podcast.
  @JsonKey(name: 'is_podcast')
  final bool isPodcast;

  /// The name of the track.
  final String name;

  /// The URI of the track.
  final String uri;

  /// The URI of the track this one was linked from.
  @JsonKey(name: 'linked_from_uri')
  final String? linkedFromUri;

  /// Converts a [Track] to a [Map<String, dynamic>].
  Map<String, dynamic> toJson() => _$TrackToJson(this);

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
}
