// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'external_id_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ExternalIdObject _$ExternalIdObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['isrc', 'ean', 'upc']);
  return ExternalIdObject(
    isrc: json['isrc'] as String?,
    ean: json['ean'] as String?,
    upc: json['upc'] as String?,
    additionalProperties:
        ExternalIdObject._extras(json, 'additionalProperties') == null
        ? const {}
        : ExternalIdObject._readExtras(
            ExternalIdObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$ExternalIdObjectToJson(ExternalIdObject instance) =>
    <String, dynamic>{
      'isrc': ?instance.isrc,
      'ean': ?instance.ean,
      'upc': ?instance.upc,
    };
