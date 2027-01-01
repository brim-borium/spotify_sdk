// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_several_audio_features_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetSeveralAudioFeaturesResponse200 _$GetSeveralAudioFeaturesResponse200FromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['audio_features'],
    disallowNullValues: const ['audio_features'],
  );
  return GetSeveralAudioFeaturesResponse200(
    audioFeatures: (json['audio_features'] as List<dynamic>)
        .map((e) => AudioFeaturesObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        GetSeveralAudioFeaturesResponse200._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : GetSeveralAudioFeaturesResponse200._readExtras(
            GetSeveralAudioFeaturesResponse200._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$GetSeveralAudioFeaturesResponse200ToJson(
  GetSeveralAudioFeaturesResponse200 instance,
) => <String, dynamic>{
  'audio_features': instance.audioFeatures.map((e) => e.toJson()).toList(),
};
