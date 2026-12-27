// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_an_artists_top_tracks_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetAnArtistsTopTracksResponse200 _$GetAnArtistsTopTracksResponse200FromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['tracks'],
    disallowNullValues: const ['tracks'],
  );
  return GetAnArtistsTopTracksResponse200(
    tracks: (json['tracks'] as List<dynamic>)
        .map((e) => TrackObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        GetAnArtistsTopTracksResponse200._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : GetAnArtistsTopTracksResponse200._readExtras(
            GetAnArtistsTopTracksResponse200._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$GetAnArtistsTopTracksResponse200ToJson(
  GetAnArtistsTopTracksResponse200 instance,
) => <String, dynamic>{
  'tracks': instance.tracks.map((e) => e.toJson()).toList(),
};
