// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_categories_response200_categories.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetCategoriesResponse200Categories _$GetCategoriesResponse200CategoriesFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const [
      'href',
      'limit',
      'next',
      'offset',
      'previous',
      'total',
      'items',
    ],
    disallowNullValues: const ['href', 'limit', 'offset', 'total', 'items'],
  );
  return GetCategoriesResponse200Categories(
    href: json['href'] as String,
    limit: GetCategoriesResponse200Categories._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: GetCategoriesResponse200Categories._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: GetCategoriesResponse200Categories._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map((e) => CategoryObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        GetCategoriesResponse200Categories._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : GetCategoriesResponse200Categories._readExtras(
            GetCategoriesResponse200Categories._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$GetCategoriesResponse200CategoriesToJson(
  GetCategoriesResponse200Categories instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?GetCategoriesResponse200Categories._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?GetCategoriesResponse200Categories._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?GetCategoriesResponse200Categories._write_total(instance.total),
  'items': instance.items.map((e) => e.toJson()).toList(),
};
