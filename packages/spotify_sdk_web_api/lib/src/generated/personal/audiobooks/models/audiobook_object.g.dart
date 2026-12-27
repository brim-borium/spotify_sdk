// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'audiobook_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AudiobookObject _$AudiobookObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'authors',
      'copyrights',
      'description',
      'html_description',
      'explicit',
      'external_urls',
      'href',
      'id',
      'images',
      'languages',
      'media_type',
      'name',
      'narrators',
      'publisher',
      'type',
      'uri',
      'total_chapters',
      'chapters',
    ],
    disallowNullValues: const [
      'authors',
      'available_markets',
      'copyrights',
      'description',
      'html_description',
      'edition',
      'explicit',
      'external_urls',
      'href',
      'id',
      'images',
      'languages',
      'media_type',
      'name',
      'narrators',
      'publisher',
      'type',
      'uri',
      'total_chapters',
      'chapters',
    ],
  );
  return AudiobookObject(
    authors: (json['authors'] as List<dynamic>)
        .map((e) => AuthorObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    availableMarkets: (json['available_markets'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    copyrights: (json['copyrights'] as List<dynamic>)
        .map((e) => CopyrightObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    description: json['description'] as String,
    htmlDescription: json['html_description'] as String,
    edition: json['edition'] as String?,
    explicit: json['explicit'] as bool,
    externalUrls: ExternalUrlObject.fromJson(
      json['external_urls'] as Map<String, dynamic>,
    ),
    href: json['href'] as String,
    id: json['id'] as String,
    images: (json['images'] as List<dynamic>)
        .map((e) => ImageObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    languages: (json['languages'] as List<dynamic>)
        .map((e) => e as String)
        .toList(),
    mediaType: json['media_type'] as String,
    name: json['name'] as String,
    narrators: (json['narrators'] as List<dynamic>)
        .map((e) => NarratorObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    publisher: json['publisher'] as String,
    type: AudiobookObject._read_type(json['type']),
    uri: json['uri'] as String,
    totalChapters: AudiobookObject._read_totalChapters(json['total_chapters']),
    chapters: AudiobookObjectChapters.fromJson(
      json['chapters'] as Map<String, dynamic>,
    ),
    additionalProperties:
        AudiobookObject._extras(json, 'additionalProperties') == null
        ? const {}
        : AudiobookObject._readExtras(
            AudiobookObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AudiobookObjectToJson(AudiobookObject instance) =>
    <String, dynamic>{
      'authors': instance.authors.map((e) => e.toJson()).toList(),
      'available_markets': ?instance.availableMarkets,
      'copyrights': instance.copyrights.map((e) => e.toJson()).toList(),
      'description': instance.description,
      'html_description': instance.htmlDescription,
      'edition': ?instance.edition,
      'explicit': instance.explicit,
      'external_urls': instance.externalUrls.toJson(),
      'href': instance.href,
      'id': instance.id,
      'images': instance.images.map((e) => e.toJson()).toList(),
      'languages': instance.languages,
      'media_type': instance.mediaType,
      'name': instance.name,
      'narrators': instance.narrators.map((e) => e.toJson()).toList(),
      'publisher': instance.publisher,
      'type': ?AudiobookObject._write_type(instance.type),
      'uri': instance.uri,
      'total_chapters': ?AudiobookObject._write_totalChapters(
        instance.totalChapters,
      ),
      'chapters': instance.chapters.toJson(),
    };
