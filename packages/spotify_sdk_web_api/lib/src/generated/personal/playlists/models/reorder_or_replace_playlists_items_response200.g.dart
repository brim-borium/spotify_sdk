// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reorder_or_replace_playlists_items_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ReorderOrReplacePlaylistsItemsResponse200
_$ReorderOrReplacePlaylistsItemsResponse200FromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['snapshot_id']);
  return ReorderOrReplacePlaylistsItemsResponse200(
    snapshotId: json['snapshot_id'] as String?,
    additionalProperties:
        ReorderOrReplacePlaylistsItemsResponse200._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : ReorderOrReplacePlaylistsItemsResponse200._readExtras(
            ReorderOrReplacePlaylistsItemsResponse200._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$ReorderOrReplacePlaylistsItemsResponse200ToJson(
  ReorderOrReplacePlaylistsItemsResponse200 instance,
) => <String, dynamic>{'snapshot_id': ?instance.snapshotId};
