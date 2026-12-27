// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_artist_discography_album_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingArtistDiscographyAlbumObject _$PagingArtistDiscographyAlbumObjectFromJson(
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
  return PagingArtistDiscographyAlbumObject(
    href: json['href'] as String,
    limit: PagingArtistDiscographyAlbumObject._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PagingArtistDiscographyAlbumObject._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PagingArtistDiscographyAlbumObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map(
          (e) =>
              ArtistDiscographyAlbumObject.fromJson(e as Map<String, dynamic>),
        )
        .toList(),
    additionalProperties:
        PagingArtistDiscographyAlbumObject._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : PagingArtistDiscographyAlbumObject._readExtras(
            PagingArtistDiscographyAlbumObject._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$PagingArtistDiscographyAlbumObjectToJson(
  PagingArtistDiscographyAlbumObject instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?PagingArtistDiscographyAlbumObject._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?PagingArtistDiscographyAlbumObject._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?PagingArtistDiscographyAlbumObject._write_total(instance.total),
  'items': instance.items.map((e) => e.toJson()).toList(),
};
