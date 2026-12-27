// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'create_playlist_for_user_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CreatePlaylistForUserRequest _$CreatePlaylistForUserRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['name'],
    disallowNullValues: const [
      'name',
      'public',
      'collaborative',
      'description',
    ],
  );
  return CreatePlaylistForUserRequest(
    name: json['name'] as String,
    public: json['public'] as bool?,
    collaborative: json['collaborative'] as bool?,
    description: json['description'] as String?,
    additionalProperties:
        CreatePlaylistForUserRequest._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : CreatePlaylistForUserRequest._readExtras(
            CreatePlaylistForUserRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$CreatePlaylistForUserRequestToJson(
  CreatePlaylistForUserRequest instance,
) => <String, dynamic>{
  'name': instance.name,
  'public': ?instance.public,
  'collaborative': ?instance.collaborative,
  'description': ?instance.description,
};
