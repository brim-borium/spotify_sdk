// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'private_user_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PrivateUserObject _$PrivateUserObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'account_id',
      'country',
      'display_name',
      'email',
      'explicit_content',
      'external_urls',
      'followers',
      'href',
      'id',
      'images',
      'product',
      'type',
      'uri',
    ],
  );
  return PrivateUserObject(
    accountId: json['account_id'] as String?,
    country: json['country'] as String?,
    displayName: json['display_name'] as String?,
    email: json['email'] as String?,
    explicitContent: json['explicit_content'] == null
        ? null
        : ExplicitContentSettingsObject.fromJson(
            json['explicit_content'] as Map<String, dynamic>,
          ),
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
    product: json['product'] as String?,
    type: json['type'] as String?,
    uri: json['uri'] as String?,
    additionalProperties:
        PrivateUserObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PrivateUserObject._readExtras(
            PrivateUserObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PrivateUserObjectToJson(PrivateUserObject instance) =>
    <String, dynamic>{
      'account_id': ?instance.accountId,
      'country': ?instance.country,
      'display_name': ?instance.displayName,
      'email': ?instance.email,
      'explicit_content': ?instance.explicitContent?.toJson(),
      'external_urls': ?instance.externalUrls?.toJson(),
      'followers': ?instance.followers?.toJson(),
      'href': ?instance.href,
      'id': ?instance.id,
      'images': ?instance.images?.map((e) => e.toJson()).toList(),
      'product': ?instance.product,
      'type': ?instance.type,
      'uri': ?instance.uri,
    };
