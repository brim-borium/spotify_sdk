// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'author_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AuthorObject _$AuthorObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['name']);
  return AuthorObject(
    name: json['name'] as String?,
    additionalProperties:
        AuthorObject._extras(json, 'additionalProperties') == null
        ? const {}
        : AuthorObject._readExtras(
            AuthorObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AuthorObjectToJson(AuthorObject instance) =>
    <String, dynamic>{'name': ?instance.name};
