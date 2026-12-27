// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'search_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SearchResponse200 _$SearchResponse200FromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'best_match',
      'tracks',
      'artists',
      'albums',
      'playlists',
      'shows',
      'episodes',
      'audiobooks',
    ],
  );
  return SearchResponse200(
    bestMatch: json['best_match'] == null
        ? null
        : SearchResponse200BestMatch.fromJson(
            json['best_match'] as Map<String, dynamic>,
          ),
    tracks: json['tracks'] == null
        ? null
        : PagingTrackObject.fromJson(json['tracks'] as Map<String, dynamic>),
    artists: json['artists'] == null
        ? null
        : PagingArtistObject.fromJson(json['artists'] as Map<String, dynamic>),
    albums: json['albums'] == null
        ? null
        : PagingSimplifiedAlbumObject.fromJson(
            json['albums'] as Map<String, dynamic>,
          ),
    playlists: json['playlists'] == null
        ? null
        : PagingPlaylistObject.fromJson(
            json['playlists'] as Map<String, dynamic>,
          ),
    shows: json['shows'] == null
        ? null
        : PagingSimplifiedShowObject.fromJson(
            json['shows'] as Map<String, dynamic>,
          ),
    episodes: json['episodes'] == null
        ? null
        : PagingSimplifiedEpisodeObject.fromJson(
            json['episodes'] as Map<String, dynamic>,
          ),
    audiobooks: json['audiobooks'] == null
        ? null
        : PagingSimplifiedAudiobookObject.fromJson(
            json['audiobooks'] as Map<String, dynamic>,
          ),
    additionalProperties:
        SearchResponse200._extras(json, 'additionalProperties') == null
        ? const {}
        : SearchResponse200._readExtras(
            SearchResponse200._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SearchResponse200ToJson(SearchResponse200 instance) =>
    <String, dynamic>{
      'best_match': ?instance.bestMatch?.toJson(),
      'tracks': ?instance.tracks?.toJson(),
      'artists': ?instance.artists?.toJson(),
      'albums': ?instance.albums?.toJson(),
      'playlists': ?instance.playlists?.toJson(),
      'shows': ?instance.shows?.toJson(),
      'episodes': ?instance.episodes?.toJson(),
      'audiobooks': ?instance.audiobooks?.toJson(),
    };
