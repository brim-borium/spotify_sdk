// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'paging_featured_playlist_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PagingFeaturedPlaylistObject _$PagingFeaturedPlaylistObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['message', 'playlists']);
  return PagingFeaturedPlaylistObject(
    message: json['message'] as String?,
    playlists: json['playlists'] == null
        ? null
        : PagingPlaylistObject.fromJson(
            json['playlists'] as Map<String, dynamic>,
          ),
    additionalProperties:
        PagingFeaturedPlaylistObject._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : PagingFeaturedPlaylistObject._readExtras(
            PagingFeaturedPlaylistObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PagingFeaturedPlaylistObjectToJson(
  PagingFeaturedPlaylistObject instance,
) => <String, dynamic>{
  'message': ?instance.message,
  'playlists': ?instance.playlists?.toJson(),
};
