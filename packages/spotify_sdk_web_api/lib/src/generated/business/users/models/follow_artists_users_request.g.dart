// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'follow_artists_users_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FollowArtistsUsersRequest _$FollowArtistsUsersRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['ids'],
    disallowNullValues: const ['ids'],
  );
  return FollowArtistsUsersRequest(
    ids: (json['ids'] as List<dynamic>).map((e) => e as String).toList(),
    additionalProperties:
        FollowArtistsUsersRequest._extras(json, 'additionalProperties') == null
        ? const {}
        : FollowArtistsUsersRequest._readExtras(
            FollowArtistsUsersRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$FollowArtistsUsersRequestToJson(
  FollowArtistsUsersRequest instance,
) => <String, dynamic>{'ids': instance.ids};
