// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'recommendations_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RecommendationsObject _$RecommendationsObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['seeds', 'tracks'],
    disallowNullValues: const ['seeds', 'tracks'],
  );
  return RecommendationsObject(
    seeds: (json['seeds'] as List<dynamic>)
        .map(
          (e) => RecommendationSeedObject.fromJson(e as Map<String, dynamic>),
        )
        .toList(),
    tracks: (json['tracks'] as List<dynamic>)
        .map((e) => TrackObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        RecommendationsObject._extras(json, 'additionalProperties') == null
        ? const {}
        : RecommendationsObject._readExtras(
            RecommendationsObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$RecommendationsObjectToJson(
  RecommendationsObject instance,
) => <String, dynamic>{
  'seeds': instance.seeds.map((e) => e.toJson()).toList(),
  'tracks': instance.tracks.map((e) => e.toJson()).toList(),
};
