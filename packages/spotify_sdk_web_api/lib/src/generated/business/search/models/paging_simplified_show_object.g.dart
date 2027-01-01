// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_simplified_show_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingSimplifiedShowObject _$PagingSimplifiedShowObjectFromJson(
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
  return PagingSimplifiedShowObject(
    href: json['href'] as String,
    limit: PagingSimplifiedShowObject._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PagingSimplifiedShowObject._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PagingSimplifiedShowObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map((e) => SimplifiedShowObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        PagingSimplifiedShowObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PagingSimplifiedShowObject._readExtras(
            PagingSimplifiedShowObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PagingSimplifiedShowObjectToJson(
  PagingSimplifiedShowObject instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?PagingSimplifiedShowObject._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?PagingSimplifiedShowObject._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?PagingSimplifiedShowObject._write_total(instance.total),
  'items': instance.items.map((e) => e.toJson()).toList(),
};
