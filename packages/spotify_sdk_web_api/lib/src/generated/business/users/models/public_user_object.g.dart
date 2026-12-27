// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'public_user_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PublicUserObject _$PublicUserObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'external_urls',
      'followers',
      'href',
      'id',
      'images',
      'type',
      'uri',
    ],
  );
  return PublicUserObject(
    displayName: json['display_name'] as String?,
    externalUrls: json['external_urls'] == null
        ? null
        : ExternalUrlObject.fromJson(
            json['external_urls'] as Map<String, dynamic>,
          ),
    followers: json['followers'] == null
        ? null
        : FollowersObject.fromJson(json['followers'] as Map<String, dynamic>),
    href: json['href'] as String?,
    id: json['id'] as String?,
    images: (json['images'] as List<dynamic>?)
        ?.map((e) => ImageObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    type: PublicUserObject._read_type(json['type']),
    uri: json['uri'] as String?,
    additionalProperties:
        PublicUserObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PublicUserObject._readExtras(
            PublicUserObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PublicUserObjectToJson(PublicUserObject instance) =>
    <String, dynamic>{
      'display_name': ?instance.displayName,
      'external_urls': ?instance.externalUrls?.toJson(),
      'followers': ?instance.followers?.toJson(),
      'href': ?instance.href,
      'id': ?instance.id,
      'images': ?instance.images?.map((e) => e.toJson()).toList(),
      'type': ?PublicUserObject._write_type(instance.type),
      'uri': ?instance.uri,
    };
