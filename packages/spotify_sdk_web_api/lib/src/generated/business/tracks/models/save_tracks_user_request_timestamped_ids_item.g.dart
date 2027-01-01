// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'save_tracks_user_request_timestamped_ids_item.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SaveTracksUserRequestTimestampedIdsItem
_$SaveTracksUserRequestTimestampedIdsItemFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['id', 'added_at'],
    disallowNullValues: const ['id', 'added_at'],
  );
  return SaveTracksUserRequestTimestampedIdsItem(
    id: json['id'] as String,
    addedAt: SaveTracksUserRequestTimestampedIdsItem._read_addedAt(
      json['added_at'],
    ),
    additionalProperties:
        SaveTracksUserRequestTimestampedIdsItem._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : SaveTracksUserRequestTimestampedIdsItem._readExtras(
            SaveTracksUserRequestTimestampedIdsItem._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$SaveTracksUserRequestTimestampedIdsItemToJson(
  SaveTracksUserRequestTimestampedIdsItem instance,
) => <String, dynamic>{
  'id': instance.id,
  'added_at': ?SaveTracksUserRequestTimestampedIdsItem._write_addedAt(
    instance.addedAt,
  ),
};
