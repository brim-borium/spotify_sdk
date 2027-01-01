// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_show_episodes.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingShowEpisodes _$PagingShowEpisodesFromJson(Map<String, dynamic> json) {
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
  return PagingShowEpisodes(
    href: json['href'] as String,
    limit: PagingShowEpisodes._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PagingShowEpisodes._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PagingShowEpisodes._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map((e) => ShowEpisodeItem.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        PagingShowEpisodes._extras(json, 'additionalProperties') == null
        ? const {}
        : PagingShowEpisodes._readExtras(
            PagingShowEpisodes._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PagingShowEpisodesToJson(PagingShowEpisodes instance) =>
    <String, dynamic>{
      'href': instance.href,
      'limit': ?PagingShowEpisodes._write_limit(instance.limit),
      'next': instance.next,
      'offset': ?PagingShowEpisodes._write_offset(instance.offset),
      'previous': instance.previous,
      'total': ?PagingShowEpisodes._write_total(instance.total),
      'items': instance.items.map((e) => e.toJson()).toList(),
    };
