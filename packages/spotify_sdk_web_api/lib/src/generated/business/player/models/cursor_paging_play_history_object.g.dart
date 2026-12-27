// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cursor_paging_play_history_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CursorPagingPlayHistoryObject _$CursorPagingPlayHistoryObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'href',
      'limit',
      'next',
      'cursors',
      'total',
      'items',
    ],
  );
  return CursorPagingPlayHistoryObject(
    href: json['href'] as String?,
    limit: CursorPagingPlayHistoryObject._read_limit(json['limit']),
    next: json['next'] as String?,
    cursors: json['cursors'] == null
        ? null
        : CursorObject.fromJson(json['cursors'] as Map<String, dynamic>),
    total: CursorPagingPlayHistoryObject._read_total(json['total']),
    items: (json['items'] as List<dynamic>?)
        ?.map((e) => PlayHistoryObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        CursorPagingPlayHistoryObject._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : CursorPagingPlayHistoryObject._readExtras(
            CursorPagingPlayHistoryObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$CursorPagingPlayHistoryObjectToJson(
  CursorPagingPlayHistoryObject instance,
) => <String, dynamic>{
  'href': ?instance.href,
  'limit': ?CursorPagingPlayHistoryObject._write_limit(instance.limit),
  'next': ?instance.next,
  'cursors': ?instance.cursors?.toJson(),
  'total': ?CursorPagingPlayHistoryObject._write_total(instance.total),
  'items': ?instance.items?.map((e) => e.toJson()).toList(),
};
