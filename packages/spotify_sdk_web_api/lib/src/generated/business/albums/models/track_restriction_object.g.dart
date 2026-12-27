// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'track_restriction_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TrackRestrictionObject _$TrackRestrictionObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['reason']);
  return TrackRestrictionObject(
    reason: json['reason'] as String?,
    additionalProperties:
        TrackRestrictionObject._extras(json, 'additionalProperties') == null
        ? const {}
        : TrackRestrictionObject._readExtras(
            TrackRestrictionObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$TrackRestrictionObjectToJson(
  TrackRestrictionObject instance,
) => <String, dynamic>{'reason': ?instance.reason};
