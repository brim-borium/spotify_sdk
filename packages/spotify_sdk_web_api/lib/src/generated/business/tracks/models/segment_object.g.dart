// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'segment_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SegmentObject _$SegmentObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'start',
      'duration',
      'confidence',
      'loudness_start',
      'loudness_max',
      'loudness_max_time',
      'loudness_end',
      'pitches',
      'timbre',
    ],
  );
  return SegmentObject(
    start: json['start'] as num?,
    duration: json['duration'] as num?,
    confidence: json['confidence'] as num?,
    loudnessStart: json['loudness_start'] as num?,
    loudnessMax: json['loudness_max'] as num?,
    loudnessMaxTime: json['loudness_max_time'] as num?,
    loudnessEnd: json['loudness_end'] as num?,
    pitches: (json['pitches'] as List<dynamic>?)?.map((e) => e as num).toList(),
    timbre: (json['timbre'] as List<dynamic>?)?.map((e) => e as num).toList(),
    additionalProperties:
        SegmentObject._extras(json, 'additionalProperties') == null
        ? const {}
        : SegmentObject._readExtras(
            SegmentObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SegmentObjectToJson(SegmentObject instance) =>
    <String, dynamic>{
      'start': ?instance.start,
      'duration': ?instance.duration,
      'confidence': ?instance.confidence,
      'loudness_start': ?instance.loudnessStart,
      'loudness_max': ?instance.loudnessMax,
      'loudness_max_time': ?instance.loudnessMaxTime,
      'loudness_end': ?instance.loudnessEnd,
      'pitches': ?instance.pitches,
      'timbre': ?instance.timbre,
    };
