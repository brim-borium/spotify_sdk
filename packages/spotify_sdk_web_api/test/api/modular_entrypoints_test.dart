import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_web_api/library.dart';
import 'package:spotify_sdk_web_api/player.dart';
import 'package:test/test.dart';

class _StaticTokenProvider implements SpotifyAccessTokenProvider {
  const new();

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async =>
      'modular_tok';
}

T _expectType<T>(T value) => value;

void main() {
  group('Modular player.dart & library.dart entrypoints', () {
    test('PlayerApi and LibraryApi default to Spotify Web API baseUrl and work '
        'standalone with SpotifyWebApiHttpClient', () async {
      final seenRequests = <String>[];
      final client = SpotifyWebApiHttpClient(
        tokenProvider: const _StaticTokenProvider(),
        options: SpotifyWebApiClientOptions(
          inner: MockClient((request) async {
            expect(request.url.scheme, 'https');
            expect(request.url.host, 'api.spotify.com');
            seenRequests.add('${request.method} ${request.url.path}');
            if (request.url.path == '/v1/me/player/volume') {
              expect(request.url.queryParameters['volume_percent'], '80');
              return http.Response('', 204);
            }
            if (request.url.path == '/v1/me/player') {
              final body = jsonDecode(request.body) as Map<String, dynamic>;
              expect(body['device_ids'], const <String>['web_1']);
              expect(body['play'], isTrue);
              return http.Response('', 204);
            }
            if (request.url.path == '/v1/me/library/contains') {
              return http.Response('[true]', 200);
            }
            return http.Response('', 204);
          }),
        ),
      );

      final player = PlayerApi(client);
      final library = LibraryApi(client);

      expect(player.baseUrl, SpotifyWebApiHttpClient.defaultBaseUri);
      expect(library.baseUrl, SpotifyWebApiHttpClient.defaultBaseUri);

      await player.setVolumeForUsersPlayback(volumePercent: 80);
      await player.transferAUsersPlayback(
        body: const TransferAUsersPlaybackRequest(
          deviceIds: <String>['web_1'],
          play: true,
        ),
      );
      final saved = await library.checkLibraryContains(
        uris: 'spotify:track:123',
      );

      expect(saved, const <bool>[true]);
      expect(seenRequests, const <String>[
        'PUT /v1/me/player/volume',
        'PUT /v1/me/player',
        'GET /v1/me/library/contains',
      ]);

      client.close();
    });

    test(
      'PlayerApi and LibraryApi support explicit baseUrl overrides',
      () async {
        final seenUris = <Uri>[];
        final customBase = Uri.https('proxy.example.com', '/spotify/v1');
        final client = SpotifyWebApiHttpClient(
          tokenProvider: const _StaticTokenProvider(),
          options: SpotifyWebApiClientOptions(
            inner: MockClient((request) async {
              seenUris.add(request.url);
              if (request.url.path.endsWith('/me/library/contains')) {
                return http.Response('[false]', 200);
              }
              return http.Response('', 204);
            }),
          ),
        );

        final player = PlayerApi(client, baseUrl: customBase);
        final library = LibraryApi(client, baseUrl: customBase);

        expect(player.baseUrl, customBase);
        expect(library.baseUrl, customBase);

        await player.pauseAUsersPlayback();
        await library.checkLibraryContains(uris: 'spotify:track:123');

        expect(seenUris[0].host, 'proxy.example.com');
        expect(seenUris[0].path, '/spotify/v1/me/player/pause');
        expect(seenUris[1].host, 'proxy.example.com');
        expect(seenUris[1].path, '/spotify/v1/me/library/contains');

        client.close();
      },
    );

    test(
      'modular PlayerApi and LibraryApi resolve domain-typed SpotifyExceptions '
      'by default without explicit errorDomainResolver',
      () async {
        final client = SpotifyWebApiHttpClient(
          tokenProvider: const _StaticTokenProvider(),
          options: SpotifyWebApiClientOptions(
            inner: MockClient((request) async {
              return http.Response(
                '{"error":{"status":404,"message":"Not found"}}',
                404,
              );
            }),
          ),
        );

        final player = PlayerApi(client);
        final library = LibraryApi(client);

        await expectLater(
          player.getAUsersAvailableDevices(),
          throwsA(isA<SpotifyConnectionException>()),
        );
        await expectLater(
          player.transferAUsersPlayback(
            body: const TransferAUsersPlaybackRequest(
              deviceIds: <String>['dev_1'],
            ),
          ),
          throwsA(isA<SpotifyConnectionException>()),
        );
        await expectLater(
          player.setVolumeForUsersPlayback(volumePercent: 50),
          throwsA(isA<SpotifyPlaybackException>()),
        );
        await expectLater(
          library.checkLibraryContains(uris: 'spotify:track:123'),
          throwsA(isA<SpotifyLibraryException>()),
        );

        client.close();
      },
    );

    test('player.dart exports complete nested TrackObject and EpisodeObject '
        'model graph for getQueue and playback state', () async {
      final client = SpotifyWebApiHttpClient(
        tokenProvider: const _StaticTokenProvider(),
        options: SpotifyWebApiClientOptions(
          inner: MockClient((request) async {
            if (request.url.path == '/v1/me/player/queue') {
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'currently_playing': <String, dynamic>{
                    'type': 'track',
                    'id': 'trk_1',
                    'name': 'Modular Track',
                    'uri': 'spotify:track:trk_1',
                    'external_urls': <String, dynamic>{
                      'spotify': 'https://open.spotify.com/track/trk_1',
                    },
                    'external_ids': <String, dynamic>{'isrc': 'US1234567890'},
                    'restrictions': <String, dynamic>{'reason': 'market'},
                    'album': <String, dynamic>{
                      'id': 'alb_1',
                      'name': 'Modular Album',
                      'album_type': 'album',
                      'release_date': '2026-01-01',
                      'release_date_precision': 'day',
                      'restrictions': <String, dynamic>{'reason': 'market'},
                      'images': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'url': 'https://i.scdn.co/image/alb_1',
                          'height': 640,
                          'width': 640,
                        },
                      ],
                      'artists': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'id': 'art_1',
                          'name': 'Album Artist',
                          'type': 'artist',
                        },
                      ],
                    },
                    'artists': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'id': 'art_1',
                        'name': 'Track Artist',
                        'type': 'artist',
                      },
                    ],
                  },
                  'queue': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'type': 'episode',
                      'id': 'ep_1',
                      'name': 'Modular Episode',
                      'uri': 'spotify:episode:ep_1',
                      'release_date_precision': 'day',
                      'resume_point': <String, dynamic>{
                        'fully_played': false,
                        'resume_position_ms': 42000,
                      },
                      'restrictions': <String, dynamic>{'reason': 'explicit'},
                      'images': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'url': 'https://i.scdn.co/image/ep_1',
                          'height': 300,
                          'width': 300,
                        },
                      ],
                      'show': <String, dynamic>{
                        'id': 'shw_1',
                        'name': 'Modular Show',
                        'copyrights': <Map<String, dynamic>>[
                          <String, dynamic>{'text': '2026 Studio', 'type': 'C'},
                        ],
                      },
                    },
                  ],
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode(<String, dynamic>{
                'is_playing': true,
                'currently_playing_type': 'track',
                'item': <String, dynamic>{
                  'type': 'track',
                  'id': 'trk_2',
                  'name': 'Playback Track',
                  'album': <String, dynamic>{'name': 'Playback Album'},
                },
              }),
              200,
            );
          }),
        ),
      );

      final player = PlayerApi(client);

      final queue = _expectType<QueueObject?>(await player.getQueue());
      expect(queue, isNotNull);

      final current = _expectType<QueueObjectCurrentlyPlaying?>(
        queue!.currentlyPlaying,
      );
      expect(current, isA<TrackObject>());
      final track = current! as TrackObject;
      final album = _expectType<SimplifiedAlbumObject?>(track.album);
      final artists = _expectType<List<SimplifiedArtistObject>?>(track.artists);
      final albumImages = _expectType<List<ImageObject>?>(album?.images);
      final trackUrls = _expectType<ExternalUrlObject?>(track.externalUrls);
      // Deprecated in Spotify's OpenAPI spec, verified exported for typing.
      // ignore: deprecated_member_use_from_same_package
      final externalIds = _expectType<ExternalIdObject?>(track.externalIds);
      final trackRestriction = _expectType<TrackRestrictionObject?>(
        track.restrictions,
      );
      final albumRestriction = _expectType<AlbumRestrictionObject?>(
        album?.restrictions,
      );

      expect(album?.name, 'Modular Album');
      expect(album?.albumType, isA<SimplifiedAlbumObjectAlbumType>());
      expect(albumRestriction?.reason, isA<AlbumRestrictionObjectReason>());
      expect(artists?.single.name, 'Track Artist');
      expect(albumImages?.single.url, 'https://i.scdn.co/image/alb_1');
      expect(trackUrls?.spotify, 'https://open.spotify.com/track/trk_1');
      expect(externalIds?.isrc, 'US1234567890');
      expect(trackRestriction?.reason, 'market');

      final queuedItem = _expectType<QueueObjectQueueItem>(queue.queue!.single);
      expect(queuedItem, isA<EpisodeObject>());
      final episode = queuedItem as EpisodeObject;
      final resumePoint = _expectType<ResumePointObject?>(episode.resumePoint);
      final episodeRestriction = _expectType<EpisodeRestrictionObject?>(
        episode.restrictions,
      );
      final show = _expectType<SimplifiedShowObject?>(episode.show2);
      final copyrights = _expectType<List<CopyrightObject>?>(show?.copyrights);
      final episodeImages = _expectType<List<ImageObject>?>(episode.images);

      expect(resumePoint?.resumePositionMs, 42000);
      expect(episodeRestriction?.reason, 'explicit');
      expect(show?.name, 'Modular Show');
      expect(copyrights?.single.text, '2026 Studio');
      expect(episodeImages?.single.url, 'https://i.scdn.co/image/ep_1');

      final state = _expectType<CurrentlyPlayingContextObject?>(
        await player.getInformationAboutTheUsersCurrentPlayback(),
      );
      final stateItem = _expectType<CurrentlyPlayingContextObjectItem?>(
        state?.item,
      );
      expect(stateItem, isA<TrackObject>());
      expect((stateItem! as TrackObject).album?.name, 'Playback Album');

      // Verify callers using only `player.dart` can construct nested fixtures.
      const fixtureAlbum = SimplifiedAlbumObject(
        name: 'Fixture Album',
        images: <ImageObject>[ImageObject(url: 'https://example.com/a.jpg')],
        artists: <SimplifiedArtistObject>[
          SimplifiedArtistObject(name: 'Fixture Artist'),
        ],
      );
      const fixtureResume = ResumePointObject(
        fullyPlayed: true,
        resumePositionMs: 0,
      );
      expect(fixtureAlbum.images?.single.url, 'https://example.com/a.jpg');
      expect(fixtureResume.fullyPlayed, isTrue);

      client.close();
    });
  });
}
