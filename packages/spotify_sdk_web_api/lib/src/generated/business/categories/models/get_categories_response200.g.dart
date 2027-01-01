// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_categories_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetCategoriesResponse200 _$GetCategoriesResponse200FromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['categories'],
    disallowNullValues: const ['categories'],
  );
  return GetCategoriesResponse200(
    categories: GetCategoriesResponse200Categories.fromJson(
      json['categories'] as Map<String, dynamic>,
    ),
    additionalProperties:
        GetCategoriesResponse200._extras(json, 'additionalProperties') == null
        ? const {}
        : GetCategoriesResponse200._readExtras(
            GetCategoriesResponse200._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$GetCategoriesResponse200ToJson(
  GetCategoriesResponse200 instance,
) => <String, dynamic>{'categories': instance.categories.toJson()};
