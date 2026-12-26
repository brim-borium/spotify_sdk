import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

void main() {
  group('Track.fromJson', () {
    test('parses App Remote snake_case snapshot and roundtrips toJson', () {
      final track = Track.fromJson(const {
        'album': {'name': 'App Remote Album', 'uri': 'spotify:album:ar1'},
        'artist': {'name': 'Lead Artist', 'uri': 'spotify:artist:lead'},
        'artists': [
          {'name': 'Lead Artist', 'uri': 'spotify:artist:lead'},
          {'name': 'Featured Artist', 'uri': 'spotify:artist:feat'},
        ],
        'duration_ms': 240000,
        'image_id': {'raw': 'spotify:image:ar1'},
        'is_episode': false,
        'is_podcast': false,
        'name': 'App Remote Track',
        'uri': 'spotify:track:ar1',
        'linked_from_uri': 'spotify:track:orig1',
      });

      expect(track.album.name, equals('App Remote Album'));
      expect(track.album.uri, equals('spotify:album:ar1'));
      expect(track.artist.name, equals('Lead Artist'));
      expect(track.artist.uri, equals('spotify:artist:lead'));
      expect(track.artists, hasLength(2));
      expect(track.artists.last.name, equals('Featured Artist'));
      expect(track.duration, equals(240000));
      expect(track.imageUri.raw, equals('spotify:image:ar1'));
      expect(track.isEpisode, isFalse);
      expect(track.isPodcast, isFalse);
      expect(track.name, equals('App Remote Track'));
      expect(track.uri, equals('spotify:track:ar1'));
      expect(track.linkedFromUri, equals('spotify:track:orig1'));

      final encoded =
          jsonDecode(jsonEncode(track.toJson())) as Map<String, dynamic>;
      final roundtripped = Track.fromJson(encoded);
      expect(roundtripped.name, equals(track.name));
      expect(roundtripped.uri, equals(track.uri));
      expect(roundtripped.album.uri, equals(track.album.uri));
      expect(roundtripped.artist.uri, equals(track.artist.uri));
      expect(roundtripped.artists, hasLength(2));
      expect(roundtripped.duration, equals(track.duration));
      expect(roundtripped.imageUri, equals(track.imageUri));
      expect(roundtripped.linkedFromUri, equals(track.linkedFromUri));
      expect(roundtripped.isEpisode, isFalse);
      expect(roundtripped.isPodcast, isFalse);
    });

    test('parses App Remote camelCase and raw string image keys', () {
      final track = Track.fromJson(const {
        'album': {'name': 'Camel Album', 'uri': 'spotify:album:camel'},
        'artist': {'name': 'Solo Artist', 'uri': 'spotify:artist:solo'},
        'durationMs': 185000,
        'imageId': 'spotify:image:camel',
        'isEpisode': false,
        'isPodcast': true,
        'name': 'Camel Track',
        'uri': 'spotify:track:camel',
        'linkedFromUri': 'spotify:track:camel_orig',
      });

      expect(track.album.name, equals('Camel Album'));
      expect(track.artist.name, equals('Solo Artist'));
      expect(track.artists, hasLength(1));
      expect(track.artists.single.uri, equals('spotify:artist:solo'));
      expect(track.duration, equals(185000));
      expect(track.imageUri.raw, equals('spotify:image:camel'));
      expect(track.isEpisode, isFalse);
      expect(track.isPodcast, isTrue);
      expect(track.linkedFromUri, equals('spotify:track:camel_orig'));
    });

    test('parses Spotify Web API TrackObject payload', () {
      final track = Track.fromJson(const {
        'type': 'track',
        'name': 'Web API Track',
        'uri': 'spotify:track:web1',
        'duration_ms': 210000,
        'album': {
          'name': 'Web Album',
          'uri': 'spotify:album:web1',
          'images': [
            {'url': 'https://i.scdn.co/image/web_large', 'height': 640},
            {'url': 'https://i.scdn.co/image/web_small', 'height': 64},
          ],
        },
        'artists': [
          {'name': 'First Artist', 'uri': 'spotify:artist:1'},
          {'name': 'Second Artist', 'uri': 'spotify:artist:2'},
        ],
        'linked_from': {'uri': 'spotify:track:relinked'},
      });

      expect(track.name, equals('Web API Track'));
      expect(track.uri, equals('spotify:track:web1'));
      expect(track.duration, equals(210000));
      expect(track.album.name, equals('Web Album'));
      expect(track.album.uri, equals('spotify:album:web1'));
      expect(track.artist.name, equals('First Artist'));
      expect(track.artist.uri, equals('spotify:artist:1'));
      expect(track.artists, hasLength(2));
      expect(track.imageUri.raw, equals('https://i.scdn.co/image/web_large'));
      expect(track.linkedFromUri, equals('spotify:track:relinked'));
      expect(track.isEpisode, isFalse);
      expect(track.isPodcast, isFalse);
    });

    test('parses Spotify Web API EpisodeObject payload with show fallback', () {
      final episode = Track.fromJson(const {
        'type': 'episode',
        'name': 'Episode 42',
        'uri': 'spotify:episode:ep42',
        'duration_ms': 1800000,
        'images': [
          {'url': 'https://i.scdn.co/image/ep42'},
        ],
        'show': {
          'name': 'Engineering Weekly',
          'uri': 'spotify:show:eng',
          'publisher': 'Dev Media',
          'images': [
            {'url': 'https://i.scdn.co/image/show_cover'},
          ],
        },
      });

      expect(episode.name, equals('Episode 42'));
      expect(episode.uri, equals('spotify:episode:ep42'));
      expect(episode.duration, equals(1800000));
      expect(episode.album.name, equals('Engineering Weekly'));
      expect(episode.album.uri, equals('spotify:show:eng'));
      expect(episode.artist.name, equals('Dev Media'));
      expect(episode.artist.uri, equals('spotify:show:eng'));
      expect(episode.artists, hasLength(1));
      expect(episode.imageUri.raw, equals('https://i.scdn.co/image/ep42'));
      expect(episode.isEpisode, isTrue);
      expect(episode.isPodcast, isTrue);

      final showImageFallback = Track.fromJson(const {
        'type': 'episode',
        'name': 'Fallback Episode',
        'uri': 'spotify:episode:ep43',
        'show': {
          'name': 'Indie Show',
          'uri': 'spotify:show:indie',
          'images': [
            {'url': 'https://i.scdn.co/image/indie_show'},
          ],
        },
      });
      expect(showImageFallback.artist.name, equals('Indie Show'));
      expect(
        showImageFallback.imageUri.raw,
        equals('https://i.scdn.co/image/indie_show'),
      );
    });

    test('preserves explicit isPodcast: false when isEpisode is true', () {
      final snakeCase = Track.fromJson(const {
        'album': {'name': 'Audio Show', 'uri': 'spotify:show:s1'},
        'artist': {'name': 'Host', 'uri': 'spotify:artist:h1'},
        'artists': [
          {'name': 'Host', 'uri': 'spotify:artist:h1'},
        ],
        'duration_ms': 300000,
        'image_id': {'raw': 'spotify:image:ep'},
        'is_episode': true,
        'is_podcast': false,
        'name': 'Standalone Episode',
        'uri': 'spotify:episode:standalone',
      });

      expect(snakeCase.isEpisode, isTrue);
      expect(snakeCase.isPodcast, isFalse);

      final encoded =
          jsonDecode(jsonEncode(snakeCase.toJson())) as Map<String, dynamic>;
      final roundtripped = Track.fromJson(encoded);
      expect(roundtripped.isEpisode, isTrue);
      expect(roundtripped.isPodcast, isFalse);

      final camelCase = Track.fromJson(const {
        'isEpisode': true,
        'isPodcast': false,
        'name': 'Camel Episode',
        'uri': 'spotify:episode:camel',
      });
      expect(camelCase.isEpisode, isTrue);
      expect(camelCase.isPodcast, isFalse);
    });

    test('handles minimal or empty payload without throwing', () {
      final empty = Track.fromJson(const <String, dynamic>{});

      expect(empty.name, isEmpty);
      expect(empty.uri, isEmpty);
      expect(empty.duration, equals(0));
      expect(empty.album.name, isNull);
      expect(empty.artist.name, isNull);
      expect(empty.artists, isEmpty);
      expect(empty.imageUri.raw, isEmpty);
      expect(empty.linkedFromUri, isNull);
      expect(empty.isEpisode, isFalse);
      expect(empty.isPodcast, isFalse);
    });
  });
}
