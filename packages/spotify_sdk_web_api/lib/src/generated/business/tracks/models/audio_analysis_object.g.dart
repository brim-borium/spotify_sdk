// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'audio_analysis_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AudioAnalysisObject _$AudioAnalysisObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'meta',
      'track',
      'bars',
      'beats',
      'sections',
      'segments',
      'tatums',
    ],
  );
  return AudioAnalysisObject(
    meta: json['meta'] == null
        ? null
        : AudioAnalysisObjectMeta.fromJson(
            json['meta'] as Map<String, dynamic>,
          ),
    track: json['track'] == null
        ? null
        : AudioAnalysisObjectTrack.fromJson(
            json['track'] as Map<String, dynamic>,
          ),
    bars: (json['bars'] as List<dynamic>?)
        ?.map((e) => TimeIntervalObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    beats: (json['beats'] as List<dynamic>?)
        ?.map((e) => TimeIntervalObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    sections: (json['sections'] as List<dynamic>?)
        ?.map((e) => SectionObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    segments: (json['segments'] as List<dynamic>?)
        ?.map((e) => SegmentObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    tatums: (json['tatums'] as List<dynamic>?)
        ?.map((e) => TimeIntervalObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        AudioAnalysisObject._extras(json, 'additionalProperties') == null
        ? const {}
        : AudioAnalysisObject._readExtras(
            AudioAnalysisObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AudioAnalysisObjectToJson(
  AudioAnalysisObject instance,
) => <String, dynamic>{
  'meta': ?instance.meta?.toJson(),
  'track': ?instance.track?.toJson(),
  'bars': ?instance.bars?.map((e) => e.toJson()).toList(),
  'beats': ?instance.beats?.map((e) => e.toJson()).toList(),
  'sections': ?instance.sections?.map((e) => e.toJson()).toList(),
  'segments': ?instance.segments?.map((e) => e.toJson()).toList(),
  'tatums': ?instance.tatums?.map((e) => e.toJson()).toList(),
};
