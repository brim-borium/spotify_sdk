// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'recommendation_seed_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RecommendationSeedObject _$RecommendationSeedObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'afterFilteringSize',
      'afterRelinkingSize',
      'href',
      'id',
      'initialPoolSize',
      'type',
    ],
  );
  return RecommendationSeedObject(
    afterFilteringSize: RecommendationSeedObject._read_afterFilteringSize(
      json['afterFilteringSize'],
    ),
    afterRelinkingSize: RecommendationSeedObject._read_afterRelinkingSize(
      json['afterRelinkingSize'],
    ),
    href: json['href'] as String?,
    id: json['id'] as String?,
    initialPoolSize: RecommendationSeedObject._read_initialPoolSize(
      json['initialPoolSize'],
    ),
    type: json['type'] as String?,
    additionalProperties:
        RecommendationSeedObject._extras(json, 'additionalProperties') == null
        ? const {}
        : RecommendationSeedObject._readExtras(
            RecommendationSeedObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$RecommendationSeedObjectToJson(
  RecommendationSeedObject instance,
) => <String, dynamic>{
  'afterFilteringSize': ?RecommendationSeedObject._write_afterFilteringSize(
    instance.afterFilteringSize,
  ),
  'afterRelinkingSize': ?RecommendationSeedObject._write_afterRelinkingSize(
    instance.afterRelinkingSize,
  ),
  'href': ?instance.href,
  'id': ?instance.id,
  'initialPoolSize': ?RecommendationSeedObject._write_initialPoolSize(
    instance.initialPoolSize,
  ),
  'type': ?instance.type,
};
