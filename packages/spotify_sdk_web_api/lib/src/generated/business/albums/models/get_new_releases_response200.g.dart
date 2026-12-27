// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_new_releases_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetNewReleasesResponse200 _$GetNewReleasesResponse200FromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['albums'],
    disallowNullValues: const ['albums'],
  );
  return GetNewReleasesResponse200(
    albums: PagingSimplifiedAlbumObject.fromJson(
      json['albums'] as Map<String, dynamic>,
    ),
    additionalProperties:
        GetNewReleasesResponse200._extras(json, 'additionalProperties') == null
        ? const {}
        : GetNewReleasesResponse200._readExtras(
            GetNewReleasesResponse200._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$GetNewReleasesResponse200ToJson(
  GetNewReleasesResponse200 instance,
) => <String, dynamic>{'albums': instance.albums.toJson()};
