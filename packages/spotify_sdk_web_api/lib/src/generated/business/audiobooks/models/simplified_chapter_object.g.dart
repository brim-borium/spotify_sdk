// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'simplified_chapter_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SimplifiedChapterObject _$SimplifiedChapterObjectFromJson(
  Map<String, dynamic> json,
) {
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
    ],
  );
  return SimplifiedChapterObject(
    audioPreviewUrl: json['audio_preview_url'] as String?,
    availableMarkets: (json['available_markets'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    chapterNumber: SimplifiedChapterObject._read_chapterNumber(
      json['chapter_number'],
    ),
    description: json['description'] as String,
    htmlDescription: json['html_description'] as String,
    durationMs: SimplifiedChapterObject._read_durationMs(json['duration_ms']),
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
    releaseDatePrecision: SimplifiedChapterObject._read_releaseDatePrecision(
      json['release_date_precision'],
    ),
    resumePoint: json['resume_point'] == null
        ? null
        : ResumePointObject.fromJson(
            json['resume_point'] as Map<String, dynamic>,
          ),
    type: SimplifiedChapterObject._read_type(json['type']),
    uri: json['uri'] as String,
    restrictions: json['restrictions'] == null
        ? null
        : ChapterRestrictionObject.fromJson(
            json['restrictions'] as Map<String, dynamic>,
          ),
    additionalProperties:
        SimplifiedChapterObject._extras(json, 'additionalProperties') == null
        ? const {}
        : SimplifiedChapterObject._readExtras(
            SimplifiedChapterObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SimplifiedChapterObjectToJson(
  SimplifiedChapterObject instance,
) => <String, dynamic>{
  'audio_preview_url': instance.audioPreviewUrl,
  'available_markets': ?instance.availableMarkets,
  'chapter_number': ?SimplifiedChapterObject._write_chapterNumber(
    instance.chapterNumber,
  ),
  'description': instance.description,
  'html_description': instance.htmlDescription,
  'duration_ms': ?SimplifiedChapterObject._write_durationMs(
    instance.durationMs,
  ),
  'explicit': instance.explicit,
  'external_urls': instance.externalUrls.toJson(),
  'href': instance.href,
  'id': instance.id,
  'images': instance.images.map((e) => e.toJson()).toList(),
  'is_playable': instance.isPlayable,
  'languages': instance.languages,
  'name': instance.name,
  'release_date': instance.releaseDate,
  'release_date_precision':
      ?SimplifiedChapterObject._write_releaseDatePrecision(
        instance.releaseDatePrecision,
      ),
  'resume_point': ?instance.resumePoint?.toJson(),
  'type': ?SimplifiedChapterObject._write_type(instance.type),
  'uri': instance.uri,
  'restrictions': ?instance.restrictions?.toJson(),
};
