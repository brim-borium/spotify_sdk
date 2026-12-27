// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'play_history_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PlayHistoryObject _$PlayHistoryObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['track', 'played_at', 'context']);
  return PlayHistoryObject(
    track: json['track'] == null
        ? null
        : TrackObject.fromJson(json['track'] as Map<String, dynamic>),
    playedAt: PlayHistoryObject._read_playedAt(json['played_at']),
    context: json['context'] == null
        ? null
        : ContextObject.fromJson(json['context'] as Map<String, dynamic>),
    additionalProperties:
        PlayHistoryObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PlayHistoryObject._readExtras(
            PlayHistoryObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PlayHistoryObjectToJson(PlayHistoryObject instance) =>
    <String, dynamic>{
      'track': ?instance.track?.toJson(),
      'played_at': ?PlayHistoryObject._write_playedAt(instance.playedAt),
      'context': ?instance.context?.toJson(),
    };
