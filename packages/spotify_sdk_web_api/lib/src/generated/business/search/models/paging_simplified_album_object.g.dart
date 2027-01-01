// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_simplified_album_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingSimplifiedAlbumObject _$PagingSimplifiedAlbumObjectFromJson(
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
  return PagingSimplifiedAlbumObject(
    href: json['href'] as String,
    limit: PagingSimplifiedAlbumObject._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PagingSimplifiedAlbumObject._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PagingSimplifiedAlbumObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map((e) => SimplifiedAlbumObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        PagingSimplifiedAlbumObject._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : PagingSimplifiedAlbumObject._readExtras(
            PagingSimplifiedAlbumObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PagingSimplifiedAlbumObjectToJson(
  PagingSimplifiedAlbumObject instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?PagingSimplifiedAlbumObject._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?PagingSimplifiedAlbumObject._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?PagingSimplifiedAlbumObject._write_total(instance.total),
  'items': instance.items.map((e) => e.toJson()).toList(),
};
