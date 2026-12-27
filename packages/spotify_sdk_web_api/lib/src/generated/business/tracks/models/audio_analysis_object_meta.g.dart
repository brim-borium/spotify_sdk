// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'audio_analysis_object_meta.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AudioAnalysisObjectMeta _$AudioAnalysisObjectMetaFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'analyzer_version',
      'platform',
      'detailed_status',
      'status_code',
      'timestamp',
      'analysis_time',
      'input_process',
    ],
  );
  return AudioAnalysisObjectMeta(
    analyzerVersion: json['analyzer_version'] as String?,
    platform: json['platform'] as String?,
    detailedStatus: json['detailed_status'] as String?,
    statusCode: AudioAnalysisObjectMeta._read_statusCode(json['status_code']),
    timestamp: AudioAnalysisObjectMeta._read_timestamp(json['timestamp']),
    analysisTime: json['analysis_time'] as num?,
    inputProcess: json['input_process'] as String?,
    additionalProperties:
        AudioAnalysisObjectMeta._extras(json, 'additionalProperties') == null
        ? const {}
        : AudioAnalysisObjectMeta._readExtras(
            AudioAnalysisObjectMeta._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AudioAnalysisObjectMetaToJson(
  AudioAnalysisObjectMeta instance,
) => <String, dynamic>{
  'analyzer_version': ?instance.analyzerVersion,
  'platform': ?instance.platform,
  'detailed_status': ?instance.detailedStatus,
  'status_code': ?AudioAnalysisObjectMeta._write_statusCode(
    instance.statusCode,
  ),
  'timestamp': ?AudioAnalysisObjectMeta._write_timestamp(instance.timestamp),
  'analysis_time': ?instance.analysisTime,
  'input_process': ?instance.inputProcess,
};
