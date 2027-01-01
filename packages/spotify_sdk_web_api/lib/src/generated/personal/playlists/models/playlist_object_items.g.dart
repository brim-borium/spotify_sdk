// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playlist_object_items.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PlaylistObjectItems _$PlaylistObjectItemsFromJson(Map<String, dynamic> json) {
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
  return PlaylistObjectItems(
    href: json['href'] as String,
    limit: PlaylistObjectItems._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PlaylistObjectItems._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PlaylistObjectItems._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map(
          (e) => e == null
              ? null
              : PlaylistTrackObject.fromJson(e as Map<String, dynamic>),
        )
        .toList(),
    additionalProperties:
        PlaylistObjectItems._extras(json, 'additionalProperties') == null
        ? const {}
        : PlaylistObjectItems._readExtras(
            PlaylistObjectItems._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PlaylistObjectItemsToJson(
  PlaylistObjectItems instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?PlaylistObjectItems._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?PlaylistObjectItems._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?PlaylistObjectItems._write_total(instance.total),
  'items': instance.items.map((e) => e?.toJson()).toList(),
};
