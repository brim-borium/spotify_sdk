// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'create_playlist_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CreatePlaylistRequest _$CreatePlaylistRequestFromJson(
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
  return CreatePlaylistRequest(
    name: json['name'] as String,
    public: json['public'] as bool?,
    collaborative: json['collaborative'] as bool?,
    description: json['description'] as String?,
    additionalProperties:
        CreatePlaylistRequest._extras(json, 'additionalProperties') == null
        ? const {}
        : CreatePlaylistRequest._readExtras(
            CreatePlaylistRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$CreatePlaylistRequestToJson(
  CreatePlaylistRequest instance,
) => <String, dynamic>{
  'name': instance.name,
  'public': ?instance.public,
  'collaborative': ?instance.collaborative,
  'description': ?instance.description,
};
