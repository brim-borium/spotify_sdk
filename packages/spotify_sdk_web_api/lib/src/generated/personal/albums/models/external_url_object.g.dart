// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'external_url_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ExternalUrlObject _$ExternalUrlObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['spotify']);
  return ExternalUrlObject(
    spotify: json['spotify'] as String?,
    additionalProperties:
        ExternalUrlObject._extras(json, 'additionalProperties') == null
        ? const {}
        : ExternalUrlObject._readExtras(
            ExternalUrlObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$ExternalUrlObjectToJson(ExternalUrlObject instance) =>
    <String, dynamic>{'spotify': ?instance.spotify};
