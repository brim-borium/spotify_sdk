// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'section_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SectionObject _$SectionObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'start',
      'duration',
      'confidence',
      'loudness',
      'tempo',
      'tempo_confidence',
      'key',
      'key_confidence',
      'mode',
      'mode_confidence',
      'time_signature_confidence',
    ],
  );
  return SectionObject(
    start: json['start'] as num?,
    duration: json['duration'] as num?,
    confidence: json['confidence'] as num?,
    loudness: json['loudness'] as num?,
    tempo: json['tempo'] as num?,
    tempoConfidence: json['tempo_confidence'] as num?,
    key: SectionObject._read_key(json['key']),
    keyConfidence: json['key_confidence'] as num?,
    mode: SectionObject._read_mode(json['mode']),
    modeConfidence: json['mode_confidence'] as num?,
    timeSignature: !json.containsKey('time_signature')
        ? null
        : SectionObject._read_timeSignature(json['time_signature']),
    timeSignatureConfidence: json['time_signature_confidence'] as num?,
    additionalProperties:
        SectionObject._extras(json, 'additionalProperties') == null
        ? const {}
        : SectionObject._readExtras(
            SectionObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SectionObjectToJson(SectionObject instance) =>
    <String, dynamic>{
      'start': ?instance.start,
      'duration': ?instance.duration,
      'confidence': ?instance.confidence,
      'loudness': ?instance.loudness,
      'tempo': ?instance.tempo,
      'tempo_confidence': ?instance.tempoConfidence,
      'key': ?SectionObject._write_key(instance.key),
      'key_confidence': ?instance.keyConfidence,
      'mode': ?SectionObject._write_mode(instance.mode),
      'mode_confidence': ?instance.modeConfidence,
      if (instance.timeSignature case final $value?)
        'time_signature': SectionObject._write_timeSignature($value),
      'time_signature_confidence': ?instance.timeSignatureConfidence,
    };
