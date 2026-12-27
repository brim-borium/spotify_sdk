// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'save_episodes_user_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SaveEpisodesUserRequest _$SaveEpisodesUserRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['uris'],
    disallowNullValues: const ['ids'],
  );
  return SaveEpisodesUserRequest(
    ids: (json['ids'] as List<dynamic>?)?.map((e) => e as String).toList(),
    uris: json['uris'],
    additionalProperties:
        SaveEpisodesUserRequest._extras(json, 'additionalProperties') == null
        ? const {}
        : SaveEpisodesUserRequest._readExtras(
            SaveEpisodesUserRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SaveEpisodesUserRequestToJson(
  SaveEpisodesUserRequest instance,
) => <String, dynamic>{'ids': ?instance.ids, 'uris': instance.uris};
