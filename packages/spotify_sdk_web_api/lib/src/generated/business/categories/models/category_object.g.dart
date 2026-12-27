// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'category_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CategoryObject _$CategoryObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['href', 'icons', 'id', 'name'],
    disallowNullValues: const ['href', 'icons', 'id', 'name'],
  );
  return CategoryObject(
    href: json['href'] as String,
    icons: (json['icons'] as List<dynamic>)
        .map((e) => ImageObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    id: json['id'] as String,
    name: json['name'] as String,
    additionalProperties:
        CategoryObject._extras(json, 'additionalProperties') == null
        ? const {}
        : CategoryObject._readExtras(
            CategoryObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$CategoryObjectToJson(CategoryObject instance) =>
    <String, dynamic>{
      'href': instance.href,
      'icons': instance.icons.map((e) => e.toJson()).toList(),
      'id': instance.id,
      'name': instance.name,
    };
