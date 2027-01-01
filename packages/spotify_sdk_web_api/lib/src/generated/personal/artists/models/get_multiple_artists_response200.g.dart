// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_multiple_artists_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetMultipleArtistsResponse200 _$GetMultipleArtistsResponse200FromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['artists'],
    disallowNullValues: const ['artists'],
  );
  return GetMultipleArtistsResponse200(
    artists: (json['artists'] as List<dynamic>)
        .map((e) => ArtistObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        GetMultipleArtistsResponse200._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : GetMultipleArtistsResponse200._readExtras(
            GetMultipleArtistsResponse200._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$GetMultipleArtistsResponse200ToJson(
  GetMultipleArtistsResponse200 instance,
) => <String, dynamic>{
  'artists': instance.artists.map((e) => e.toJson()).toList(),
};
