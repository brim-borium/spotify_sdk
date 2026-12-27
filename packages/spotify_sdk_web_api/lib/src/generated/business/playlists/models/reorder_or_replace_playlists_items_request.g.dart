// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reorder_or_replace_playlists_items_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ReorderOrReplacePlaylistsItemsRequest
_$ReorderOrReplacePlaylistsItemsRequestFromJson(Map<String, dynamic> json) {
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
  return ReorderOrReplacePlaylistsItemsRequest(
    uris: (json['uris'] as List<dynamic>?)?.map((e) => e as String).toList(),
    rangeStart: ReorderOrReplacePlaylistsItemsRequest._read_rangeStart(
      json['range_start'],
    ),
    insertBefore: ReorderOrReplacePlaylistsItemsRequest._read_insertBefore(
      json['insert_before'],
    ),
    rangeLength: ReorderOrReplacePlaylistsItemsRequest._read_rangeLength(
      json['range_length'],
    ),
    snapshotId: json['snapshot_id'] as String?,
    additionalProperties:
        ReorderOrReplacePlaylistsItemsRequest._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : ReorderOrReplacePlaylistsItemsRequest._readExtras(
            ReorderOrReplacePlaylistsItemsRequest._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$ReorderOrReplacePlaylistsItemsRequestToJson(
  ReorderOrReplacePlaylistsItemsRequest instance,
) => <String, dynamic>{
  'uris': ?instance.uris,
  'range_start': ?ReorderOrReplacePlaylistsItemsRequest._write_rangeStart(
    instance.rangeStart,
  ),
  'insert_before': ?ReorderOrReplacePlaylistsItemsRequest._write_insertBefore(
    instance.insertBefore,
  ),
  'range_length': ?ReorderOrReplacePlaylistsItemsRequest._write_rangeLength(
    instance.rangeLength,
  ),
  'snapshot_id': ?instance.snapshotId,
};
