import 'package:json_annotation/json_annotation.dart';
import 'package:spotify_sdk_platform_interface/models/track.dart';
import 'package:spotify_sdk_platform_interface/src/web_api_track_parser.dart';

part 'playback_queue.g.dart';

Track? _nullableTrackFromJson(Object? json) =>
    json is Map<String, dynamic> ? parseWebApiTrack(json) : null;

List<Track> _trackListFromJson(Object? json) => json is List
    ? json.whereType<Map<String, dynamic>>().map(parseWebApiTrack).toList()
    : const [];

/// The user's current playback queue returned by `GET /v1/me/player/queue`.
@JsonSerializable()
class PlaybackQueue {
  /// Constructs a [PlaybackQueue].
  new({this.currentlyPlaying, this.queue = const []});

  /// Converts a [Map<String, dynamic>] (either a Spotify Web API
  /// `GET /v1/me/player/queue` payload or a serialized [PlaybackQueue]) to a
  /// [PlaybackQueue].
  factory fromJson(Map<String, dynamic> json) => _$PlaybackQueueFromJson(json);

  /// The currently playing track or episode, or `null` if playback is idle.
  @JsonKey(name: 'currently_playing', fromJson: _nullableTrackFromJson)
  final Track? currentlyPlaying;

  /// Upcoming tracks or episodes in the playback queue.
  @JsonKey(fromJson: _trackListFromJson)
  final List<Track> queue;

  /// Converts this [PlaybackQueue] to a [Map<String, dynamic>].
  Map<String, dynamic> toJson() => _$PlaybackQueueToJson(this);
}
