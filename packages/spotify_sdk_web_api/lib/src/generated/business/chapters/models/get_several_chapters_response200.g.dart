// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_several_chapters_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetSeveralChaptersResponse200 _$GetSeveralChaptersResponse200FromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['chapters'],
    disallowNullValues: const ['chapters'],
  );
  return GetSeveralChaptersResponse200(
    chapters: (json['chapters'] as List<dynamic>)
        .map((e) => ChapterObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        GetSeveralChaptersResponse200._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : GetSeveralChaptersResponse200._readExtras(
            GetSeveralChaptersResponse200._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$GetSeveralChaptersResponse200ToJson(
  GetSeveralChaptersResponse200 instance,
) => <String, dynamic>{
  'chapters': instance.chapters.map((e) => e.toJson()).toList(),
};
