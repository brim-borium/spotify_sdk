// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_simplified_track_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingSimplifiedTrackObject _$PagingSimplifiedTrackObjectFromJson(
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
  return PagingSimplifiedTrackObject(
    href: json['href'] as String,
    limit: PagingSimplifiedTrackObject._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PagingSimplifiedTrackObject._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PagingSimplifiedTrackObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map((e) => SimplifiedTrackObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        PagingSimplifiedTrackObject._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : PagingSimplifiedTrackObject._readExtras(
            PagingSimplifiedTrackObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PagingSimplifiedTrackObjectToJson(
  PagingSimplifiedTrackObject instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?PagingSimplifiedTrackObject._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?PagingSimplifiedTrackObject._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?PagingSimplifiedTrackObject._write_total(instance.total),
  'items': instance.items.map((e) => e.toJson()).toList(),
};
