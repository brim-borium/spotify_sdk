// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playback_queue.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PlaybackQueue _$PlaybackQueueFromJson(Map<String, dynamic> json) =>
    PlaybackQueue(
      currentlyPlaying: json['currently_playing'] == null
          ? null
          : Track.fromJson(json['currently_playing'] as Map<String, dynamic>),
      queue:
          (json['queue'] as List<dynamic>?)
              ?.map((e) => Track.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );

Map<String, dynamic> _$PlaybackQueueToJson(PlaybackQueue instance) =>
    <String, dynamic>{
      'currently_playing': instance.currentlyPlaying,
      'queue': instance.queue,
    };
