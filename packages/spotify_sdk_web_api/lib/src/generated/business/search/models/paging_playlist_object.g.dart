// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_playlist_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingPlaylistObject _$PagingPlaylistObjectFromJson(Map<String, dynamic> json) {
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
  return PagingPlaylistObject(
    href: json['href'] as String,
    limit: PagingPlaylistObject._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PagingPlaylistObject._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PagingPlaylistObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map(
          (e) => SimplifiedPlaylistObject.fromJson(e as Map<String, dynamic>),
        )
        .toList(),
    additionalProperties:
        PagingPlaylistObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PagingPlaylistObject._readExtras(
            PagingPlaylistObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PagingPlaylistObjectToJson(
  PagingPlaylistObject instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?PagingPlaylistObject._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?PagingPlaylistObject._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?PagingPlaylistObject._write_total(instance.total),
  'items': instance.items.map((e) => e.toJson()).toList(),
};
