// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_album_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LocalAlbumObject _$LocalAlbumObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'artists',
      'available_markets',
      'external_urls',
      'images',
      'type',
    ],
  );
  return LocalAlbumObject(
    albumType: json['album_type'] as String?,
    artists: (json['artists'] as List<dynamic>?)
        ?.map((e) => LocalArtistObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    availableMarkets: (json['available_markets'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    externalUrls: json['external_urls'] == null
        ? null
        : ExternalUrlObject.fromJson(
            json['external_urls'] as Map<String, dynamic>,
          ),
    href: json['href'] as String?,
    id: json['id'] as String?,
    name: json['name'] as String?,
    images: (json['images'] as List<dynamic>?)
        ?.map((e) => ImageObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    releaseDate: json['release_date'] as String?,
    releaseDatePrecision: json['release_date_precision'] as String?,
    type: LocalAlbumObject._read_type(json['type']),
    uri: json['uri'] as String?,
    additionalProperties:
        LocalAlbumObject._extras(json, 'additionalProperties') == null
        ? const {}
        : LocalAlbumObject._readExtras(
            LocalAlbumObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$LocalAlbumObjectToJson(LocalAlbumObject instance) =>
    <String, dynamic>{
      'album_type': ?instance.albumType,
      'artists': ?instance.artists?.map((e) => e.toJson()).toList(),
      'available_markets': ?instance.availableMarkets,
      'external_urls': ?instance.externalUrls?.toJson(),
      'href': ?instance.href,
      'id': ?instance.id,
      'name': ?instance.name,
      'images': ?instance.images?.map((e) => e.toJson()).toList(),
      'release_date': ?instance.releaseDate,
      'release_date_precision': ?instance.releaseDatePrecision,
      'type': ?LocalAlbumObject._write_type(instance.type),
      'uri': ?instance.uri,
    };
