// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'start_a_users_playback_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StartAUsersPlaybackRequest _$StartAUsersPlaybackRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    disallowNullValues: const ['context_uri', 'uris', 'offset', 'position_ms'],
  );
  return StartAUsersPlaybackRequest(
    contextUri: json['context_uri'] as String?,
    uris: (json['uris'] as List<dynamic>?)?.map((e) => e as String).toList(),
    offset: json['offset'] as Map<String, dynamic>?,
    positionMs: StartAUsersPlaybackRequest._read_positionMs(
      json['position_ms'],
    ),
    additionalProperties:
        StartAUsersPlaybackRequest._extras(json, 'additionalProperties') == null
        ? const {}
        : StartAUsersPlaybackRequest._readExtras(
            StartAUsersPlaybackRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$StartAUsersPlaybackRequestToJson(
  StartAUsersPlaybackRequest instance,
) => <String, dynamic>{
  'context_uri': ?instance.contextUri,
  'uris': ?instance.uris,
  'offset': ?instance.offset,
  'position_ms': ?StartAUsersPlaybackRequest._write_positionMs(
    instance.positionMs,
  ),
};
