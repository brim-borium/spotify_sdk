// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'currently_playing_context_object_actions.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CurrentlyPlayingContextObjectActions
_$CurrentlyPlayingContextObjectActionsFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['disallows']);
  return CurrentlyPlayingContextObjectActions(
    disallows: json['disallows'] == null
        ? null
        : DisallowsObject.fromJson(json['disallows'] as Map<String, dynamic>),
    additionalProperties:
        CurrentlyPlayingContextObjectActions._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : CurrentlyPlayingContextObjectActions._readExtras(
            CurrentlyPlayingContextObjectActions._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$CurrentlyPlayingContextObjectActionsToJson(
  CurrentlyPlayingContextObjectActions instance,
) => <String, dynamic>{'disallows': ?instance.disallows?.toJson()};
