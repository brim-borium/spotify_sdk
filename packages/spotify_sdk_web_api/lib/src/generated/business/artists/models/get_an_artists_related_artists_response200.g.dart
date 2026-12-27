// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_an_artists_related_artists_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetAnArtistsRelatedArtistsResponse200
_$GetAnArtistsRelatedArtistsResponse200FromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['artists'],
    disallowNullValues: const ['artists'],
  );
  return GetAnArtistsRelatedArtistsResponse200(
    artists: (json['artists'] as List<dynamic>)
        .map((e) => ArtistObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        GetAnArtistsRelatedArtistsResponse200._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : GetAnArtistsRelatedArtistsResponse200._readExtras(
            GetAnArtistsRelatedArtistsResponse200._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$GetAnArtistsRelatedArtistsResponse200ToJson(
  GetAnArtistsRelatedArtistsResponse200 instance,
) => <String, dynamic>{
  'artists': instance.artists.map((e) => e.toJson()).toList(),
};
