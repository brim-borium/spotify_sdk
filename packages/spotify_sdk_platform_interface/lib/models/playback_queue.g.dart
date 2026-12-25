// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playback_queue.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PlaybackQueue _$PlaybackQueueFromJson(Map<String, dynamic> json) =>
    PlaybackQueue(
      currentlyPlaying: _nullableTrackFromJson(json['currently_playing']),
      queue: json['queue'] == null
          ? const []
          : _trackListFromJson(json['queue']),
    );

Map<String, dynamic> _$PlaybackQueueToJson(PlaybackQueue instance) =>
    <String, dynamic>{
      'currently_playing': instance.currentlyPlaying,
      'queue': instance.queue,
    };
