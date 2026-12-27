// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chapter_restriction_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ChapterRestrictionObject _$ChapterRestrictionObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['reason']);
  return ChapterRestrictionObject(
    reason: json['reason'] as String?,
    additionalProperties:
        ChapterRestrictionObject._extras(json, 'additionalProperties') == null
        ? const {}
        : ChapterRestrictionObject._readExtras(
            ChapterRestrictionObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$ChapterRestrictionObjectToJson(
  ChapterRestrictionObject instance,
) => <String, dynamic>{'reason': ?instance.reason};
