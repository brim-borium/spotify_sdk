// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'simplified_artist_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SimplifiedArtistObject _$SimplifiedArtistObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'external_urls',
      'href',
      'id',
      'name',
      'type',
      'uri',
    ],
  );
  return SimplifiedArtistObject(
    externalUrls: json['external_urls'] == null
        ? null
        : ExternalUrlObject.fromJson(
            json['external_urls'] as Map<String, dynamic>,
          ),
    href: json['href'] as String?,
    id: json['id'] as String?,
    name: json['name'] as String?,
    type: SimplifiedArtistObject._read_type(json['type']),
    uri: json['uri'] as String?,
    additionalProperties:
        SimplifiedArtistObject._extras(json, 'additionalProperties') == null
        ? const {}
        : SimplifiedArtistObject._readExtras(
            SimplifiedArtistObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SimplifiedArtistObjectToJson(
  SimplifiedArtistObject instance,
) => <String, dynamic>{
  'external_urls': ?instance.externalUrls?.toJson(),
  'href': ?instance.href,
  'id': ?instance.id,
  'name': ?instance.name,
  'type': ?SimplifiedArtistObject._write_type(instance.type),
  'uri': ?instance.uri,
};
