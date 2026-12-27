// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'audio_analysis_object_track.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AudioAnalysisObjectTrack _$AudioAnalysisObjectTrackFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'num_samples',
      'duration',
      'sample_md5',
      'offset_seconds',
      'window_seconds',
      'analysis_sample_rate',
      'analysis_channels',
      'end_of_fade_in',
      'start_of_fade_out',
      'tempo_confidence',
      'time_signature_confidence',
      'key_confidence',
      'mode_confidence',
      'codestring',
      'code_version',
      'echoprintstring',
      'echoprint_version',
      'synchstring',
      'synch_version',
      'rhythmstring',
      'rhythm_version',
    ],
  );
  return AudioAnalysisObjectTrack(
    numSamples: AudioAnalysisObjectTrack._read_numSamples(json['num_samples']),
    duration: json['duration'] as num?,
    sampleMd5: json['sample_md5'] as String?,
    offsetSeconds: AudioAnalysisObjectTrack._read_offsetSeconds(
      json['offset_seconds'],
    ),
    windowSeconds: AudioAnalysisObjectTrack._read_windowSeconds(
      json['window_seconds'],
    ),
    analysisSampleRate: AudioAnalysisObjectTrack._read_analysisSampleRate(
      json['analysis_sample_rate'],
    ),
    analysisChannels: AudioAnalysisObjectTrack._read_analysisChannels(
      json['analysis_channels'],
    ),
    endOfFadeIn: json['end_of_fade_in'] as num?,
    startOfFadeOut: json['start_of_fade_out'] as num?,
    loudness: !json.containsKey('loudness')
        ? null
        : AudioAnalysisObjectTrack._read_loudness(json['loudness']),
    tempo: !json.containsKey('tempo')
        ? null
        : AudioAnalysisObjectTrack._read_tempo(json['tempo']),
    tempoConfidence: json['tempo_confidence'] as num?,
    timeSignature: !json.containsKey('time_signature')
        ? null
        : AudioAnalysisObjectTrack._read_timeSignature(json['time_signature']),
    timeSignatureConfidence: json['time_signature_confidence'] as num?,
    key: !json.containsKey('key')
        ? null
        : AudioAnalysisObjectTrack._read_key(json['key']),
    keyConfidence: json['key_confidence'] as num?,
    mode: !json.containsKey('mode')
        ? null
        : AudioAnalysisObjectTrack._read_mode(json['mode']),
    modeConfidence: json['mode_confidence'] as num?,
    codestring: json['codestring'] as String?,
    codeVersion: json['code_version'] as num?,
    echoprintstring: json['echoprintstring'] as String?,
    echoprintVersion: json['echoprint_version'] as num?,
    synchstring: json['synchstring'] as String?,
    synchVersion: json['synch_version'] as num?,
    rhythmstring: json['rhythmstring'] as String?,
    rhythmVersion: json['rhythm_version'] as num?,
    additionalProperties:
        AudioAnalysisObjectTrack._extras(json, 'additionalProperties') == null
        ? const {}
        : AudioAnalysisObjectTrack._readExtras(
            AudioAnalysisObjectTrack._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AudioAnalysisObjectTrackToJson(
  AudioAnalysisObjectTrack instance,
) => <String, dynamic>{
  'num_samples': ?AudioAnalysisObjectTrack._write_numSamples(
    instance.numSamples,
  ),
  'duration': ?instance.duration,
  'sample_md5': ?instance.sampleMd5,
  'offset_seconds': ?AudioAnalysisObjectTrack._write_offsetSeconds(
    instance.offsetSeconds,
  ),
  'window_seconds': ?AudioAnalysisObjectTrack._write_windowSeconds(
    instance.windowSeconds,
  ),
  'analysis_sample_rate': ?AudioAnalysisObjectTrack._write_analysisSampleRate(
    instance.analysisSampleRate,
  ),
  'analysis_channels': ?AudioAnalysisObjectTrack._write_analysisChannels(
    instance.analysisChannels,
  ),
  'end_of_fade_in': ?instance.endOfFadeIn,
  'start_of_fade_out': ?instance.startOfFadeOut,
  if (instance.loudness case final $value?)
    'loudness': AudioAnalysisObjectTrack._write_loudness($value),
  if (instance.tempo case final $value?)
    'tempo': AudioAnalysisObjectTrack._write_tempo($value),
  'tempo_confidence': ?instance.tempoConfidence,
  if (instance.timeSignature case final $value?)
    'time_signature': AudioAnalysisObjectTrack._write_timeSignature($value),
  'time_signature_confidence': ?instance.timeSignatureConfidence,
  if (instance.key case final $value?)
    'key': AudioAnalysisObjectTrack._write_key($value),
  'key_confidence': ?instance.keyConfidence,
  if (instance.mode case final $value?)
    'mode': AudioAnalysisObjectTrack._write_mode($value),
  'mode_confidence': ?instance.modeConfidence,
  'codestring': ?instance.codestring,
  'code_version': ?instance.codeVersion,
  'echoprintstring': ?instance.echoprintstring,
  'echoprint_version': ?instance.echoprintVersion,
  'synchstring': ?instance.synchstring,
  'synch_version': ?instance.synchVersion,
  'rhythmstring': ?instance.rhythmstring,
  'rhythm_version': ?instance.rhythmVersion,
};
