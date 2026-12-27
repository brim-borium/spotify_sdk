// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'saved_album_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SavedAlbumObject _$SavedAlbumObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['added_at', 'album']);
  return SavedAlbumObject(
    addedAt: SavedAlbumObject._read_addedAt(json['added_at']),
    album: json['album'] == null
        ? null
        : AlbumObject.fromJson(json['album'] as Map<String, dynamic>),
    additionalProperties:
        SavedAlbumObject._extras(json, 'additionalProperties') == null
        ? const {}
        : SavedAlbumObject._readExtras(
            SavedAlbumObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SavedAlbumObjectToJson(SavedAlbumObject instance) =>
    <String, dynamic>{
      'added_at': ?SavedAlbumObject._write_addedAt(instance.addedAt),
      'album': ?instance.album?.toJson(),
    };
