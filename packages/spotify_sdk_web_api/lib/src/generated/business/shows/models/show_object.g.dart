// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'show_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ShowObject _$ShowObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'copyrights',
      'description',
      'html_description',
      'explicit',
      'external_urls',
      'href',
      'id',
      'images',
      'is_externally_hosted',
      'languages',
      'media_type',
      'name',
      'publisher',
      'type',
      'uri',
      'total_episodes',
      'episodes',
    ],
    disallowNullValues: const [
      'available_markets',
      'copyrights',
      'description',
      'html_description',
      'explicit',
      'external_urls',
      'href',
      'id',
      'images',
      'is_externally_hosted',
      'languages',
      'media_type',
      'name',
      'publisher',
      'type',
      'uri',
      'total_episodes',
      'episodes',
    ],
  );
  return ShowObject(
    availableMarkets: (json['available_markets'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    copyrights: (json['copyrights'] as List<dynamic>)
        .map((e) => CopyrightObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    description: json['description'] as String,
    htmlDescription: json['html_description'] as String,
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
    languages: (json['languages'] as List<dynamic>)
        .map((e) => e as String)
        .toList(),
    mediaType: json['media_type'] as String,
    name: json['name'] as String,
    publisher: json['publisher'] as String,
    type: ShowObject._read_type(json['type']),
    uri: json['uri'] as String,
    totalEpisodes: ShowObject._read_totalEpisodes(json['total_episodes']),
    episodes: ShowObjectEpisodes.fromJson(
      json['episodes'] as Map<String, dynamic>,
    ),
    additionalProperties:
        ShowObject._extras(json, 'additionalProperties') == null
        ? const {}
        : ShowObject._readExtras(
            ShowObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$ShowObjectToJson(
  ShowObject instance,
) => <String, dynamic>{
  'available_markets': ?instance.availableMarkets,
  'copyrights': instance.copyrights.map((e) => e.toJson()).toList(),
  'description': instance.description,
  'html_description': instance.htmlDescription,
  'explicit': instance.explicit,
  'external_urls': instance.externalUrls.toJson(),
  'href': instance.href,
  'id': instance.id,
  'images': instance.images.map((e) => e.toJson()).toList(),
  'is_externally_hosted': instance.isExternallyHosted,
  'languages': instance.languages,
  'media_type': instance.mediaType,
  'name': instance.name,
  'publisher': instance.publisher,
  'type': ?ShowObject._write_type(instance.type),
  'uri': instance.uri,
  'total_episodes': ?ShowObject._write_totalEpisodes(instance.totalEpisodes),
  'episodes': instance.episodes.toJson(),
};
