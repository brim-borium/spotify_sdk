// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_recommendation_genres_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetRecommendationGenresResponse200 _$GetRecommendationGenresResponse200FromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['genres'],
    disallowNullValues: const ['genres'],
  );
  return GetRecommendationGenresResponse200(
    genres: (json['genres'] as List<dynamic>).map((e) => e as String).toList(),
    additionalProperties:
        GetRecommendationGenresResponse200._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : GetRecommendationGenresResponse200._readExtras(
            GetRecommendationGenresResponse200._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$GetRecommendationGenresResponse200ToJson(
  GetRecommendationGenresResponse200 instance,
) => <String, dynamic>{'genres': instance.genres};
