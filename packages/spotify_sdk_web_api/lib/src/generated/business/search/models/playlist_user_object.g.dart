// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playlist_user_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PlaylistUserObject _$PlaylistUserObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const ['external_urls', 'href', 'id', 'type', 'uri'],
  );
  return PlaylistUserObject(
    externalUrls: json['external_urls'] == null
        ? null
        : ExternalUrlObject.fromJson(
            json['external_urls'] as Map<String, dynamic>,
          ),
    href: json['href'] as String?,
    id: json['id'] as String?,
    type: PlaylistUserObject._read_type(json['type']),
    uri: json['uri'] as String?,
    additionalProperties:
        PlaylistUserObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PlaylistUserObject._readExtras(
            PlaylistUserObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PlaylistUserObjectToJson(PlaylistUserObject instance) =>
    <String, dynamic>{
      'external_urls': ?instance.externalUrls?.toJson(),
      'href': ?instance.href,
      'id': ?instance.id,
      'type': ?PlaylistUserObject._write_type(instance.type),
      'uri': ?instance.uri,
    };
