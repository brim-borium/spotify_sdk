// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'narrator_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

NarratorObject _$NarratorObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['name']);
  return NarratorObject(
    name: json['name'] as String?,
    additionalProperties:
        NarratorObject._extras(json, 'additionalProperties') == null
        ? const {}
        : NarratorObject._readExtras(
            NarratorObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$NarratorObjectToJson(NarratorObject instance) =>
    <String, dynamic>{'name': ?instance.name};
