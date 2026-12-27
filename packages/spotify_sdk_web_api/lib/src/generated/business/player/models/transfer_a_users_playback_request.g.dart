// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'transfer_a_users_playback_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TransferAUsersPlaybackRequest _$TransferAUsersPlaybackRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['device_ids'],
    disallowNullValues: const ['device_ids', 'play'],
  );
  return TransferAUsersPlaybackRequest(
    deviceIds: (json['device_ids'] as List<dynamic>)
        .map((e) => e as String)
        .toList(),
    play: json['play'] as bool?,
    additionalProperties:
        TransferAUsersPlaybackRequest._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : TransferAUsersPlaybackRequest._readExtras(
            TransferAUsersPlaybackRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$TransferAUsersPlaybackRequestToJson(
  TransferAUsersPlaybackRequest instance,
) => <String, dynamic>{
  'device_ids': instance.deviceIds,
  'play': ?instance.play,
};
