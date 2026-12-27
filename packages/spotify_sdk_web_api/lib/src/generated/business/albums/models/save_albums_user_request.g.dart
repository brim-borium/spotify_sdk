// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'save_albums_user_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SaveAlbumsUserRequest _$SaveAlbumsUserRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['ids']);
  return SaveAlbumsUserRequest(
    ids: (json['ids'] as List<dynamic>?)?.map((e) => e as String).toList(),
    additionalProperties:
        SaveAlbumsUserRequest._extras(json, 'additionalProperties') == null
        ? const {}
        : SaveAlbumsUserRequest._readExtras(
            SaveAlbumsUserRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SaveAlbumsUserRequestToJson(
  SaveAlbumsUserRequest instance,
) => <String, dynamic>{'ids': ?instance.ids};
