// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_followed_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetFollowedResponse200 _$GetFollowedResponse200FromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['artists'],
    disallowNullValues: const ['artists'],
  );
  return GetFollowedResponse200(
    artists: CursorPagingSimplifiedArtistObject.fromJson(
      json['artists'] as Map<String, dynamic>,
    ),
    additionalProperties:
        GetFollowedResponse200._extras(json, 'additionalProperties') == null
        ? const {}
        : GetFollowedResponse200._readExtras(
            GetFollowedResponse200._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$GetFollowedResponse200ToJson(
  GetFollowedResponse200 instance,
) => <String, dynamic>{'artists': instance.artists.toJson()};
