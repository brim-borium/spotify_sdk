import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_desktop/src/connect/connect_artwork_fetcher.dart';
import 'package:spotify_sdk_desktop/src/connect/connect_state_mapper.dart';
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';
import 'package:spotify_sdk_web_api/player.dart';

void main() {
  group('connect_state_mapper', () {
    test('buildDesktopStartPlaybackRequest handles tracks, episodes, '
        'contexts, offsets, and empty URIs', () {
      expect(buildDesktopStartPlaybackRequest(), isNull);
      expect(buildDesktopStartPlaybackRequest(spotifyUri: '   '), isNull);

      final trackReq = buildDesktopStartPlaybackRequest(
        spotifyUri: 'spotify:track:123',
      );
      expect(trackReq?.uris, const <String>['spotify:track:123']);
      expect(trackReq?.contextUri, isNull);

      final episodeReq = buildDesktopStartPlaybackRequest(
        spotifyUri: 'spotify:episode:ep1',
      );
      expect(episodeReq?.uris, const <String>['spotify:episode:ep1']);
      expect(episodeReq?.contextUri, isNull);

      final playlistReq = buildDesktopStartPlaybackRequest(
        spotifyUri: 'spotify:playlist:pl1',
        trackIndex: 4,
      );
      expect(playlistReq?.uris, isNull);
      expect(playlistReq?.contextUri, 'spotify:playlist:pl1');
      expect(playlistReq?.offset, const <String, Object?>{'position': 4});
    });

    test('repeat mode conversions round-trip all values', () {
      expect(desktopRepeatModeToApiState(SpotifyRepeatMode.off), 'off');
      expect(desktopRepeatModeToApiState(SpotifyRepeatMode.context), 'context');
      expect(desktopRepeatModeToApiState(SpotifyRepeatMode.track), 'track');

      expect(parseDesktopRepeatMode('off'), SpotifyRepeatMode.off);
      expect(parseDesktopRepeatMode('context'), SpotifyRepeatMode.context);
      expect(parseDesktopRepeatMode('track'), SpotifyRepeatMode.track);
      expect(parseDesktopRepeatMode(null), SpotifyRepeatMode.off);
      expect(parseDesktopRepeatMode('unknown'), SpotifyRepeatMode.off);
    });

    test('maps CurrentlyPlayingContextObject with TrackObject to PlayerState '
        'and enriched album PlayerContext', () {
      final dto = CurrentlyPlayingContextObject.fromJson(
        const <String, Object?>{
          'is_playing': true,
          'progress_ms': 42000,
          'shuffle_state': true,
          'repeat_state': 'context',
          'context': <String, Object?>{
            'type': 'album',
            'uri': 'spotify:album:alb1',
          },
          'actions': <String, Object?>{
            'disallows': <String, Object?>{
              'skipping_prev': true,
              'seeking': true,
            },
          },
          'item': <String, Object?>{
            'type': 'track',
            'uri': 'spotify:track:trk1',
            'name': 'Midnight City',
            'duration_ms': 243000,
            'album': <String, Object?>{
              'name': 'Hurry Up, We Are Dreaming',
              'uri': 'spotify:album:alb1',
              'images': <Object?>[
                <String, Object?>{'url': 'https://i.scdn.co/image/cover1'},
              ],
            },
            'artists': <Object?>[
              <String, Object?>{'name': 'M83', 'uri': 'spotify:artist:m83'},
            ],
          },
        },
      );

      final state = mapCurrentlyPlayingToPlayerState(dto);
      expect(state.isPaused, isFalse);
      expect(state.playbackSpeed, 1.0);
      expect(state.playbackPosition, 42000);
      expect(state.playbackOptions.isShuffling, isTrue);
      expect(state.playbackOptions.repeatMode, SpotifyRepeatMode.context);
      expect(state.playbackRestrictions.canSkipNext, isTrue);
      expect(state.playbackRestrictions.canSkipPrevious, isFalse);
      expect(state.playbackRestrictions.canSeek, isFalse);
      expect(state.track?.name, 'Midnight City');
      expect(state.track?.uri, 'spotify:track:trk1');
      expect(state.track?.album.name, 'Hurry Up, We Are Dreaming');
      expect(state.track?.artist.name, 'M83');
      expect(state.track?.imageUri.raw, 'https://i.scdn.co/image/cover1');
      expect(state.track?.isEpisode, isFalse);

      final context = mapCurrentlyPlayingToPlayerContext(dto);
      expect(context, isNotNull);
      expect(context!.type, 'album');
      expect(context.uri, 'spotify:album:alb1');
      expect(context.title, 'Hurry Up, We Are Dreaming');
      expect(context.subtitle, 'M83');
    });

    test('maps CurrentlyPlayingContextObject with EpisodeObject and show '
        'context', () {
      final dto = CurrentlyPlayingContextObject.fromJson(
        const <String, Object?>{
          'is_playing': false,
          'progress_ms': 120000,
          'shuffle_state': false,
          'repeat_state': 'off',
          'context': <String, Object?>{
            'type': 'show',
            'uri': 'spotify:show:sh1',
          },
          'item': <String, Object?>{
            'type': 'episode',
            'uri': 'spotify:episode:ep1',
            'name': 'Episode 1',
            'duration_ms': 1800000,
            'images': <Object?>[
              <String, Object?>{'url': 'https://i.scdn.co/image/ep1'},
            ],
            'show': <String, Object?>{
              'name': 'Dart Podcast',
              'uri': 'spotify:show:sh1',
              'publisher': 'Flutter Dev',
            },
          },
        },
      );

      final state = mapCurrentlyPlayingToPlayerState(dto);
      expect(state.isPaused, isTrue);
      expect(state.playbackSpeed, 0.0);
      expect(state.track?.isEpisode, isTrue);
      expect(state.track?.isPodcast, isTrue);
      expect(state.track?.name, 'Episode 1');
      expect(state.track?.imageUri.raw, 'https://i.scdn.co/image/ep1');

      final context = mapCurrentlyPlayingToPlayerContext(dto);
      expect(context?.type, 'show');
      expect(context?.uri, 'spotify:show:sh1');
      expect(context?.title, 'Dart Podcast');
    });

    test('maps null item and null context safely', () {
      const dto = CurrentlyPlayingContextObject(isPlaying: false);

      final state = mapCurrentlyPlayingToPlayerState(dto);
      expect(state.track, isNull);
      expect(state.isPaused, isTrue);
      expect(mapCurrentlyPlayingToPlayerContext(dto), isNull);
    });

    test('parseCapabilitiesFromProfileJson handles premium, free, open, '
        'and omitted product', () {
      expect(
        parseCapabilitiesFromProfileJson(const <String, dynamic>{
          'product': 'premium',
        })?.canPlayOnDemand,
        isTrue,
      );
      expect(
        parseCapabilitiesFromProfileJson(const <String, dynamic>{
          'product': 'free',
        })?.canPlayOnDemand,
        isFalse,
      );
      expect(
        parseCapabilitiesFromProfileJson(const <String, dynamic>{
          'product': 'open',
        })?.canPlayOnDemand,
        isFalse,
      );
      expect(
        parseCapabilitiesFromProfileJson(const <String, dynamic>{
          'id': 'personal_user_without_product',
        }),
        isNull,
      );
    });

    test('playerStatesEqual and playerContextsEqual detect changes', () {
      final dtoA = CurrentlyPlayingContextObject.fromJson(
        const <String, Object?>{
          'is_playing': false,
          'progress_ms': 1000,
          'shuffle_state': false,
          'repeat_state': 'off',
          'item': <String, Object?>{
            'type': 'track',
            'uri': 'spotify:track:1',
            'name': 'Song A',
            'duration_ms': 200000,
          },
        },
      );
      final dtoB = CurrentlyPlayingContextObject.fromJson(
        const <String, Object?>{
          'is_playing': false,
          'progress_ms': 2000,
          'shuffle_state': false,
          'repeat_state': 'off',
          'item': <String, Object?>{
            'type': 'track',
            'uri': 'spotify:track:1',
            'name': 'Song A',
            'duration_ms': 200000,
          },
        },
      );

      final s1 = mapCurrentlyPlayingToPlayerState(dtoA);
      final s2 = mapCurrentlyPlayingToPlayerState(dtoA);
      final s3 = mapCurrentlyPlayingToPlayerState(dtoB);

      expect(playerStatesEqual(s1, s2), isTrue);
      expect(playerStatesEqual(s1, s3), isFalse);
      expect(playerStatesEqual(s1, null), isFalse);

      final c1 = PlayerContext('A', 'B', 'album', 'spotify:album:1');
      final c2 = PlayerContext('A', 'B', 'album', 'spotify:album:1');
      final c3 = PlayerContext('A', 'B', 'album', 'spotify:album:2');
      expect(playerContextsEqual(c1, c2), isTrue);
      expect(playerContextsEqual(c1, c3), isFalse);
      expect(playerContextsEqual(c1, null), isFalse);
    });

    test(
      'fetchDesktopArtworkImage resolves image URIs and handles errors',
      () async {
        final requestedUrls = <String>[];
        final bytes = Uint8List.fromList(<int>[1, 2, 3, 4]);
        final client = MockClient((request) async {
          requestedUrls.add(request.url.toString());
          if (request.url.path.endsWith('/missing')) {
            return http.Response('not found', 404);
          }
          if (request.url.path.endsWith('/boom')) {
            throw Exception('network down');
          }
          return http.Response.bytes(bytes, 200);
        });
        final logger = Logger();

        expect(
          await fetchDesktopArtworkImage(
            httpClient: client,
            imageUri: const ImageUri(''),
            logger: logger,
          ),
          isNull,
        );
        expect(
          await fetchDesktopArtworkImage(
            httpClient: client,
            imageUri: const ImageUri('spotify:image:ab67616d'),
            logger: logger,
          ),
          bytes,
        );
        expect(
          await fetchDesktopArtworkImage(
            httpClient: client,
            imageUri: const ImageUri('rawHash123'),
            logger: logger,
          ),
          bytes,
        );
        expect(
          await fetchDesktopArtworkImage(
            httpClient: client,
            imageUri: const ImageUri('https://i.scdn.co/image/direct'),
            logger: logger,
          ),
          bytes,
        );
        expect(
          await fetchDesktopArtworkImage(
            httpClient: client,
            imageUri: const ImageUri('missing'),
            logger: logger,
          ),
          isNull,
        );
        expect(
          await fetchDesktopArtworkImage(
            httpClient: client,
            imageUri: const ImageUri('boom'),
            logger: logger,
          ),
          isNull,
        );

        expect(requestedUrls, const <String>[
          'https://i.scdn.co/image/ab67616d',
          'https://i.scdn.co/image/rawHash123',
          'https://i.scdn.co/image/direct',
          'https://i.scdn.co/image/missing',
          'https://i.scdn.co/image/boom',
        ]);
      },
    );
  });
}
