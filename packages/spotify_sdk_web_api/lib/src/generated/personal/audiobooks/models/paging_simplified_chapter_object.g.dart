// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_simplified_chapter_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingSimplifiedChapterObject _$PagingSimplifiedChapterObjectFromJson(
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
  return PagingSimplifiedChapterObject(
    href: json['href'] as String,
    limit: PagingSimplifiedChapterObject._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PagingSimplifiedChapterObject._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PagingSimplifiedChapterObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map((e) => SimplifiedChapterObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        PagingSimplifiedChapterObject._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : PagingSimplifiedChapterObject._readExtras(
            PagingSimplifiedChapterObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PagingSimplifiedChapterObjectToJson(
  PagingSimplifiedChapterObject instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?PagingSimplifiedChapterObject._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?PagingSimplifiedChapterObject._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?PagingSimplifiedChapterObject._write_total(instance.total),
  'items': instance.items.map((e) => e.toJson()).toList(),
};
