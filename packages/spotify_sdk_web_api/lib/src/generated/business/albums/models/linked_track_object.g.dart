// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'linked_track_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LinkedTrackObject _$LinkedTrackObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const ['external_urls', 'href', 'id', 'type', 'uri'],
  );
  return LinkedTrackObject(
    externalUrls: json['external_urls'] == null
        ? null
        : ExternalUrlObject.fromJson(
            json['external_urls'] as Map<String, dynamic>,
          ),
    href: json['href'] as String?,
    id: json['id'] as String?,
    type: json['type'] as String?,
    uri: json['uri'] as String?,
    additionalProperties:
        LinkedTrackObject._extras(json, 'additionalProperties') == null
        ? const {}
        : LinkedTrackObject._readExtras(
            LinkedTrackObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$LinkedTrackObjectToJson(LinkedTrackObject instance) =>
    <String, dynamic>{
      'external_urls': ?instance.externalUrls?.toJson(),
      'href': ?instance.href,
      'id': ?instance.id,
      'type': ?instance.type,
      'uri': ?instance.uri,
    };
