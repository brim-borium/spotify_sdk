// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_track_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingTrackObject _$PagingTrackObjectFromJson(Map<String, dynamic> json) {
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
  return PagingTrackObject(
    href: json['href'] as String,
    limit: PagingTrackObject._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PagingTrackObject._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PagingTrackObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map((e) => TrackObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        PagingTrackObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PagingTrackObject._readExtras(
            PagingTrackObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PagingTrackObjectToJson(PagingTrackObject instance) =>
    <String, dynamic>{
      'href': instance.href,
      'limit': ?PagingTrackObject._write_limit(instance.limit),
      'next': instance.next,
      'offset': ?PagingTrackObject._write_offset(instance.offset),
      'previous': instance.previous,
      'total': ?PagingTrackObject._write_total(instance.total),
      'items': instance.items.map((e) => e.toJson()).toList(),
    };
