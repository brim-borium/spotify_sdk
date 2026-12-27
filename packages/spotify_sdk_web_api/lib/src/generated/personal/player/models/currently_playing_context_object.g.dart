// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'currently_playing_context_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CurrentlyPlayingContextObject _$CurrentlyPlayingContextObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'context',
      'timestamp',
      'is_playing',
      'currently_playing_type',
      'actions',
      'device',
      'repeat_state',
      'shuffle_state',
      'smart_shuffle',
    ],
  );
  return CurrentlyPlayingContextObject(
    context: json['context'] == null
        ? null
        : ContextObject.fromJson(json['context'] as Map<String, dynamic>),
    timestamp: CurrentlyPlayingContextObject._read_timestamp(json['timestamp']),
    progressMs: CurrentlyPlayingContextObject._read_progressMs(
      json['progress_ms'],
    ),
    isPlaying: json['is_playing'] as bool?,
    item: !json.containsKey('item')
        ? null
        : CurrentlyPlayingContextObject._read_item(json['item']),
    currentlyPlayingType: json['currently_playing_type'] as String?,
    actions: json['actions'] == null
        ? null
        : CurrentlyPlayingContextObjectActions.fromJson(
            json['actions'] as Map<String, dynamic>,
          ),
    device: json['device'] == null
        ? null
        : DeviceObject.fromJson(json['device'] as Map<String, dynamic>),
    repeatState: json['repeat_state'] as String?,
    shuffleState: json['shuffle_state'] as bool?,
    smartShuffle: json['smart_shuffle'] as bool?,
    additionalProperties:
        CurrentlyPlayingContextObject._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : CurrentlyPlayingContextObject._readExtras(
            CurrentlyPlayingContextObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$CurrentlyPlayingContextObjectToJson(
  CurrentlyPlayingContextObject instance,
) => <String, dynamic>{
  'context': ?instance.context?.toJson(),
  'timestamp': ?CurrentlyPlayingContextObject._write_timestamp(
    instance.timestamp,
  ),
  'progress_ms': ?CurrentlyPlayingContextObject._write_progressMs(
    instance.progressMs,
  ),
  'is_playing': ?instance.isPlaying,
  if (instance.item case final $value?)
    'item': CurrentlyPlayingContextObject._write_item($value),
  'currently_playing_type': ?instance.currentlyPlayingType,
  'actions': ?instance.actions?.toJson(),
  'device': ?instance.device?.toJson(),
  'repeat_state': ?instance.repeatState,
  'shuffle_state': ?instance.shuffleState,
  'smart_shuffle': ?instance.smartShuffle,
};
