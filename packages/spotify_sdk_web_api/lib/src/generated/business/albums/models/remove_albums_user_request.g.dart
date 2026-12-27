// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'remove_albums_user_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RemoveAlbumsUserRequest _$RemoveAlbumsUserRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['ids']);
  return RemoveAlbumsUserRequest(
    ids: (json['ids'] as List<dynamic>?)?.map((e) => e as String).toList(),
    additionalProperties:
        RemoveAlbumsUserRequest._extras(json, 'additionalProperties') == null
        ? const {}
        : RemoveAlbumsUserRequest._readExtras(
            RemoveAlbumsUserRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$RemoveAlbumsUserRequestToJson(
  RemoveAlbumsUserRequest instance,
) => <String, dynamic>{'ids': ?instance.ids};
