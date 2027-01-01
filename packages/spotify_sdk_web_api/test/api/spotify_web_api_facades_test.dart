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
}
