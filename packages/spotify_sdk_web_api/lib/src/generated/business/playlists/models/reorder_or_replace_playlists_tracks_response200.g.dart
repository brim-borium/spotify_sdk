// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reorder_or_replace_playlists_tracks_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ReorderOrReplacePlaylistsTracksResponse200
_$ReorderOrReplacePlaylistsTracksResponse200FromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['snapshot_id']);
  return ReorderOrReplacePlaylistsTracksResponse200(
    snapshotId: json['snapshot_id'] as String?,
    additionalProperties:
        ReorderOrReplacePlaylistsTracksResponse200._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : ReorderOrReplacePlaylistsTracksResponse200._readExtras(
            ReorderOrReplacePlaylistsTracksResponse200._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$ReorderOrReplacePlaylistsTracksResponse200ToJson(
  ReorderOrReplacePlaylistsTracksResponse200 instance,
) => <String, dynamic>{'snapshot_id': ?instance.snapshotId};
