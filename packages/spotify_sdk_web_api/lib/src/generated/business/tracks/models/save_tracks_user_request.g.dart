// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'save_tracks_user_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SaveTracksUserRequest _$SaveTracksUserRequestFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['uris'],
    disallowNullValues: const ['ids', 'timestamped_ids'],
  );
  return SaveTracksUserRequest(
    ids: (json['ids'] as List<dynamic>?)?.map((e) => e as String).toList(),
    timestampedIds: (json['timestamped_ids'] as List<dynamic>?)
        ?.map(
          (e) => SaveTracksUserRequestTimestampedIdsItem.fromJson(
            e as Map<String, dynamic>,
          ),
        )
        .toList(),
    uris: json['uris'],
    additionalProperties:
        SaveTracksUserRequest._extras(json, 'additionalProperties') == null
        ? const {}
        : SaveTracksUserRequest._readExtras(
            SaveTracksUserRequest._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SaveTracksUserRequestToJson(
  SaveTracksUserRequest instance,
) => <String, dynamic>{
  'ids': ?instance.ids,
  'timestamped_ids': ?instance.timestampedIds?.map((e) => e.toJson()).toList(),
  'uris': instance.uris,
};
