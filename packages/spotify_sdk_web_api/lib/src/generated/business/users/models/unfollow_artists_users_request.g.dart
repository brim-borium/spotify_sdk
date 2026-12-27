// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'unfollow_artists_users_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

UnfollowArtistsUsersRequest _$UnfollowArtistsUsersRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['ids']);
  return UnfollowArtistsUsersRequest(
    ids: (json['ids'] as List<dynamic>?)?.map((e) => e as String).toList(),
    additionalProperties:
        UnfollowArtistsUsersRequest._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : UnfollowArtistsUsersRequest._readExtras(
            UnfollowArtistsUsersRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$UnfollowArtistsUsersRequestToJson(
  UnfollowArtistsUsersRequest instance,
) => <String, dynamic>{'ids': ?instance.ids};
