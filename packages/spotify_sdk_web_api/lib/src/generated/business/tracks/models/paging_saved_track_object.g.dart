// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_saved_track_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingSavedTrackObject _$PagingSavedTrackObjectFromJson(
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
  return PagingSavedTrackObject(
    href: json['href'] as String,
    limit: PagingSavedTrackObject._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PagingSavedTrackObject._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PagingSavedTrackObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map((e) => SavedTrackObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        PagingSavedTrackObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PagingSavedTrackObject._readExtras(
            PagingSavedTrackObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PagingSavedTrackObjectToJson(
  PagingSavedTrackObject instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?PagingSavedTrackObject._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?PagingSavedTrackObject._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?PagingSavedTrackObject._write_total(instance.total),
  'items': instance.items.map((e) => e.toJson()).toList(),
};
