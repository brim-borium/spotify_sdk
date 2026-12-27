// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'currently_playing_item_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CurrentlyPlayingItemObject _$CurrentlyPlayingItemObjectFromJson(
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
    ],
  );
  return CurrentlyPlayingItemObject(
    context: json['context'] == null
        ? null
        : ContextObject.fromJson(json['context'] as Map<String, dynamic>),
    timestamp: CurrentlyPlayingItemObject._read_timestamp(json['timestamp']),
    progressMs: CurrentlyPlayingItemObject._read_progressMs(
      json['progress_ms'],
    ),
    isPlaying: json['is_playing'] as bool?,
    item: !json.containsKey('item')
        ? null
        : CurrentlyPlayingItemObject._read_item(json['item']),
    currentlyPlayingType: json['currently_playing_type'] as String?,
    actions: json['actions'] == null
        ? null
        : CurrentlyPlayingContextObjectActions.fromJson(
            json['actions'] as Map<String, dynamic>,
          ),
    additionalProperties:
        CurrentlyPlayingItemObject._extras(json, 'additionalProperties') == null
        ? const {}
        : CurrentlyPlayingItemObject._readExtras(
            CurrentlyPlayingItemObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$CurrentlyPlayingItemObjectToJson(
  CurrentlyPlayingItemObject instance,
) => <String, dynamic>{
  'context': ?instance.context?.toJson(),
  'timestamp': ?CurrentlyPlayingItemObject._write_timestamp(instance.timestamp),
  'progress_ms': ?CurrentlyPlayingItemObject._write_progressMs(
    instance.progressMs,
  ),
  'is_playing': ?instance.isPlaying,
  if (instance.item case final $value?)
    'item': CurrentlyPlayingItemObject._write_item($value),
  'currently_playing_type': ?instance.currentlyPlayingType,
  'actions': ?instance.actions?.toJson(),
};
