// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'context_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ContextObject _$ContextObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const ['type', 'href', 'external_urls', 'uri'],
  );
  return ContextObject(
    type: json['type'] as String?,
    href: json['href'] as String?,
    externalUrls: json['external_urls'] == null
        ? null
        : ExternalUrlObject.fromJson(
            json['external_urls'] as Map<String, dynamic>,
          ),
    uri: json['uri'] as String?,
    additionalProperties:
        ContextObject._extras(json, 'additionalProperties') == null
        ? const {}
        : ContextObject._readExtras(
            ContextObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$ContextObjectToJson(ContextObject instance) =>
    <String, dynamic>{
      'type': ?instance.type,
      'href': ?instance.href,
      'external_urls': ?instance.externalUrls?.toJson(),
      'uri': ?instance.uri,
    };
