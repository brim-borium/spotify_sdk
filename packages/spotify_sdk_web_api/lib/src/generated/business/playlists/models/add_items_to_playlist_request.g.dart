// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'add_items_to_playlist_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AddItemsToPlaylistRequest _$AddItemsToPlaylistRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['uris', 'position']);
  return AddItemsToPlaylistRequest(
    uris: (json['uris'] as List<dynamic>?)?.map((e) => e as String).toList(),
    position: AddItemsToPlaylistRequest._read_position(json['position']),
    additionalProperties:
        AddItemsToPlaylistRequest._extras(json, 'additionalProperties') == null
        ? const {}
        : AddItemsToPlaylistRequest._readExtras(
            AddItemsToPlaylistRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AddItemsToPlaylistRequestToJson(
  AddItemsToPlaylistRequest instance,
) => <String, dynamic>{
  'uris': ?instance.uris,
  'position': ?AddItemsToPlaylistRequest._write_position(instance.position),
};
