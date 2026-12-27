// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reorder_or_replace_playlists_tracks_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ReorderOrReplacePlaylistsTracksRequest
_$ReorderOrReplacePlaylistsTracksRequestFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'uris',
      'range_start',
      'insert_before',
      'range_length',
      'snapshot_id',
    ],
  );
  return ReorderOrReplacePlaylistsTracksRequest(
    uris: (json['uris'] as List<dynamic>?)?.map((e) => e as String).toList(),
    rangeStart: ReorderOrReplacePlaylistsTracksRequest._read_rangeStart(
      json['range_start'],
    ),
    insertBefore: ReorderOrReplacePlaylistsTracksRequest._read_insertBefore(
      json['insert_before'],
    ),
    rangeLength: ReorderOrReplacePlaylistsTracksRequest._read_rangeLength(
      json['range_length'],
    ),
    snapshotId: json['snapshot_id'] as String?,
    additionalProperties:
        ReorderOrReplacePlaylistsTracksRequest._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : ReorderOrReplacePlaylistsTracksRequest._readExtras(
            ReorderOrReplacePlaylistsTracksRequest._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$ReorderOrReplacePlaylistsTracksRequestToJson(
  ReorderOrReplacePlaylistsTracksRequest instance,
) => <String, dynamic>{
  'uris': ?instance.uris,
  'range_start': ?ReorderOrReplacePlaylistsTracksRequest._write_rangeStart(
    instance.rangeStart,
  ),
  'insert_before': ?ReorderOrReplacePlaylistsTracksRequest._write_insertBefore(
    instance.insertBefore,
  ),
  'range_length': ?ReorderOrReplacePlaylistsTracksRequest._write_rangeLength(
    instance.rangeLength,
  ),
  'snapshot_id': ?instance.snapshotId,
};
