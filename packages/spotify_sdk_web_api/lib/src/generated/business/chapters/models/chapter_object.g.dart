// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chapter_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ChapterObject _$ChapterObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'audio_preview_url',
      'chapter_number',
      'description',
      'html_description',
      'duration_ms',
      'explicit',
      'external_urls',
      'href',
      'id',
      'images',
      'is_playable',
      'languages',
      'name',
      'release_date',
      'release_date_precision',
      'type',
      'uri',
      'audiobook',
    ],
    disallowNullValues: const [
      'available_markets',
      'chapter_number',
      'description',
      'html_description',
      'duration_ms',
      'explicit',
      'external_urls',
      'href',
      'id',
      'images',
      'is_playable',
      'languages',
      'name',
      'release_date',
      'release_date_precision',
      'resume_point',
      'type',
      'uri',
      'restrictions',
      'audiobook',
    ],
  );
  return ChapterObject(
    audioPreviewUrl: json['audio_preview_url'] as String?,
    availableMarkets: (json['available_markets'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    chapterNumber: ChapterObject._read_chapterNumber(json['chapter_number']),
    description: json['description'] as String,
    htmlDescription: json['html_description'] as String,
    durationMs: ChapterObject._read_durationMs(json['duration_ms']),
    explicit: json['explicit'] as bool,
    externalUrls: ExternalUrlObject.fromJson(
      json['external_urls'] as Map<String, dynamic>,
    ),
    href: json['href'] as String,
    id: json['id'] as String,
    images: (json['images'] as List<dynamic>)
        .map((e) => ImageObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    isPlayable: json['is_playable'] as bool,
    languages: (json['languages'] as List<dynamic>)
        .map((e) => e as String)
        .toList(),
    name: json['name'] as String,
    releaseDate: json['release_date'] as String,
    releaseDatePrecision: ChapterObject._read_releaseDatePrecision(
      json['release_date_precision'],
    ),
    resumePoint: json['resume_point'] == null
        ? null
        : ResumePointObject.fromJson(
            json['resume_point'] as Map<String, dynamic>,
          ),
    type: ChapterObject._read_type(json['type']),
    uri: json['uri'] as String,
    restrictions: json['restrictions'] == null
        ? null
        : ChapterRestrictionObject.fromJson(
            json['restrictions'] as Map<String, dynamic>,
          ),
    audiobook: SimplifiedAudiobookObject.fromJson(
      json['audiobook'] as Map<String, dynamic>,
    ),
    additionalProperties:
        ChapterObject._extras(json, 'additionalProperties') == null
        ? const {}
        : ChapterObject._readExtras(
            ChapterObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$ChapterObjectToJson(
  ChapterObject instance,
) => <String, dynamic>{
  'audio_preview_url': instance.audioPreviewUrl,
  'available_markets': ?instance.availableMarkets,
  'chapter_number': ?ChapterObject._write_chapterNumber(instance.chapterNumber),
  'description': instance.description,
  'html_description': instance.htmlDescription,
  'duration_ms': ?ChapterObject._write_durationMs(instance.durationMs),
  'explicit': instance.explicit,
  'external_urls': instance.externalUrls.toJson(),
  'href': instance.href,
  'id': instance.id,
  'images': instance.images.map((e) => e.toJson()).toList(),
  'is_playable': instance.isPlayable,
  'languages': instance.languages,
  'name': instance.name,
  'release_date': instance.releaseDate,
  'release_date_precision': ?ChapterObject._write_releaseDatePrecision(
    instance.releaseDatePrecision,
  ),
  'resume_point': ?instance.resumePoint?.toJson(),
  'type': ?ChapterObject._write_type(instance.type),
  'uri': instance.uri,
  'restrictions': ?instance.restrictions?.toJson(),
  'audiobook': instance.audiobook.toJson(),
};
