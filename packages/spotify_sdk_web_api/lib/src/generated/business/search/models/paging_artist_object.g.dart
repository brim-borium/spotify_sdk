// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_artist_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingArtistObject _$PagingArtistObjectFromJson(Map<String, dynamic> json) {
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
  return PagingArtistObject(
    href: json['href'] as String,
    limit: PagingArtistObject._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PagingArtistObject._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PagingArtistObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map((e) => ArtistObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        PagingArtistObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PagingArtistObject._readExtras(
            PagingArtistObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PagingArtistObjectToJson(PagingArtistObject instance) =>
    <String, dynamic>{
      'href': instance.href,
      'limit': ?PagingArtistObject._write_limit(instance.limit),
      'next': instance.next,
      'offset': ?PagingArtistObject._write_offset(instance.offset),
      'previous': instance.previous,
      'total': ?PagingArtistObject._write_total(instance.total),
      'items': instance.items.map((e) => e.toJson()).toList(),
    };
