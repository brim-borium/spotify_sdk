// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_multiple_shows_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetMultipleShowsResponse200 _$GetMultipleShowsResponse200FromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['shows'],
    disallowNullValues: const ['shows'],
  );
  return GetMultipleShowsResponse200(
    shows: (json['shows'] as List<dynamic>)
        .map((e) => SimplifiedShowObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        GetMultipleShowsResponse200._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : GetMultipleShowsResponse200._readExtras(
            GetMultipleShowsResponse200._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$GetMultipleShowsResponse200ToJson(
  GetMultipleShowsResponse200 instance,
) => <String, dynamic>{'shows': instance.shows.map((e) => e.toJson()).toList()};
