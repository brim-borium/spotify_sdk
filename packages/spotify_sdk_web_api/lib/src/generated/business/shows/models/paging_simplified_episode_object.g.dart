// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_simplified_episode_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingSimplifiedEpisodeObject _$PagingSimplifiedEpisodeObjectFromJson(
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
  return PagingSimplifiedEpisodeObject(
    href: json['href'] as String,
    limit: PagingSimplifiedEpisodeObject._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PagingSimplifiedEpisodeObject._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PagingSimplifiedEpisodeObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map((e) => SimplifiedEpisodeObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        PagingSimplifiedEpisodeObject._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : PagingSimplifiedEpisodeObject._readExtras(
            PagingSimplifiedEpisodeObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PagingSimplifiedEpisodeObjectToJson(
  PagingSimplifiedEpisodeObject instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?PagingSimplifiedEpisodeObject._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?PagingSimplifiedEpisodeObject._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?PagingSimplifiedEpisodeObject._write_total(instance.total),
  'items': instance.items.map((e) => e.toJson()).toList(),
};
