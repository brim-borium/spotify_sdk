// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'audiobook_object_chapters.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AudiobookObjectChapters _$AudiobookObjectChaptersFromJson(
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
  return AudiobookObjectChapters(
    href: json['href'] as String,
    limit: AudiobookObjectChapters._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: AudiobookObjectChapters._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: AudiobookObjectChapters._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map((e) => SimplifiedChapterObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        AudiobookObjectChapters._extras(json, 'additionalProperties') == null
        ? const {}
        : AudiobookObjectChapters._readExtras(
            AudiobookObjectChapters._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AudiobookObjectChaptersToJson(
  AudiobookObjectChapters instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?AudiobookObjectChapters._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?AudiobookObjectChapters._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?AudiobookObjectChapters._write_total(instance.total),
  'items': instance.items.map((e) => e.toJson()).toList(),
};
