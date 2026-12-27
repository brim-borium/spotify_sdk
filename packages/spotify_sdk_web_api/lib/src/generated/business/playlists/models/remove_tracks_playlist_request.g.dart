// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'remove_tracks_playlist_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RemoveTracksPlaylistRequest _$RemoveTracksPlaylistRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['tracks'],
    disallowNullValues: const ['tracks', 'snapshot_id'],
  );
  return RemoveTracksPlaylistRequest(
    tracks: (json['tracks'] as List<dynamic>)
        .map(
          (e) => RemoveTracksPlaylistRequestTracksItem.fromJson(
            e as Map<String, dynamic>,
          ),
        )
        .toList(),
    snapshotId: json['snapshot_id'] as String?,
    additionalProperties:
        RemoveTracksPlaylistRequest._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : RemoveTracksPlaylistRequest._readExtras(
            RemoveTracksPlaylistRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$RemoveTracksPlaylistRequestToJson(
  RemoveTracksPlaylistRequest instance,
) => <String, dynamic>{
  'tracks': instance.tracks.map((e) => e.toJson()).toList(),
  'snapshot_id': ?instance.snapshotId,
};
