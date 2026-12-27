// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'simplified_track_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SimplifiedTrackObject _$SimplifiedTrackObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'artists',
      'available_markets',
      'disc_number',
      'duration_ms',
      'explicit',
      'external_urls',
      'href',
      'id',
      'is_playable',
      'linked_from',
      'restrictions',
      'name',
      'track_number',
      'type',
      'uri',
      'is_local',
    ],
  );
  return SimplifiedTrackObject(
    artists: (json['artists'] as List<dynamic>?)
        ?.map((e) => SimplifiedArtistObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    availableMarkets: (json['available_markets'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    discNumber: SimplifiedTrackObject._read_discNumber(json['disc_number']),
    durationMs: SimplifiedTrackObject._read_durationMs(json['duration_ms']),
    explicit: json['explicit'] as bool?,
    externalUrls: json['external_urls'] == null
        ? null
        : ExternalUrlObject.fromJson(
            json['external_urls'] as Map<String, dynamic>,
          ),
    href: json['href'] as String?,
    id: json['id'] as String?,
    isPlayable: json['is_playable'] as bool?,
    linkedFrom: json['linked_from'] == null
        ? null
        : LinkedTrackObject.fromJson(
            json['linked_from'] as Map<String, dynamic>,
          ),
    restrictions: json['restrictions'] == null
        ? null
        : TrackRestrictionObject.fromJson(
            json['restrictions'] as Map<String, dynamic>,
          ),
    name: json['name'] as String?,
    previewUrl: json['preview_url'] as String?,
    trackNumber: SimplifiedTrackObject._read_trackNumber(json['track_number']),
    type: json['type'] as String?,
    uri: json['uri'] as String?,
    isLocal: json['is_local'] as bool?,
    additionalProperties:
        SimplifiedTrackObject._extras(json, 'additionalProperties') == null
        ? const {}
        : SimplifiedTrackObject._readExtras(
            SimplifiedTrackObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SimplifiedTrackObjectToJson(
  SimplifiedTrackObject instance,
) => <String, dynamic>{
  'artists': ?instance.artists?.map((e) => e.toJson()).toList(),
  'available_markets': ?instance.availableMarkets,
  'disc_number': ?SimplifiedTrackObject._write_discNumber(instance.discNumber),
  'duration_ms': ?SimplifiedTrackObject._write_durationMs(instance.durationMs),
  'explicit': ?instance.explicit,
  'external_urls': ?instance.externalUrls?.toJson(),
  'href': ?instance.href,
  'id': ?instance.id,
  'is_playable': ?instance.isPlayable,
  'linked_from': ?instance.linkedFrom?.toJson(),
  'restrictions': ?instance.restrictions?.toJson(),
  'name': ?instance.name,
  'preview_url': ?instance.previewUrl,
  'track_number': ?SimplifiedTrackObject._write_trackNumber(
    instance.trackNumber,
  ),
  'type': ?instance.type,
  'uri': ?instance.uri,
  'is_local': ?instance.isLocal,
};
