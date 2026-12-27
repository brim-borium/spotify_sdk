// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'remove_items_playlist_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RemoveItemsPlaylistRequest _$RemoveItemsPlaylistRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['items'],
    disallowNullValues: const ['items', 'snapshot_id'],
  );
  return RemoveItemsPlaylistRequest(
    items: (json['items'] as List<dynamic>)
        .map(
          (e) => RemoveItemsPlaylistRequestItemsItem.fromJson(
            e as Map<String, dynamic>,
          ),
        )
        .toList(),
    snapshotId: json['snapshot_id'] as String?,
    additionalProperties:
        RemoveItemsPlaylistRequest._extras(json, 'additionalProperties') == null
        ? const {}
        : RemoveItemsPlaylistRequest._readExtras(
            RemoveItemsPlaylistRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$RemoveItemsPlaylistRequestToJson(
  RemoveItemsPlaylistRequest instance,
) => <String, dynamic>{
  'items': instance.items.map((e) => e.toJson()).toList(),
  'snapshot_id': ?instance.snapshotId,
};
