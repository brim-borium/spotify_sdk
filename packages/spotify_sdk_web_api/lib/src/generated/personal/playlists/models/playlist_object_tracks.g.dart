// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playlist_object_tracks.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PlaylistObjectTracks _$PlaylistObjectTracksFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'href',
      'limit',
      'next',
      'offset',
      'previous',
      'total',
      'items',
    ],
    disallowNullValues: const ['href', 'limit', 'offset', 'total', 'items'],
  );
  return PlaylistObjectTracks(
    href: json['href'] as String,
    limit: PlaylistObjectTracks._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PlaylistObjectTracks._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PlaylistObjectTracks._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map(
          (e) => e == null
              ? null
              : PlaylistTrackObject.fromJson(e as Map<String, dynamic>),
        )
        .toList(),
    additionalProperties:
        PlaylistObjectTracks._extras(json, 'additionalProperties') == null
        ? const {}
        : PlaylistObjectTracks._readExtras(
            PlaylistObjectTracks._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PlaylistObjectTracksToJson(
  PlaylistObjectTracks instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?PlaylistObjectTracks._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?PlaylistObjectTracks._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?PlaylistObjectTracks._write_total(instance.total),
  'items': instance.items.map((e) => e?.toJson()).toList(),
};
