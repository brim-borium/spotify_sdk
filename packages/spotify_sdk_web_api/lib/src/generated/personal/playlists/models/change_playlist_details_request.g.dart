// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'change_playlist_details_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ChangePlaylistDetailsRequest _$ChangePlaylistDetailsRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'name',
      'public',
      'collaborative',
      'description',
    ],
  );
  return ChangePlaylistDetailsRequest(
    name: json['name'] as String?,
    public: json['public'] as bool?,
    collaborative: json['collaborative'] as bool?,
    description: json['description'] as String?,
    additionalProperties:
        ChangePlaylistDetailsRequest._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : ChangePlaylistDetailsRequest._readExtras(
            ChangePlaylistDetailsRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$ChangePlaylistDetailsRequestToJson(
  ChangePlaylistDetailsRequest instance,
) => <String, dynamic>{
  'name': ?instance.name,
  'public': ?instance.public,
  'collaborative': ?instance.collaborative,
  'description': ?instance.description,
};
