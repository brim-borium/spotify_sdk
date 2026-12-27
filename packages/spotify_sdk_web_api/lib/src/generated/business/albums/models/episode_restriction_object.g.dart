// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'episode_restriction_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

EpisodeRestrictionObject _$EpisodeRestrictionObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['reason']);
  return EpisodeRestrictionObject(
    reason: json['reason'] as String?,
    additionalProperties:
        EpisodeRestrictionObject._extras(json, 'additionalProperties') == null
        ? const {}
        : EpisodeRestrictionObject._readExtras(
            EpisodeRestrictionObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$EpisodeRestrictionObjectToJson(
  EpisodeRestrictionObject instance,
) => <String, dynamic>{'reason': ?instance.reason};
