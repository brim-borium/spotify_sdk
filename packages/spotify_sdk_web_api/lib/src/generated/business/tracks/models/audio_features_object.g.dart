// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'audio_features_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AudioFeaturesObject _$AudioFeaturesObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'acousticness',
      'analysis_url',
      'danceability',
      'duration_ms',
      'energy',
      'id',
      'instrumentalness',
      'liveness',
      'speechiness',
      'track_href',
      'type',
      'uri',
      'valence',
    ],
  );
  return AudioFeaturesObject(
    acousticness: json['acousticness'] as num?,
    analysisUrl: json['analysis_url'] as String?,
    danceability: json['danceability'] as num?,
    durationMs: AudioFeaturesObject._read_durationMs(json['duration_ms']),
    energy: json['energy'] as num?,
    id: json['id'] as String?,
    instrumentalness: json['instrumentalness'] as num?,
    key: !json.containsKey('key')
        ? null
        : AudioFeaturesObject._read_key(json['key']),
    liveness: json['liveness'] as num?,
    loudness: !json.containsKey('loudness')
        ? null
        : AudioFeaturesObject._read_loudness(json['loudness']),
    mode: !json.containsKey('mode')
        ? null
        : AudioFeaturesObject._read_mode(json['mode']),
    speechiness: json['speechiness'] as num?,
    tempo: !json.containsKey('tempo')
        ? null
        : AudioFeaturesObject._read_tempo(json['tempo']),
    timeSignature: !json.containsKey('time_signature')
        ? null
        : AudioFeaturesObject._read_timeSignature(json['time_signature']),
    trackHref: json['track_href'] as String?,
    type: AudioFeaturesObject._read_type(json['type']),
    uri: json['uri'] as String?,
    valence: json['valence'] as num?,
    additionalProperties:
        AudioFeaturesObject._extras(json, 'additionalProperties') == null
        ? const {}
        : AudioFeaturesObject._readExtras(
            AudioFeaturesObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AudioFeaturesObjectToJson(
  AudioFeaturesObject instance,
) => <String, dynamic>{
  'acousticness': ?instance.acousticness,
  'analysis_url': ?instance.analysisUrl,
  'danceability': ?instance.danceability,
  'duration_ms': ?AudioFeaturesObject._write_durationMs(instance.durationMs),
  'energy': ?instance.energy,
  'id': ?instance.id,
  'instrumentalness': ?instance.instrumentalness,
  if (instance.key case final $value?)
    'key': AudioFeaturesObject._write_key($value),
  'liveness': ?instance.liveness,
  if (instance.loudness case final $value?)
    'loudness': AudioFeaturesObject._write_loudness($value),
  if (instance.mode case final $value?)
    'mode': AudioFeaturesObject._write_mode($value),
  'speechiness': ?instance.speechiness,
  if (instance.tempo case final $value?)
    'tempo': AudioFeaturesObject._write_tempo($value),
  if (instance.timeSignature case final $value?)
    'time_signature': AudioFeaturesObject._write_timeSignature($value),
  'track_href': ?instance.trackHref,
  'type': ?AudioFeaturesObject._write_type(instance.type),
  'uri': ?instance.uri,
  'valence': ?instance.valence,
};
