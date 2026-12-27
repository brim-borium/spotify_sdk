// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'remove_episodes_user_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RemoveEpisodesUserRequest _$RemoveEpisodesUserRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['ids']);
  return RemoveEpisodesUserRequest(
    ids: (json['ids'] as List<dynamic>?)?.map((e) => e as String).toList(),
    additionalProperties:
        RemoveEpisodesUserRequest._extras(json, 'additionalProperties') == null
        ? const {}
        : RemoveEpisodesUserRequest._readExtras(
            RemoveEpisodesUserRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$RemoveEpisodesUserRequestToJson(
  RemoveEpisodesUserRequest instance,
) => <String, dynamic>{'ids': ?instance.ids};
