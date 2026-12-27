// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'add_tracks_to_playlist_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AddTracksToPlaylistRequest _$AddTracksToPlaylistRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['uris', 'position']);
  return AddTracksToPlaylistRequest(
    uris: (json['uris'] as List<dynamic>?)?.map((e) => e as String).toList(),
    position: AddTracksToPlaylistRequest._read_position(json['position']),
    additionalProperties:
        AddTracksToPlaylistRequest._extras(json, 'additionalProperties') == null
        ? const {}
        : AddTracksToPlaylistRequest._readExtras(
            AddTracksToPlaylistRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AddTracksToPlaylistRequestToJson(
  AddTracksToPlaylistRequest instance,
) => <String, dynamic>{
  'uris': ?instance.uris,
  'position': ?AddTracksToPlaylistRequest._write_position(instance.position),
};
