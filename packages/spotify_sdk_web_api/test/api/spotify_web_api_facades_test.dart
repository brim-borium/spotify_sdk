import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_web_api/business.dart' as business;
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';
import 'package:test/test.dart';

class _FakeTokenProvider implements SpotifyAccessTokenProvider {
  new(this._handler);

  final Future<String> Function({required bool forceRefresh}) _handler;
  final List<bool> forceRefreshCalls = <bool>[];

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) {
    forceRefreshCalls.add(forceRefresh);
    return _handler(forceRefresh: forceRefresh);
  }
}

class _TrackingHttpClient extends SpotifyWebApiHttpClient {
  new({required super.tokenProvider, super.options});

  bool wasClosed = false;

  @override
  void close() {
    wasClosed = true;
    super.close();
  }
}

void main() {
  group('SpotifyPersonalWebApi', () {
    test('exposes all 12 Personal modular domain clients and metadata', () {
      final api = SpotifyPersonalWebApi(
        tokenProvider: _FakeTokenProvider(({required forceRefresh}) async {
          return 'tok';
        }),
        options: SpotifyWebApiClientOptions(
          inner: MockClient((_) async => http.Response('{}', 200)),
        ),
      );

      expect(SpotifyPersonalWebApi.apiVersion, isNotEmpty);
      expect(SpotifyPersonalWebApi.specVersion, '3.0.3');
      expect(api.baseUrl, SpotifyWebApiHttpClient.defaultBaseUri);
      expect(api.albums, isA<AlbumsApi>());
      expect(api.artists, isA<ArtistsApi>());
      expect(api.audiobooks, isA<AudiobooksApi>());
      expect(api.chapters, isA<ChaptersApi>());
      expect(api.episodes, isA<EpisodesApi>());
      expect(api.library, isA<LibraryApi>());
      expect(api.player, isA<PlayerApi>());
      expect(api.playlists, isA<PlaylistsApi>());
      expect(api.search, isA<SearchApi>());
      expect(api.shows, isA<ShowsApi>());
      expect(api.tracks, isA<TracksApi>());
      expect(api.users, isA<UsersApi>());

      api.close();
    });

    test(
      'executes generated player endpoint with 401 refresh and 429 backoff',
      () async {
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          return forceRefresh ? 'fresh_tok' : 'stale_tok';
        });
        final delays = <Duration>[];
        var attempts = 0;

        final api = SpotifyPersonalWebApi(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(
            delay: (duration) async {
              delays.add(duration);
            },
            inner: MockClient((request) async {
              attempts++;
              expect(request.url.path, '/v1/me/player/devices');
              if (attempts == 1) {
                expect(request.headers['Authorization'], 'Bearer stale_tok');
                return http.Response(
                  '{"error":{"status":401,"message":"Token expired"}}',
                  401,
                );
              }
              if (attempts == 2) {
                expect(request.headers['Authorization'], 'Bearer fresh_tok');
                return http.Response(
                  '{"error":{"status":429,"message":"Rate limit"}}',
                  429,
                  headers: const <String, String>{'Retry-After': '1'},
                );
              }
              return http.Response(
                jsonEncode(const <String, dynamic>{
                  'devices': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'id': 'dev_1',
                      'is_active': true,
                      'is_private_session': false,
                      'is_restricted': false,
                      'name': 'Living Room Speaker',
                      'type': 'Speaker',
                      'volume_percent': 65,
                      'supports_volume': true,
                    },
                  ],
                }),
                200,
              );
            }),
          ),
        );

        final response = await api.player.getAUsersAvailableDevices();
        expect(response, isNotNull);
        expect(response!.devices, hasLength(1));
        expect(response.devices.first.id, 'dev_1');
        expect(response.devices.first.name, 'Living Room Speaker');
        expect(response.devices.first.volumePercent, 65);
        expect(response.devices.first.supportsVolume, isTrue);
        expect(attempts, 3);
        expect(provider.forceRefreshCalls, const <bool>[false, true]);
        expect(delays, const <Duration>[Duration(seconds: 1)]);

        api.close();
      },
    );

    test('returns null on 204 and empty 200 bodies for nullable player GET '
        'endpoints', () async {
      final api = SpotifyPersonalWebApi(
        tokenProvider: _FakeTokenProvider(({required forceRefresh}) async {
          return 'tok';
        }),
        options: SpotifyWebApiClientOptions(
          inner: MockClient((request) async {
            if (request.url.path == '/v1/me/player/devices') {
              return http.Response('   ', 200);
            }
            return http.Response('', 204);
          }),
        ),
      );

      expect(await api.player.getAUsersAvailableDevices(), isNull);
      expect(await api.player.getQueue(), isNull);
      api.close();
    });

    test(
      'executes generated unified library endpoints and domain error mapping',
      () async {
        final api = SpotifyPersonalWebApi(
          tokenProvider: _FakeTokenProvider(({required forceRefresh}) async {
            return 'tok';
          }),
          options: SpotifyWebApiClientOptions(
            inner: MockClient((request) async {
              if (request.url.path == '/v1/me/library/contains') {
                expect(request.method, 'GET');
                expect(
                  request.url.queryParameters['uris'],
                  'spotify:track:1,spotify:album:2',
                );
                return http.Response('[true,false]', 200);
              }
              if (request.url.path == '/v1/me/library' &&
                  request.method == 'PUT') {
                return http.Response('', 200);
              }
              return http.Response(
                '{"error":{"status":400,"message":"Too many URIs"}}',
                400,
              );
            }),
          ),
        );

        final contains = await api.library.checkLibraryContains(
          uris: 'spotify:track:1,spotify:album:2',
        );
        expect(contains, const <bool>[true, false]);

        await api.library.saveLibraryItems(uris: 'spotify:track:1');

        await expectLater(
          api.library.removeLibraryItems(uris: 'bad'),
          throwsA(isA<SpotifyLibraryException>()),
        );

        api.close();
      },
    );

    test(
      'surfaces SpotifyQuotaExceededException immediately on QUOTA_EXCEEDED',
      () async {
        final delays = <Duration>[];
        final api = SpotifyPersonalWebApi(
          tokenProvider: _FakeTokenProvider(({required forceRefresh}) async {
            return 'tok';
          }),
          options: SpotifyWebApiClientOptions(
            delay: (duration) async {
              delays.add(duration);
            },
            inner: MockClient(
              (_) async => http.Response(
                jsonEncode(const <String, dynamic>{
                  'error': <String, dynamic>{
                    'status': 429,
                    'message': 'Quota exceeded',
                    'reason': 'QUOTA_EXCEEDED',
                  },
                }),
                429,
                headers: const <String, String>{'Retry-After': '1'},
              ),
            ),
          ),
        );

        await expectLater(
          api.player.getAUsersAvailableDevices(),
          throwsA(isA<SpotifyQuotaExceededException>()),
        );
        expect(delays, isEmpty);

        api.close();
      },
    );

    test(
      'withClient does not close caller-provided SpotifyWebApiHttpClient',
      () {
        final sharedClient = _TrackingHttpClient(
          tokenProvider: _FakeTokenProvider(({required forceRefresh}) async {
            return 'tok';
          }),
          options: SpotifyWebApiClientOptions(
            inner: MockClient((_) async => http.Response('{}', 200)),
          ),
        );

        SpotifyPersonalWebApi.withClient(sharedClient).close();
        expect(sharedClient.wasClosed, isFalse);

        business.SpotifyBusinessWebApi.withClient(sharedClient).close();
        expect(sharedClient.wasClosed, isFalse);

        sharedClient.close();
        expect(sharedClient.wasClosed, isTrue);
      },
    );

    test('withClient resolves domain-typed SpotifyExceptions by default for '
        'Personal and Business facades', () async {
      final sharedClient = SpotifyWebApiHttpClient(
        tokenProvider: _FakeTokenProvider(({required forceRefresh}) async {
          return 'tok';
        }),
        options: SpotifyWebApiClientOptions(
          inner: MockClient(
            (_) async => http.Response(
              '{"error":{"status":404,"message":"Not found"}}',
              404,
            ),
          ),
        ),
      );

      final personal = SpotifyPersonalWebApi.withClient(sharedClient);
      final biz = business.SpotifyBusinessWebApi.withClient(sharedClient);

      await expectLater(
        personal.player.getAUsersAvailableDevices(),
        throwsA(isA<SpotifyConnectionException>()),
      );
      await expectLater(
        personal.player.setVolumeForUsersPlayback(volumePercent: 40),
        throwsA(isA<SpotifyPlaybackException>()),
      );
      await expectLater(
        personal.library.checkLibraryContains(uris: 'spotify:track:1'),
        throwsA(isA<SpotifyLibraryException>()),
      );
      await expectLater(
        biz.player.getAUsersAvailableDevices(),
        throwsA(isA<SpotifyConnectionException>()),
      );
      await expectLater(
        biz.player.pauseAUsersPlayback(),
        throwsA(isA<SpotifyPlaybackException>()),
      );
      await expectLater(
        biz.library.checkLibraryContains(uris: 'spotify:track:1'),
        throwsA(isA<SpotifyLibraryException>()),
      );

      personal.close();
      biz.close();
      sharedClient.close();
    });

    test('inferErrorDomain maps connection, playback, library, and general '
        'paths consistently', () {
      expect(
        SpotifyWebApiHttpClient.inferErrorDomain(
          Uri.https('api.spotify.com', '/v1/me/player'),
        ),
        SpotifyErrorDomain.connection,
      );
      expect(
        SpotifyWebApiHttpClient.inferErrorDomain(
          Uri.https('api.spotify.com', '/v1/me/player/devices'),
        ),
        SpotifyErrorDomain.connection,
      );
      expect(
        SpotifyWebApiHttpClient.inferErrorDomain(
          Uri.https('api.spotify.com', '/v1/me/player/volume'),
        ),
        SpotifyErrorDomain.playback,
      );
      expect(
        SpotifyWebApiHttpClient.inferErrorDomain(
          Uri.https('api.spotify.com', '/v1/me/library/contains'),
        ),
        SpotifyErrorDomain.library,
      );
      expect(
        SpotifyWebApiHttpClient.inferErrorDomain(
          Uri.https('api.spotify.com', '/v1/me'),
        ),
        SpotifyErrorDomain.general,
      );
    });
  });

  group('SpotifyBusinessWebApi', () {
    test('exposes all 15 Business modular domain clients and Business '
        'routes', () async {
      final api = business.SpotifyBusinessWebApi(
        tokenProvider: _FakeTokenProvider(({required forceRefresh}) async {
          return 'biz_tok';
        }),
        options: SpotifyWebApiClientOptions(
          inner: MockClient((request) async {
            expect(request.headers['Authorization'], 'Bearer biz_tok');
            if (request.url.path == '/v1/markets') {
              return http.Response(
                jsonEncode(const <String, dynamic>{
                  'markets': <String>['US', 'DE', 'JP'],
                }),
                200,
              );
            }
            if (request.url.path == '/v1/browse/categories') {
              return http.Response(
                jsonEncode(const <String, dynamic>{
                  'categories': <String, dynamic>{
                    'href': 'https://api.spotify.com/v1/browse/categories',
                    'limit': 20,
                    'next': null,
                    'offset': 0,
                    'previous': null,
                    'total': 1,
                    'items': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'href':
                            'https://api.spotify.com/v1/browse/categories/pop',
                        'icons': <Map<String, dynamic>>[],
                        'id': 'pop',
                        'name': 'Pop',
                      },
                    ],
                  },
                }),
                200,
              );
            }
            if (request.url.path == '/v1/me') {
              return http.Response(
                jsonEncode(const <String, dynamic>{
                  'id': 'user_1',
                  'display_name': 'Business Dev',
                  'email': 'biz@example.com',
                  'country': 'DE',
                  'product': 'premium',
                }),
                200,
              );
            }
            return http.Response('{}', 200);
          }),
        ),
      );

      expect(business.SpotifyBusinessWebApi.apiVersion, isNotEmpty);
      expect(business.SpotifyBusinessWebApi.specVersion, '3.0.3');
      expect(api.albums, isA<business.BusinessAlbumsApi>());
      expect(api.artists, isA<business.BusinessArtistsApi>());
      expect(api.audiobooks, isA<business.BusinessAudiobooksApi>());
      expect(api.categories, isA<business.BusinessCategoriesApi>());
      expect(api.chapters, isA<business.BusinessChaptersApi>());
      expect(api.episodes, isA<business.BusinessEpisodesApi>());
      expect(api.genres, isA<business.BusinessGenresApi>());
      expect(api.library, isA<business.BusinessLibraryApi>());
      expect(api.markets, isA<business.BusinessMarketsApi>());
      expect(api.player, isA<business.BusinessPlayerApi>());
      expect(api.playlists, isA<business.BusinessPlaylistsApi>());
      expect(api.search, isA<business.BusinessSearchApi>());
      expect(api.shows, isA<business.BusinessShowsApi>());
      expect(api.tracks, isA<business.BusinessTracksApi>());
      expect(api.users, isA<business.BusinessUsersApi>());

      final markets = await api.markets.getAvailableMarkets();
      expect(markets.markets, const <String>['US', 'DE', 'JP']);

      final categories = await api.categories.getCategories();
      expect(categories.categories.items.single.id, 'pop');

      // Verify Business-tier response fields (email/country/product) exist.
      final me = await api.users.getCurrentUsersProfile();
      expect(me.email, 'biz@example.com');
      expect(me.country, 'DE');
      expect(me.product, 'premium');

      api.close();
    });
  });

  group('Live Spotify schema drift fixtures', () {
    test('PlayerApi.getQueue deserializes catalog tracks, local tracks, sparse '
        'podcast episodes (is_externally_hosted: null), and currently_playing: '
        'null', () async {
      var callCount = 0;
      final api = SpotifyPersonalWebApi(
        tokenProvider: _FakeTokenProvider(
          ({required forceRefresh}) async => 'tok',
        ),
        options: SpotifyWebApiClientOptions(
          inner: MockClient((request) async {
            expect(request.url.path, '/v1/me/player/queue');
            callCount++;
            if (callCount == 1) {
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'currently_playing': <String, dynamic>{
                    'type': 'track',
                    'is_local': true,
                    'id': null,
                    'href': null,
                    'external_urls': null,
                    'name': 'Local Demo',
                    'uri': 'spotify:local:Indie:Demo:Local+Demo:180',
                    'duration_ms': 180000,
                    'album': <String, dynamic>{
                      'album_type': null,
                      'artists': <dynamic>[],
                      'external_urls': <String, dynamic>{},
                      'href': null,
                      'id': null,
                      'images': <dynamic>[],
                      'name': 'Local Album',
                      'release_date': null,
                      'release_date_precision': null,
                      'total_tracks': 0,
                      'type': 'album',
                      'uri': null,
                    },
                    'artists': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'external_urls': <String, dynamic>{},
                        'href': null,
                        'id': null,
                        'name': 'Local Artist',
                        'type': 'artist',
                        'uri': null,
                      },
                    ],
                  },
                  'queue': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'type': 'track',
                      'id': 'cat_1',
                      'name': 'Catalog Song',
                      'uri': 'spotify:track:cat_1',
                      'duration_ms': 210000,
                      'album': <String, dynamic>{
                        'name': 'Catalog Album',
                        'uri': 'spotify:album:alb_1',
                        'images': <Map<String, dynamic>>[
                          <String, dynamic>{
                            'url': 'https://i.scdn.co/image/cat_1',
                          },
                        ],
                      },
                      'artists': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'name': 'Catalog Artist',
                          'uri': 'spotify:artist:art_1',
                        },
                      ],
                    },
                    <String, dynamic>{
                      'type': 'episode',
                      'id': 'ep_1',
                      'name': 'Sparse Podcast Episode',
                      'uri': 'spotify:episode:ep_1',
                      'duration_ms': 900000,
                      'is_externally_hosted': null,
                      'show': <String, dynamic>{
                        'name': 'Sparse Show',
                        'uri': 'spotify:show:show_1',
                        'publisher': 'Indie Network',
                        'is_externally_hosted': null,
                      },
                    },
                  ],
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode(const <String, dynamic>{
                'currently_playing': null,
                'queue': <dynamic>[],
              }),
              200,
            );
          }),
        ),
      );

      final first = await api.player.getQueue();
      expect(first, isNotNull);
      expect(first!.currentlyPlaying, isA<TrackObject>());
      final localTrack = first.currentlyPlaying! as TrackObject;
      expect(localTrack.isLocal, isTrue);
      expect(localTrack.name, 'Local Demo');
      expect(localTrack.album?.name, 'Local Album');
      expect(localTrack.album?.id, isNull);
      expect(localTrack.album?.uri, isNull);
      expect(localTrack.artists?.single.name, 'Local Artist');
      expect(localTrack.artists?.single.id, isNull);

      expect(first.queue, hasLength(2));
      final catalogTrack = first.queue![0] as TrackObject;
      expect(catalogTrack.name, 'Catalog Song');
      expect(
        catalogTrack.album?.images?.single.url,
        'https://i.scdn.co/image/cat_1',
      );
      expect(catalogTrack.album?.images?.single.height, isNull);

      final episode = first.queue![1] as EpisodeObject;
      expect(episode.name, 'Sparse Podcast Episode');
      expect(episode.isExternallyHosted, isNull);
      expect(episode.show2?.name, 'Sparse Show');
      // Deprecated in Spotify's OpenAPI spec but still returned on live shows.
      // ignore: deprecated_member_use_from_same_package
      expect(episode.show2?.publisher, 'Indie Network');
      expect(episode.show2?.isExternallyHosted, isNull);

      final idle = await api.player.getQueue();
      expect(idle, isNotNull);
      expect(idle!.currentlyPlaying, isNull);
      expect(idle.queue, isEmpty);

      api.close();
    });

    test('PlayerApi playback state and currently playing deserialize local '
        'tracks, sparse episodes, and null items cleanly', () async {
      final api = SpotifyPersonalWebApi(
        tokenProvider: _FakeTokenProvider(
          ({required forceRefresh}) async => 'tok',
        ),
        options: SpotifyWebApiClientOptions(
          inner: MockClient((request) async {
            if (request.url.path == '/v1/me/player') {
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'is_playing': true,
                  'currently_playing_type': 'track',
                  'context': null,
                  'progress_ms': null,
                  'item': <String, dynamic>{
                    'type': 'track',
                    'is_local': true,
                    'name': 'Local State Track',
                    'uri': 'spotify:local:A:B:Local+State+Track:120',
                    'album': <String, dynamic>{'name': 'Local State Album'},
                    'artists': <Map<String, dynamic>>[
                      <String, dynamic>{'name': 'Local State Artist'},
                    ],
                  },
                }),
                200,
              );
            }
            if (request.url.path == '/v1/me/player/currently-playing' &&
                request.url.queryParameters['additional_types'] == 'episode') {
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'is_playing': true,
                  'currently_playing_type': 'episode',
                  'item': <String, dynamic>{
                    'type': 'episode',
                    'name': 'Live Episode',
                    'uri': 'spotify:episode:live_1',
                    'is_externally_hosted': null,
                    'show': <String, dynamic>{
                      'name': 'Live Show',
                      'is_externally_hosted': null,
                    },
                  },
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode(const <String, dynamic>{
                'is_playing': false,
                'currently_playing_type': 'unknown',
                'context': null,
                'item': null,
              }),
              200,
            );
          }),
        ),
      );

      final state = await api.player
          .getInformationAboutTheUsersCurrentPlayback();
      expect(state?.context, isNull);
      expect(state?.progressMs, isNull);
      expect(state?.item, isA<TrackObject>());
      final stateTrack = state!.item! as TrackObject;
      expect(stateTrack.isLocal, isTrue);
      expect(stateTrack.album?.name, 'Local State Album');

      final currentEpisode = await api.player.getTheUsersCurrentlyPlayingTrack(
        additionalTypes: 'episode',
      );
      expect(currentEpisode?.item, isA<EpisodeObject>());
      final ep = currentEpisode!.item! as EpisodeObject;
      expect(ep.name, 'Live Episode');
      expect(ep.isExternallyHosted, isNull);
      expect(ep.show2?.name, 'Live Show');

      final emptyCurrent = await api.player.getTheUsersCurrentlyPlayingTrack();
      expect(emptyCurrent?.item, isNull);
      expect(emptyCurrent?.context, isNull);

      api.close();
    });

    test(
      'PlaylistsApi.getPlaylistsItems handles null items, null track/added_at, '
      'and local track items',
      () async {
        final api = SpotifyPersonalWebApi(
          tokenProvider: _FakeTokenProvider(
            ({required forceRefresh}) async => 'tok',
          ),
          options: SpotifyWebApiClientOptions(
            inner: MockClient((request) async {
              expect(request.url.path, '/v1/playlists/pl_drift/items');
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'href': 'https://api.spotify.com/v1/playlists/pl_drift/items',
                  'limit': 20,
                  'offset': 0,
                  'total': 3,
                  'next': null,
                  'previous': null,
                  'items': <dynamic>[
                    null,
                    <String, dynamic>{
                      'added_at': null,
                      'added_by': null,
                      'is_local': false,
                      'item': null,
                      'track': null,
                    },
                    <String, dynamic>{
                      'added_at': '2026-01-01T00:00:00Z',
                      'is_local': true,
                      'item': <String, dynamic>{
                        'type': 'track',
                        'is_local': true,
                        'name': 'Local Playlist File',
                        'uri': 'spotify:local:X:Y:Local+Playlist+File:200',
                        'album': <String, dynamic>{'name': 'Local Folder'},
                        'artists': <Map<String, dynamic>>[
                          <String, dynamic>{'name': 'Local Author'},
                        ],
                      },
                    },
                  ],
                }),
                200,
              );
            }),
          ),
        );

        final page = await api.playlists.getPlaylistsItems(
          playlistId: 'pl_drift',
        );
        expect(page.items, hasLength(3));
        expect(page.items[0], isNull);
        expect(page.items[1]?.addedAt, isNull);
        expect(page.items[1]?.addedBy, isNull);
        expect(page.items[1]?.item, isNull);
        // Deprecated legacy field tested intentionally for null tolerance.
        // ignore: deprecated_member_use_from_same_package
        expect(page.items[1]?.track, isNull);
        expect(page.items[2]?.isLocal, isTrue);
        expect(page.items[2]?.item, isA<LocalTrackObject>());
        final localPlaylistItem = page.items[2]!.item! as LocalTrackObject;
        expect(localPlaylistItem.name, 'Local Playlist File');

        api.close();
      },
    );
  });
}
