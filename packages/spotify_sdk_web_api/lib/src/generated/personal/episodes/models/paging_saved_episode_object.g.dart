// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_saved_episode_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingSavedEpisodeObject _$PagingSavedEpisodeObjectFromJson(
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
  return PagingSavedEpisodeObject(
    href: json['href'] as String,
    limit: PagingSavedEpisodeObject._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PagingSavedEpisodeObject._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PagingSavedEpisodeObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map((e) => SavedEpisodeObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        PagingSavedEpisodeObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PagingSavedEpisodeObject._readExtras(
            PagingSavedEpisodeObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PagingSavedEpisodeObjectToJson(
  PagingSavedEpisodeObject instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?PagingSavedEpisodeObject._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?PagingSavedEpisodeObject._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?PagingSavedEpisodeObject._write_total(instance.total),
  'items': instance.items.map((e) => e.toJson()).toList(),
};
