// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'follow_playlist_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FollowPlaylistRequest _$FollowPlaylistRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['public']);
  return FollowPlaylistRequest(
    public: json['public'] as bool?,
    additionalProperties:
        FollowPlaylistRequest._extras(json, 'additionalProperties') == null
        ? const {}
        : FollowPlaylistRequest._readExtras(
            FollowPlaylistRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$FollowPlaylistRequestToJson(
  FollowPlaylistRequest instance,
) => <String, dynamic>{'public': ?instance.public};
