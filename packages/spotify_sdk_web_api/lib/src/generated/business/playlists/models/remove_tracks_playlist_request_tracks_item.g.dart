// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'remove_tracks_playlist_request_tracks_item.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RemoveTracksPlaylistRequestTracksItem
_$RemoveTracksPlaylistRequestTracksItemFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['uri']);
  return RemoveTracksPlaylistRequestTracksItem(
    uri: json['uri'] as String?,
    additionalProperties:
        RemoveTracksPlaylistRequestTracksItem._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : RemoveTracksPlaylistRequestTracksItem._readExtras(
            RemoveTracksPlaylistRequestTracksItem._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$RemoveTracksPlaylistRequestTracksItemToJson(
  RemoveTracksPlaylistRequestTracksItem instance,
) => <String, dynamic>{'uri': ?instance.uri};
