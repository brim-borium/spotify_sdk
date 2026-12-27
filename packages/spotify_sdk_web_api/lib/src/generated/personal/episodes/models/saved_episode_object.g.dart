// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'saved_episode_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SavedEpisodeObject _$SavedEpisodeObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['added_at', 'episode']);
  return SavedEpisodeObject(
    addedAt: SavedEpisodeObject._read_addedAt(json['added_at']),
    episode: json['episode'] == null
        ? null
        : EpisodeObject.fromJson(json['episode'] as Map<String, dynamic>),
    additionalProperties:
        SavedEpisodeObject._extras(json, 'additionalProperties') == null
        ? const {}
        : SavedEpisodeObject._readExtras(
            SavedEpisodeObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SavedEpisodeObjectToJson(SavedEpisodeObject instance) =>
    <String, dynamic>{
      'added_at': ?SavedEpisodeObject._write_addedAt(instance.addedAt),
      'episode': ?instance.episode?.toJson(),
    };
