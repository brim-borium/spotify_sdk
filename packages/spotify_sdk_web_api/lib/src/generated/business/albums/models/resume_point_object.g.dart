// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'resume_point_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ResumePointObject _$ResumePointObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const ['fully_played', 'resume_position_ms'],
  );
  return ResumePointObject(
    fullyPlayed: json['fully_played'] as bool?,
    resumePositionMs: ResumePointObject._read_resumePositionMs(
      json['resume_position_ms'],
    ),
    additionalProperties:
        ResumePointObject._extras(json, 'additionalProperties') == null
        ? const {}
        : ResumePointObject._readExtras(
            ResumePointObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$ResumePointObjectToJson(ResumePointObject instance) =>
    <String, dynamic>{
      'fully_played': ?instance.fullyPlayed,
      'resume_position_ms': ?ResumePointObject._write_resumePositionMs(
        instance.resumePositionMs,
      ),
    };
