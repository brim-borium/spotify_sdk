// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playlist_track_object_video_thumbnail.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PlaylistTrackObjectVideoThumbnail _$PlaylistTrackObjectVideoThumbnailFromJson(
  Map<String, dynamic> json,
) => PlaylistTrackObjectVideoThumbnail(
  url: json['url'] as String?,
  additionalProperties:
      PlaylistTrackObjectVideoThumbnail._extras(json, 'additionalProperties') ==
          null
      ? const {}
      : PlaylistTrackObjectVideoThumbnail._readExtras(
          PlaylistTrackObjectVideoThumbnail._extras(
            json,
            'additionalProperties',
          ),
        ),
);

Map<String, dynamic> _$PlaylistTrackObjectVideoThumbnailToJson(
  PlaylistTrackObjectVideoThumbnail instance,
) => <String, dynamic>{'url': ?instance.url};
