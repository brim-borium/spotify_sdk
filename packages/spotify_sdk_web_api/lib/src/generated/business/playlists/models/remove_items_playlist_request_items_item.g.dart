// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'remove_items_playlist_request_items_item.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RemoveItemsPlaylistRequestItemsItem
_$RemoveItemsPlaylistRequestItemsItemFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['uri']);
  return RemoveItemsPlaylistRequestItemsItem(
    uri: json['uri'] as String?,
    additionalProperties:
        RemoveItemsPlaylistRequestItemsItem._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : RemoveItemsPlaylistRequestItemsItem._readExtras(
            RemoveItemsPlaylistRequestItemsItem._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$RemoveItemsPlaylistRequestItemsItemToJson(
  RemoveItemsPlaylistRequestItemsItem instance,
) => <String, dynamic>{'uri': ?instance.uri};
