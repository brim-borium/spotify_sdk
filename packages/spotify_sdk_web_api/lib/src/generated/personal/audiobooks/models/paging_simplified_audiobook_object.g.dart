// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_simplified_audiobook_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingSimplifiedAudiobookObject _$PagingSimplifiedAudiobookObjectFromJson(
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
  return PagingSimplifiedAudiobookObject(
    href: json['href'] as String,
    limit: PagingSimplifiedAudiobookObject._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PagingSimplifiedAudiobookObject._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PagingSimplifiedAudiobookObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map(
          (e) => SimplifiedAudiobookObject.fromJson(e as Map<String, dynamic>),
        )
        .toList(),
    additionalProperties:
        PagingSimplifiedAudiobookObject._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : PagingSimplifiedAudiobookObject._readExtras(
            PagingSimplifiedAudiobookObject._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$PagingSimplifiedAudiobookObjectToJson(
  PagingSimplifiedAudiobookObject instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?PagingSimplifiedAudiobookObject._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?PagingSimplifiedAudiobookObject._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?PagingSimplifiedAudiobookObject._write_total(instance.total),
  'items': instance.items.map((e) => e.toJson()).toList(),
};
