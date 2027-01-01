// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_users_top_artists_and_tracks_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetUsersTopArtistsAndTracksResponse200
_$GetUsersTopArtistsAndTracksResponse200FromJson(Map<String, dynamic> json) {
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
  return GetUsersTopArtistsAndTracksResponse200(
    href: json['href'] as String,
    limit: GetUsersTopArtistsAndTracksResponse200._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: GetUsersTopArtistsAndTracksResponse200._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: GetUsersTopArtistsAndTracksResponse200._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map(
          (e) => GetUsersTopArtistsAndTracksResponse200ItemsItem.fromJson(
            e as Map<String, dynamic>,
          ),
        )
        .toList(),
    additionalProperties:
        GetUsersTopArtistsAndTracksResponse200._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : GetUsersTopArtistsAndTracksResponse200._readExtras(
            GetUsersTopArtistsAndTracksResponse200._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$GetUsersTopArtistsAndTracksResponse200ToJson(
  GetUsersTopArtistsAndTracksResponse200 instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?GetUsersTopArtistsAndTracksResponse200._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?GetUsersTopArtistsAndTracksResponse200._write_offset(
    instance.offset,
  ),
  'previous': instance.previous,
  'total': ?GetUsersTopArtistsAndTracksResponse200._write_total(instance.total),
  'items': instance.items.map((e) => e.toJson()).toList(),
};
