// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cursor_paging_simplified_artist_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CursorPagingSimplifiedArtistObject _$CursorPagingSimplifiedArtistObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'href',
      'limit',
      'next',
      'cursors',
      'total',
      'items',
    ],
  );
  return CursorPagingSimplifiedArtistObject(
    href: json['href'] as String?,
    limit: CursorPagingSimplifiedArtistObject._read_limit(json['limit']),
    next: json['next'] as String?,
    cursors: json['cursors'] == null
        ? null
        : CursorObject.fromJson(json['cursors'] as Map<String, dynamic>),
    total: CursorPagingSimplifiedArtistObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>?)
        ?.map((e) => ArtistObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        CursorPagingSimplifiedArtistObject._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : CursorPagingSimplifiedArtistObject._readExtras(
            CursorPagingSimplifiedArtistObject._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$CursorPagingSimplifiedArtistObjectToJson(
  CursorPagingSimplifiedArtistObject instance,
) => <String, dynamic>{
  'href': ?instance.href,
  'limit': ?CursorPagingSimplifiedArtistObject._write_limit(instance.limit),
  'next': ?instance.next,
  'cursors': ?instance.cursors?.toJson(),
  'total': ?CursorPagingSimplifiedArtistObject._write_total(instance.total),
  'items': ?instance.items?.map((e) => e.toJson()).toList(),
};
