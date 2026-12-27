// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playlist_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PlaylistObject _$PlaylistObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'followers',
      'collaborative',
      'external_urls',
      'href',
      'id',
      'images',
      'name',
      'owner',
      'public',
      'snapshot_id',
      'items',
      'tracks',
      'type',
      'uri',
    ],
  );
  return PlaylistObject(
    followers: json['followers'] == null
        ? null
        : FollowersObject.fromJson(json['followers'] as Map<String, dynamic>),
    primaryColor: json['primary_color'] as String?,
    collaborative: json['collaborative'] as bool?,
    description: json['description'] as String?,
    externalUrls: json['external_urls'] == null
        ? null
        : ExternalUrlObject.fromJson(
            json['external_urls'] as Map<String, dynamic>,
          ),
    href: json['href'] as String?,
    id: json['id'] as String?,
    images: (json['images'] as List<dynamic>?)
        ?.map((e) => ImageObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    name: json['name'] as String?,
    owner: json['owner'] == null
        ? null
        : PlaylistOwnerObject.fromJson(json['owner'] as Map<String, dynamic>),
    public: json['public'] as bool?,
    snapshotId: json['snapshot_id'] as String?,
    items: json['items'] == null
        ? null
        : PlaylistObjectItems.fromJson(json['items'] as Map<String, dynamic>),
    tracks: json['tracks'] == null
        ? null
        : PlaylistObjectTracks.fromJson(json['tracks'] as Map<String, dynamic>),
    type: json['type'] as String?,
    uri: json['uri'] as String?,
    additionalProperties:
        PlaylistObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PlaylistObject._readExtras(
            PlaylistObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PlaylistObjectToJson(PlaylistObject instance) =>
    <String, dynamic>{
      'followers': ?instance.followers?.toJson(),
      'primary_color': ?instance.primaryColor,
      'collaborative': ?instance.collaborative,
      'description': ?instance.description,
      'external_urls': ?instance.externalUrls?.toJson(),
      'href': ?instance.href,
      'id': ?instance.id,
      'images': ?instance.images?.map((e) => e.toJson()).toList(),
      'name': ?instance.name,
      'owner': ?instance.owner?.toJson(),
      'public': ?instance.public,
      'snapshot_id': ?instance.snapshotId,
      'items': ?instance.items?.toJson(),
      'tracks': ?instance.tracks?.toJson(),
      'type': ?instance.type,
      'uri': ?instance.uri,
    };
