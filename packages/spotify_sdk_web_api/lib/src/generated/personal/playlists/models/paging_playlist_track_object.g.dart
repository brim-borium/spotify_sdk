// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_playlist_track_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingPlaylistTrackObject _$PagingPlaylistTrackObjectFromJson(
  Map<String, dynamic> json,
) {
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
  return PagingPlaylistTrackObject(
    href: json['href'] as String,
    limit: PagingPlaylistTrackObject._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PagingPlaylistTrackObject._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PagingPlaylistTrackObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map(
          (e) => e == null
              ? null
              : PlaylistTrackObject.fromJson(e as Map<String, dynamic>),
        )
        .toList(),
    additionalProperties:
        PagingPlaylistTrackObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PagingPlaylistTrackObject._readExtras(
            PagingPlaylistTrackObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PagingPlaylistTrackObjectToJson(
  PagingPlaylistTrackObject instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?PagingPlaylistTrackObject._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?PagingPlaylistTrackObject._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?PagingPlaylistTrackObject._write_total(instance.total),
  'items': instance.items.map((e) => e?.toJson()).toList(),
};
