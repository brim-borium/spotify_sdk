// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_saved_show_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingSavedShowObject _$PagingSavedShowObjectFromJson(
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
  return PagingSavedShowObject(
    href: json['href'] as String,
    limit: PagingSavedShowObject._read_limit(json['limit']),
    next: json['next'] as String?,
    offset: PagingSavedShowObject._read_offset(json['offset']),
    previous: json['previous'] as String?,
    total: PagingSavedShowObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>)
        .map((e) => SavedShowObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        PagingSavedShowObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PagingSavedShowObject._readExtras(
            PagingSavedShowObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PagingSavedShowObjectToJson(
  PagingSavedShowObject instance,
) => <String, dynamic>{
  'href': instance.href,
  'limit': ?PagingSavedShowObject._write_limit(instance.limit),
  'next': instance.next,
  'offset': ?PagingSavedShowObject._write_offset(instance.offset),
  'previous': instance.previous,
  'total': ?PagingSavedShowObject._write_total(instance.total),
  'items': instance.items.map((e) => e.toJson()).toList(),
};
