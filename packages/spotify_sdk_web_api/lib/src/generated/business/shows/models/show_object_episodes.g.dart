// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'show_object_episodes.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ShowObjectEpisodes _$ShowObjectEpisodesFromJson(Map<String, dynamic> json) {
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
  return ShowObjectEpisodes(
    href: json['href'] as String,
    limit: ShowObjectEpisodes._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: ShowObjectEpisodes._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: ShowObjectEpisodes._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map((e) => SimplifiedEpisodeObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        ShowObjectEpisodes._extras(json, 'additionalProperties') == null
        ? const {}
        : ShowObjectEpisodes._readExtras(
            ShowObjectEpisodes._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$ShowObjectEpisodesToJson(ShowObjectEpisodes instance) =>
    <String, dynamic>{
      'href': instance.href,
      'limit': ?ShowObjectEpisodes._write_limit(instance.limit),
      'next': instance.next,
      'offset': ?ShowObjectEpisodes._write_offset(instance.offset),
      'previous': instance.previous,
      'total': ?ShowObjectEpisodes._write_total(instance.total),
      'items': instance.items.map((e) => e.toJson()).toList(),
    };
