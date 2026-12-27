// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'copyright_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CopyrightObject _$CopyrightObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['text', 'type']);
  return CopyrightObject(
    text: json['text'] as String?,
    type: json['type'] as String?,
    additionalProperties:
        CopyrightObject._extras(json, 'additionalProperties') == null
        ? const {}
        : CopyrightObject._readExtras(
            CopyrightObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$CopyrightObjectToJson(CopyrightObject instance) =>
    <String, dynamic>{'text': ?instance.text, 'type': ?instance.type};
