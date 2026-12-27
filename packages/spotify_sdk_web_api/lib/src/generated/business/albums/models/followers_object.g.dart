// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'followers_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FollowersObject _$FollowersObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['total']);
  return FollowersObject(
    href: json['href'] as String?,
    total: FollowersObject._read_total(json['total']),
    additionalProperties:
        FollowersObject._extras(json, 'additionalProperties') == null
        ? const {}
        : FollowersObject._readExtras(
            FollowersObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$FollowersObjectToJson(FollowersObject instance) =>
    <String, dynamic>{
      'href': ?instance.href,
      'total': ?FollowersObject._write_total(instance.total),
    };
