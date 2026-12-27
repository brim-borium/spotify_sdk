// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'time_interval_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TimeIntervalObject _$TimeIntervalObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const ['start', 'duration', 'confidence'],
  );
  return TimeIntervalObject(
    start: json['start'] as num?,
    duration: json['duration'] as num?,
    confidence: json['confidence'] as num?,
    additionalProperties:
        TimeIntervalObject._extras(json, 'additionalProperties') == null
        ? const {}
        : TimeIntervalObject._readExtras(
            TimeIntervalObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$TimeIntervalObjectToJson(TimeIntervalObject instance) =>
    <String, dynamic>{
      'start': ?instance.start,
      'duration': ?instance.duration,
      'confidence': ?instance.confidence,
    };
