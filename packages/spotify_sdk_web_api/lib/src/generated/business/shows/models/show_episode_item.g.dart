// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'show_episode_item.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ShowEpisodeItem _$ShowEpisodeItemFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'audio_preview_url',
      'description',
      'html_description',
      'duration_ms',
      'explicit',
      'external_urls',
      'href',
      'id',
      'images',
      'is_externally_hosted',
      'is_playable',
      'languages',
      'name',
      'release_date',
      'release_date_precision',
      'uri',
      'type',
    ],
    disallowNullValues: const [
      'description',
      'html_description',
      'duration_ms',
      'explicit',
      'external_urls',
      'href',
      'id',
      'images',
      'is_externally_hosted',
      'is_playable',
      'language',
      'languages',
      'name',
      'release_date',
      'release_date_precision',
      'resume_point',
      'uri',
      'restrictions',
      'type',
    ],
  );
  return ShowEpisodeItem(
    audioPreviewUrl: json['audio_preview_url'] as String?,
    description: json['description'] as String,
    htmlDescription: json['html_description'] as String,
    durationMs: ShowEpisodeItem._read_durationMs(json['duration_ms']),
    explicit: json['explicit'] as bool,
    externalUrls: ExternalUrlObject.fromJson(
      json['external_urls'] as Map<String, dynamic>,
    ),
    href: json['href'] as String,
    id: json['id'] as String,
    images: (json['images'] as List<dynamic>)
        .map((e) => ImageObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    isExternallyHosted: json['is_externally_hosted'] as bool,
    isPlayable: json['is_playable'] as bool,
    language: json['language'] as String?,
    languages: (json['languages'] as List<dynamic>)
        .map((e) => e as String)
        .toList(),
    name: json['name'] as String,
    releaseDate: json['release_date'] as String,
    releaseDatePrecision: ShowEpisodeItem._read_releaseDatePrecision(
      json['release_date_precision'],
    ),
    resumePoint: json['resume_point'] == null
        ? null
        : ResumePointObject.fromJson(
            json['resume_point'] as Map<String, dynamic>,
          ),
    uri: json['uri'] as String,
    restrictions: json['restrictions'] == null
        ? null
        : EpisodeRestrictionObject.fromJson(
            json['restrictions'] as Map<String, dynamic>,
          ),
    type: ShowEpisodeItem._read_type(json['type']),
    additionalProperties:
        ShowEpisodeItem._extras(json, 'additionalProperties') == null
        ? const {}
        : ShowEpisodeItem._readExtras(
            ShowEpisodeItem._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$ShowEpisodeItemToJson(ShowEpisodeItem instance) =>
    <String, dynamic>{
      'audio_preview_url': instance.audioPreviewUrl,
      'description': instance.description,
      'html_description': instance.htmlDescription,
      'duration_ms': ?ShowEpisodeItem._write_durationMs(instance.durationMs),
      'explicit': instance.explicit,
      'external_urls': instance.externalUrls.toJson(),
      'href': instance.href,
      'id': instance.id,
      'images': instance.images.map((e) => e.toJson()).toList(),
      'is_externally_hosted': instance.isExternallyHosted,
      'is_playable': instance.isPlayable,
      'language': ?instance.language,
      'languages': instance.languages,
      'name': instance.name,
      'release_date': instance.releaseDate,
      'release_date_precision': ?ShowEpisodeItem._write_releaseDatePrecision(
        instance.releaseDatePrecision,
      ),
      'resume_point': ?instance.resumePoint?.toJson(),
      'uri': instance.uri,
      'restrictions': ?instance.restrictions?.toJson(),
      'type': ?ShowEpisodeItem._write_type(instance.type),
    };
