// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playlist_owner_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PlaylistOwnerObject _$PlaylistOwnerObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const ['external_urls', 'href', 'id', 'type', 'uri'],
  );
  return PlaylistOwnerObject(
    externalUrls: json['external_urls'] == null
        ? null
        : ExternalUrlObject.fromJson(
            json['external_urls'] as Map<String, dynamic>,
          ),
    href: json['href'] as String?,
    id: json['id'] as String?,
    type: PlaylistOwnerObject._read_type(json['type']),
    uri: json['uri'] as String?,
    displayName: json['display_name'] as String?,
    additionalProperties:
        PlaylistOwnerObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PlaylistOwnerObject._readExtras(
            PlaylistOwnerObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PlaylistOwnerObjectToJson(
  PlaylistOwnerObject instance,
) => <String, dynamic>{
  'external_urls': ?instance.externalUrls?.toJson(),
  'href': ?instance.href,
  'id': ?instance.id,
  'type': ?PlaylistOwnerObject._write_type(instance.type),
  'uri': ?instance.uri,
  'display_name': ?instance.displayName,
};
