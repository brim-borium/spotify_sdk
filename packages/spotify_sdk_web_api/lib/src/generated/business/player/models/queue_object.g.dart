// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'queue_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

QueueObject _$QueueObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['currently_playing', 'queue']);
  return QueueObject(
    currentlyPlaying: json['currently_playing'] == null
        ? null
        : QueueObjectCurrentlyPlaying.fromJson(
            json['currently_playing'] as Map<String, dynamic>,
          ),
    queue: (json['queue'] as List<dynamic>?)
        ?.map((e) => QueueObjectQueueItem.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        QueueObject._extras(json, 'additionalProperties') == null
        ? const {}
        : QueueObject._readExtras(
            QueueObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$QueueObjectToJson(QueueObject instance) =>
    <String, dynamic>{
      'currently_playing': ?instance.currentlyPlaying?.toJson(),
      'queue': ?instance.queue?.map((e) => e.toJson()).toList(),
    };
