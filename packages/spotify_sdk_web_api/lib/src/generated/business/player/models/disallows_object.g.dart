// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'disallows_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DisallowsObject _$DisallowsObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'interrupting_playback',
      'pausing',
      'resuming',
      'seeking',
      'skipping_next',
      'skipping_prev',
      'toggling_repeat_context',
      'toggling_shuffle',
      'toggling_repeat_track',
      'transferring_playback',
    ],
  );
  return DisallowsObject(
    interruptingPlayback: json['interrupting_playback'] as bool?,
    pausing: json['pausing'] as bool?,
    resuming: json['resuming'] as bool?,
    seeking: json['seeking'] as bool?,
    skippingNext: json['skipping_next'] as bool?,
    skippingPrev: json['skipping_prev'] as bool?,
    togglingRepeatContext: json['toggling_repeat_context'] as bool?,
    togglingShuffle: json['toggling_shuffle'] as bool?,
    togglingRepeatTrack: json['toggling_repeat_track'] as bool?,
    transferringPlayback: json['transferring_playback'] as bool?,
    additionalProperties:
        DisallowsObject._extras(json, 'additionalProperties') == null
        ? const {}
        : DisallowsObject._readExtras(
            DisallowsObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$DisallowsObjectToJson(DisallowsObject instance) =>
    <String, dynamic>{
      'interrupting_playback': ?instance.interruptingPlayback,
      'pausing': ?instance.pausing,
      'resuming': ?instance.resuming,
      'seeking': ?instance.seeking,
      'skipping_next': ?instance.skippingNext,
      'skipping_prev': ?instance.skippingPrev,
      'toggling_repeat_context': ?instance.togglingRepeatContext,
      'toggling_shuffle': ?instance.togglingShuffle,
      'toggling_repeat_track': ?instance.togglingRepeatTrack,
      'transferring_playback': ?instance.transferringPlayback,
    };
