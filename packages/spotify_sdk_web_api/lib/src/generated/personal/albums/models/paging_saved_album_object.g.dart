// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_saved_album_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingSavedAlbumObject _$PagingSavedAlbumObjectFromJson(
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
  return PagingSavedAlbumObject(
    href: json['href'] as String,
    limit: PagingSavedAlbumObject._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PagingSavedAlbumObject._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PagingSavedAlbumObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map((e) => SavedAlbumObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        PagingSavedAlbumObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PagingSavedAlbumObject._readExtras(
            PagingSavedAlbumObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PagingSavedAlbumObjectToJson(
  PagingSavedAlbumObject instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?PagingSavedAlbumObject._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?PagingSavedAlbumObject._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?PagingSavedAlbumObject._write_total(instance.total),
  'items': instance.items.map((e) => e.toJson()).toList(),
};
