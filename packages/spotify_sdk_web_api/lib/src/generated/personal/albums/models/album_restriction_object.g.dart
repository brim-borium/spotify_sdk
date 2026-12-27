// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'album_restriction_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AlbumRestrictionObject _$AlbumRestrictionObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['reason']);
  return AlbumRestrictionObject(
    reason: AlbumRestrictionObject._read_reason(json['reason']),
    additionalProperties:
        AlbumRestrictionObject._extras(json, 'additionalProperties') == null
        ? const {}
        : AlbumRestrictionObject._readExtras(
            AlbumRestrictionObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AlbumRestrictionObjectToJson(
  AlbumRestrictionObject instance,
) => <String, dynamic>{
  'reason': ?AlbumRestrictionObject._write_reason(instance.reason),
};
