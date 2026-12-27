// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'artist_discography_album_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ArtistDiscographyAlbumObject _$ArtistDiscographyAlbumObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const [
      'album_type',
      'total_tracks',
      'external_urls',
      'href',
      'id',
      'images',
      'name',
      'release_date',
      'release_date_precision',
      'type',
      'uri',
      'artists',
      'album_group',
    ],
    disallowNullValues: const [
      'album_type',
      'total_tracks',
      'available_markets',
      'external_urls',
      'href',
      'id',
      'images',
      'name',
      'release_date',
      'release_date_precision',
      'restrictions',
      'type',
      'uri',
      'artists',
      'album_group',
    ],
  );
  return ArtistDiscographyAlbumObject(
    albumType: ArtistDiscographyAlbumObject._read_albumType(json['album_type']),
    totalTracks: ArtistDiscographyAlbumObject._read_totalTracks(
      json['total_tracks'],
    ),
    availableMarkets: (json['available_markets'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    externalUrls: ExternalUrlObject.fromJson(
      json['external_urls'] as Map<String, dynamic>,
    ),
    href: json['href'] as String,
    id: json['id'] as String,
    images: (json['images'] as List<dynamic>)
        .map((e) => ImageObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    name: json['name'] as String,
    releaseDate: json['release_date'] as String,
    releaseDatePrecision:
        ArtistDiscographyAlbumObject._read_releaseDatePrecision(
          json['release_date_precision'],
        ),
    restrictions: json['restrictions'] == null
        ? null
        : AlbumRestrictionObject.fromJson(
            json['restrictions'] as Map<String, dynamic>,
          ),
    type: ArtistDiscographyAlbumObject._read_type(json['type']),
    uri: json['uri'] as String,
    artists: (json['artists'] as List<dynamic>)
        .map((e) => SimplifiedArtistObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    albumGroup: ArtistDiscographyAlbumObject._read_albumGroup(
      json['album_group'],
    ),
    additionalProperties:
        ArtistDiscographyAlbumObject._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : ArtistDiscographyAlbumObject._readExtras(
            ArtistDiscographyAlbumObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$ArtistDiscographyAlbumObjectToJson(
  ArtistDiscographyAlbumObject instance,
) => <String, dynamic>{
  'album_type': ?ArtistDiscographyAlbumObject._write_albumType(
    instance.albumType,
  ),
  'total_tracks': ?ArtistDiscographyAlbumObject._write_totalTracks(
    instance.totalTracks,
  ),
  'available_markets': ?instance.availableMarkets,
  'external_urls': instance.externalUrls.toJson(),
  'href': instance.href,
  'id': instance.id,
  'images': instance.images.map((e) => e.toJson()).toList(),
  'name': instance.name,
  'release_date': instance.releaseDate,
  'release_date_precision':
      ?ArtistDiscographyAlbumObject._write_releaseDatePrecision(
        instance.releaseDatePrecision,
      ),
  'restrictions': ?instance.restrictions?.toJson(),
  'type': ?ArtistDiscographyAlbumObject._write_type(instance.type),
  'uri': instance.uri,
  'artists': instance.artists.map((e) => e.toJson()).toList(),
  'album_group': ?ArtistDiscographyAlbumObject._write_albumGroup(
    instance.albumGroup,
  ),
};
