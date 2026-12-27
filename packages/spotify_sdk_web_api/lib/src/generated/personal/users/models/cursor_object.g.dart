// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cursor_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CursorObject _$CursorObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['after', 'before']);
  return CursorObject(
    after: json['after'] as String?,
    before: json['before'] as String?,
    additionalProperties:
        CursorObject._extras(json, 'additionalProperties') == null
        ? const {}
        : CursorObject._readExtras(
            CursorObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$CursorObjectToJson(CursorObject instance) =>
    <String, dynamic>{'after': ?instance.after, 'before': ?instance.before};
