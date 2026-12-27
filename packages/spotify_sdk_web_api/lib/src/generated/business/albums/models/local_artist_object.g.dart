// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_artist_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LocalArtistObject _$LocalArtistObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['external_urls', 'type']);
  return LocalArtistObject(
    externalUrls: json['external_urls'] == null
        ? null
        : ExternalUrlObject.fromJson(
            json['external_urls'] as Map<String, dynamic>,
          ),
    href: json['href'] as String?,
    id: json['id'] as String?,
    name: json['name'] as String?,
    type: LocalArtistObject._read_type(json['type']),
    uri: json['uri'] as String?,
    additionalProperties:
        LocalArtistObject._extras(json, 'additionalProperties') == null
        ? const {}
        : LocalArtistObject._readExtras(
            LocalArtistObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$LocalArtistObjectToJson(LocalArtistObject instance) =>
    <String, dynamic>{
      'external_urls': ?instance.externalUrls?.toJson(),
      'href': ?instance.href,
      'id': ?instance.id,
      'name': ?instance.name,
      'type': ?LocalArtistObject._write_type(instance.type),
      'uri': ?instance.uri,
    };
