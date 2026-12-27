// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playlist_track_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PlaylistTrackObject _$PlaylistTrackObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'video_thumbnail',
      'added_at',
      'added_by',
      'is_local',
    ],
  );
  return PlaylistTrackObject(
    primaryColor: json['primary_color'] as String?,
    videoThumbnail: json['video_thumbnail'] == null
        ? null
        : PlaylistTrackObjectVideoThumbnail.fromJson(
            json['video_thumbnail'] as Map<String, dynamic>,
          ),
    addedAt: PlaylistTrackObject._read_addedAt(json['added_at']),
    addedBy: json['added_by'] == null
        ? null
        : PlaylistUserObject.fromJson(json['added_by'] as Map<String, dynamic>),
    isLocal: json['is_local'] as bool?,
    item: !json.containsKey('item')
        ? null
        : PlaylistTrackObject._read_item(json['item']),
    track: !json.containsKey('track')
        ? null
        : PlaylistTrackObject._read_track(json['track']),
    additionalProperties:
        PlaylistTrackObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PlaylistTrackObject._readExtras(
            PlaylistTrackObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PlaylistTrackObjectToJson(
  PlaylistTrackObject instance,
) => <String, dynamic>{
  'primary_color': ?instance.primaryColor,
  'video_thumbnail': ?instance.videoThumbnail?.toJson(),
  'added_at': ?PlaylistTrackObject._write_addedAt(instance.addedAt),
  'added_by': ?instance.addedBy?.toJson(),
  'is_local': ?instance.isLocal,
  if (instance.item case final $value?)
    'item': PlaylistTrackObject._write_item($value),
  if (instance.track case final $value?)
    'track': PlaylistTrackObject._write_track($value),
};
