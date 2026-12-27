// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'remove_tracks_user_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RemoveTracksUserRequest _$RemoveTracksUserRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['ids']);
  return RemoveTracksUserRequest(
    ids: (json['ids'] as List<dynamic>?)?.map((e) => e as String).toList(),
    additionalProperties:
        RemoveTracksUserRequest._extras(json, 'additionalProperties') == null
        ? const {}
        : RemoveTracksUserRequest._readExtras(
            RemoveTracksUserRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$RemoveTracksUserRequestToJson(
  RemoveTracksUserRequest instance,
) => <String, dynamic>{'ids': ?instance.ids};
