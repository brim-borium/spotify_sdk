// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_multiple_episodes_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetMultipleEpisodesResponse200 _$GetMultipleEpisodesResponse200FromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['episodes'],
    disallowNullValues: const ['episodes'],
  );
  return GetMultipleEpisodesResponse200(
    episodes: (json['episodes'] as List<dynamic>)
        .map((e) => EpisodeObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        GetMultipleEpisodesResponse200._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : GetMultipleEpisodesResponse200._readExtras(
            GetMultipleEpisodesResponse200._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$GetMultipleEpisodesResponse200ToJson(
  GetMultipleEpisodesResponse200 instance,
) => <String, dynamic>{
  'episodes': instance.episodes.map((e) => e.toJson()).toList(),
};
