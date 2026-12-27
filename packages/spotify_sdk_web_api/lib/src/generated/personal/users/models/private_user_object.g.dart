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
      'display_name',
      'external_urls',
      'href',
      'id',
      'images',
      'type',
      'uri',
    ],
  );
  return PrivateUserObject(
    accountId: json['account_id'] as String?,
    displayName: json['display_name'] as String?,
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
      'display_name': ?instance.displayName,
      'external_urls': ?instance.externalUrls?.toJson(),
      'href': ?instance.href,
      'id': ?instance.id,
      'images': ?instance.images?.map((e) => e.toJson()).toList(),
      'type': ?instance.type,
      'uri': ?instance.uri,
    };
