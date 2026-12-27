// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_several_tracks_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetSeveralTracksResponse200 _$GetSeveralTracksResponse200FromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['tracks'],
    disallowNullValues: const ['tracks'],
  );
  return GetSeveralTracksResponse200(
    tracks: (json['tracks'] as List<dynamic>)
        .map((e) => TrackObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        GetSeveralTracksResponse200._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : GetSeveralTracksResponse200._readExtras(
            GetSeveralTracksResponse200._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$GetSeveralTracksResponse200ToJson(
  GetSeveralTracksResponse200 instance,
) => <String, dynamic>{
  'tracks': instance.tracks.map((e) => e.toJson()).toList(),
};
