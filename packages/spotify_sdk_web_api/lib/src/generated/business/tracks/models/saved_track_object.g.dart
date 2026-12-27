// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'saved_track_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SavedTrackObject _$SavedTrackObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['added_at', 'track']);
  return SavedTrackObject(
    addedAt: SavedTrackObject._read_addedAt(json['added_at']),
    track: json['track'] == null
        ? null
        : TrackObject.fromJson(json['track'] as Map<String, dynamic>),
    additionalProperties:
        SavedTrackObject._extras(json, 'additionalProperties') == null
        ? const {}
        : SavedTrackObject._readExtras(
            SavedTrackObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SavedTrackObjectToJson(SavedTrackObject instance) =>
    <String, dynamic>{
      'added_at': ?SavedTrackObject._write_addedAt(instance.addedAt),
      'track': ?instance.track?.toJson(),
    };
