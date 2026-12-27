// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playlist_tracks_ref_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PlaylistTracksRefObject _$PlaylistTracksRefObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['href', 'total']);
  return PlaylistTracksRefObject(
    href: json['href'] as String?,
    total: PlaylistTracksRefObject._read_total(json['total']),
    additionalProperties:
        PlaylistTracksRefObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PlaylistTracksRefObject._readExtras(
            PlaylistTracksRefObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PlaylistTracksRefObjectToJson(
  PlaylistTracksRefObject instance,
) => <String, dynamic>{
  'href': ?instance.href,
  'total': ?PlaylistTracksRefObject._write_total(instance.total),
};
