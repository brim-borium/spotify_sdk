// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_multiple_albums_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetMultipleAlbumsResponse200 _$GetMultipleAlbumsResponse200FromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['albums'],
    disallowNullValues: const ['albums'],
  );
  return GetMultipleAlbumsResponse200(
    albums: (json['albums'] as List<dynamic>)
        .map((e) => AlbumObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        GetMultipleAlbumsResponse200._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : GetMultipleAlbumsResponse200._readExtras(
            GetMultipleAlbumsResponse200._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$GetMultipleAlbumsResponse200ToJson(
  GetMultipleAlbumsResponse200 instance,
) => <String, dynamic>{
  'albums': instance.albums.map((e) => e.toJson()).toList(),
};
