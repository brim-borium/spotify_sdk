import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_example/controllers/web_api_controller.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

class _StaticTokenProvider implements SpotifyAccessTokenProvider {
  const new();

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async =>
      'test_access_token';
}

SpotifyPersonalWebApi _apiWithMock(MockClient mock) => SpotifyPersonalWebApi(
  tokenProvider: const _StaticTokenProvider(),
  options: SpotifyWebApiClientOptions(inner: mock),
);

void main() {
  group('WebApiController (real SpotifyPersonalWebApi integration)', () {
    test('search checks library status for both tracks and albums and '
        'preserves previous filter on failure', () async {
      final containsQueries = <String>[];
      var failAlbumSearch = false;

      final api = _apiWithMock(
        MockClient((request) async {
          if (request.url.path == '/v1/search') {
            final type = request.url.queryParameters['type'];
            if (type == 'album' && failAlbumSearch) {
              return http.Response(
                '{"error":{"status":500,"message":"Upstream failure"}}',
                500,
              );
            }
            if (type == 'album') {
              return http.Response(
                jsonEncode(<String, Object?>{
                  'albums': <String, Object?>{
                    'href': 'https://api.spotify.com/v1/search',
                    'limit': 10,
                    'next': null,
                    'offset': 0,
                    'previous': null,
                    'total': 1,
                    'items': <Map<String, Object?>>[
                      <String, Object?>{
                        'id': 'al_1',
                        'name': 'Discovery',
                        'uri': 'spotify:album:al_1',
                      },
                    ],
                  },
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode(<String, Object?>{
                'tracks': <String, Object?>{
                  'href': 'https://api.spotify.com/v1/search',
                  'limit': 10,
                  'next': null,
                  'offset': 0,
                  'previous': null,
                  'total': 1,
                  'items': <Map<String, Object?>>[
                    <String, Object?>{
                      'id': 'tr_1',
                      'name': 'Digital Love',
                      'uri': 'spotify:track:tr_1',
                      'type': 'track',
                    },
                  ],
                },
              }),
              200,
            );
          }
          if (request.url.path == '/v1/me/library/contains') {
            final uris = request.url.queryParameters['uris'] ?? '';
            containsQueries.add(uris);
            return http.Response('[true]', 200);
          }
          return http.Response('{}', 404);
        }),
      );
      final recordedErrors = <SpotifyException>[];
      final controller = WebApiController(
        api: api,
        onSpotifyError: (_, error) => recordedErrors.add(error),
      );
      addTearDown(() {
        controller.dispose();
        api.close();
      });

      await controller.search('Daft Punk', type: SearchTypeItem.track);
      await Future<void>.delayed(Duration.zero);
      expect(controller.searchType, SearchTypeItem.track);
      expect(controller.searchTracks.single.name, 'Digital Love');
      expect(controller.isUriSavedInLibrary('spotify:track:tr_1'), isTrue);

      // Failed album search must not corrupt active searchType or prior results
      failAlbumSearch = true;
      final failed = await controller.search(
        'Daft Punk',
        type: SearchTypeItem.album,
      );
      expect(failed, isNull);
      expect(recordedErrors, hasLength(1));
      expect(controller.searchType, SearchTypeItem.track);
      expect(controller.searchTracks.single.name, 'Digital Love');

      // Successful album search checks library status for albums too
      failAlbumSearch = false;
      await controller.search('Daft Punk', type: SearchTypeItem.album);
      await Future<void>.delayed(Duration.zero);
      expect(controller.searchType, SearchTypeItem.album);
      expect(controller.searchAlbums.single.name, 'Discovery');
      expect(controller.isUriSavedInLibrary('spotify:album:al_1'), isTrue);
      expect(containsQueries, const <String>[
        'spotify:track:tr_1',
        'spotify:album:al_1',
      ]);
    });

    test('playlists pagination, drill-down library check, and failure recovery '
        'work end to end', () async {
      final containsQueries = <String>[];
      var failPlaylistItems = true;

      final api = _apiWithMock(
        MockClient((request) async {
          if (request.url.path == '/v1/me/playlists') {
            final offset = int.parse(
              request.url.queryParameters['offset'] ?? '0',
            );
            if (offset == 0) {
              return http.Response(
                jsonEncode(<String, Object?>{
                  'href': 'https://api.spotify.com/v1/me/playlists?offset=0',
                  'limit': 1,
                  'next': 'https://api.spotify.com/v1/me/playlists?offset=1&limit=1',
                  'offset': 0,
                  'previous': null,
                  'total': 2,
                  'items': <Map<String, Object?>>[
                    <String, Object?>{
                      'id': 'pl_1',
                      'name': 'Roadtrip',
                      'uri': 'spotify:playlist:pl_1',
                    },
                  ],
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode(<String, Object?>{
                'href': 'https://api.spotify.com/v1/me/playlists?offset=1',
                'limit': 1,
                'next': null,
                'offset': 1,
                'previous': null,
                'total': 2,
                'items': <Map<String, Object?>>[
                  <String, Object?>{
                    'id': 'pl_2',
                    'name': 'Focus',
                    'uri': 'spotify:playlist:pl_2',
                  },
                ],
              }),
              200,
            );
          }
          if (request.url.path == '/v1/playlists/pl_1/items') {
            if (failPlaylistItems) {
              return http.Response(
                '{"error":{"status":404,"message":"Not found"}}',
                404,
              );
            }
            final offset = int.parse(
              request.url.queryParameters['offset'] ?? '0',
            );
            if (offset == 0) {
              return http.Response(
                jsonEncode(<String, Object?>{
                  'href': 'https://api.spotify.com/v1/playlists/pl_1/items',
                  'limit': 1,
                  'next': 'https://api.spotify.com/v1/playlists/pl_1/items?offset=1&limit=1',
                  'offset': 0,
                  'previous': null,
                  'total': 2,
                  'items': <Map<String, Object?>>[
                    <String, Object?>{
                      'item': <String, Object?>{
                        'id': 'pt_1',
                        'name': 'Track One',
                        'type': 'track',
                        'is_local': false,
                        'uri': 'spotify:track:pt_1',
                      },
                    },
                  ],
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode(<String, Object?>{
                'href': 'https://api.spotify.com/v1/playlists/pl_1/items',
                'limit': 1,
                'next': null,
                'offset': 1,
                'previous': null,
                'total': 2,
                'items': <Map<String, Object?>>[
                  <String, Object?>{
                    'item': <String, Object?>{
                      'id': 'pt_2',
                      'name': 'Track Two',
                      'type': 'track',
                      'is_local': false,
                      'uri': 'spotify:track:pt_2',
                    },
                  },
                ],
              }),
              200,
            );
          }
          if (request.url.path == '/v1/me/library/contains') {
            containsQueries.add(request.url.queryParameters['uris'] ?? '');
            return http.Response('[true]', 200);
          }
          return http.Response('{}', 404);
        }),
      );
      final controller = WebApiController(api: api);
      addTearDown(() {
        controller.dispose();
        api.close();
      });

      await controller.fetchPlaylists(limit: 1);
      expect(controller.playlists.map((p) => p.name), const <String>[
        'Roadtrip',
      ]);
      expect(controller.hasMorePlaylists, isTrue);

      await controller.loadMorePlaylists();
      expect(controller.playlists.map((p) => p.name), const <String>[
        'Roadtrip',
        'Focus',
      ]);
      expect(controller.hasMorePlaylists, isFalse);

      // Failed openPlaylist sets failed flag instead of staying stuck loading
      final playlist = controller.playlists.first;
      await controller.openPlaylist(playlist, limit: 1);
      expect(controller.selectedPlaylistItemsFailed, isTrue);
      expect(controller.hasLoadedSelectedPlaylistItems, isFalse);

      // Retry succeeds and checks library status on both page 1 and page 2
      failPlaylistItems = false;
      await controller.openPlaylist(playlist, limit: 1);
      await Future<void>.delayed(Duration.zero);
      expect(controller.selectedPlaylistItemsFailed, isFalse);
      expect(controller.hasLoadedSelectedPlaylistItems, isTrue);
      expect(controller.isUriSavedInLibrary('spotify:track:pt_1'), isTrue);

      await controller.loadMoreSelectedPlaylistItems();
      await Future<void>.delayed(Duration.zero);
      expect(controller.selectedPlaylistItems, hasLength(2));
      expect(controller.isUriSavedInLibrary('spotify:track:pt_2'), isTrue);
      expect(containsQueries, const <String>[
        'spotify:track:pt_1',
        'spotify:track:pt_2',
      ]);
    });

    test('top items, cursor-paginated recently played, saved tracks total '
        'decrement, and clear() work end to end', () async {
      final containsQueries = <String>[];
      final libraryMutations = <String>[];

      final api = _apiWithMock(
        MockClient((request) async {
          if (request.url.path == '/v1/me') {
            return http.Response(
              jsonEncode(<String, Object?>{
                'id': 'user_9',
                'display_name': 'Tobi',
              }),
              200,
            );
          }
          if (request.url.path == '/v1/me/top/tracks') {
            final offset = int.parse(
              request.url.queryParameters['offset'] ?? '0',
            );
            if (offset == 0) {
              return http.Response(
                jsonEncode(<String, Object?>{
                  'href': 'https://api.spotify.com/v1/me/top/tracks',
                  'limit': 1,
                  'next': 'https://api.spotify.com/v1/me/top/tracks?offset=1&limit=1',
                  'offset': 0,
                  'previous': null,
                  'total': 2,
                  'items': <Map<String, Object?>>[
                    <String, Object?>{
                      'id': 'top_1',
                      'name': 'Top One',
                      'type': 'track',
                      'uri': 'spotify:track:top_1',
                    },
                  ],
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode(<String, Object?>{
                'href': 'https://api.spotify.com/v1/me/top/tracks',
                'limit': 1,
                'next': null,
                'offset': 1,
                'previous': null,
                'total': 2,
                'items': <Map<String, Object?>>[
                  <String, Object?>{
                    'id': 'top_2',
                    'name': 'Top Two',
                    'type': 'track',
                    'uri': 'spotify:track:top_2',
                  },
                ],
              }),
              200,
            );
          }
          if (request.url.path == '/v1/me/player/recently-played') {
            final before = request.url.queryParameters['before'];
            if (before == null) {
              return http.Response(
                jsonEncode(<String, Object?>{
                  'href':
                      'https://api.spotify.com/v1/me/player/recently-played',
                  'limit': 1,
                  'next': 'https://api.spotify.com/v1/me/player/recently-played?before=1000',
                  'cursors': <String, Object?>{'before': '1000'},
                  'items': <Map<String, Object?>>[
                    <String, Object?>{
                      'played_at': '2027-01-01T12:00:00Z',
                      'track': <String, Object?>{
                        'id': 'rec_1',
                        'name': 'Recent One',
                        'type': 'track',
                        'uri': 'spotify:track:rec_1',
                      },
                    },
                  ],
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode(<String, Object?>{
                'href': 'https://api.spotify.com/v1/me/player/recently-played',
                'limit': 1,
                'next': null,
                'items': <Map<String, Object?>>[
                  <String, Object?>{
                    'played_at': '2027-01-01T11:00:00Z',
                    'track': <String, Object?>{
                      'id': 'rec_2',
                      'name': 'Recent Two',
                      'type': 'track',
                      'uri': 'spotify:track:rec_2',
                    },
                  },
                ],
              }),
              200,
            );
          }
          if (request.url.path == '/v1/me/tracks') {
            return http.Response(
              jsonEncode(<String, Object?>{
                'href': 'https://api.spotify.com/v1/me/tracks',
                'limit': 10,
                'next': null,
                'offset': 0,
                'previous': null,
                'total': 1,
                'items': <Map<String, Object?>>[
                  <String, Object?>{
                    'added_at': '2026-12-01T00:00:00Z',
                    'track': <String, Object?>{
                      'id': 'sav_1',
                      'name': 'Saved One',
                      'type': 'track',
                      'uri': 'spotify:track:sav_1',
                    },
                  },
                ],
              }),
              200,
            );
          }
          if (request.url.path == '/v1/me/library/contains') {
            containsQueries.add(request.url.queryParameters['uris'] ?? '');
            return http.Response('[true]', 200);
          }
          if (request.url.path == '/v1/me/library') {
            libraryMutations.add(
              '${request.method}:${request.url.queryParameters['uris']}',
            );
            return http.Response('', 204);
          }
          return http.Response('{}', 404);
        }),
      );
      final controller = WebApiController(api: api);
      addTearDown(() {
        controller.dispose();
        api.close();
      });

      await controller.fetchProfile();
      expect(controller.profile?.displayName, 'Tobi');

      await controller.fetchTopItems(
        type: GetUsersTopArtistsAndTracksType.tracks,
        timeRange: TopItemsTimeRange.mediumTerm,
        limit: 1,
      );
      await controller.loadMoreTopItems();
      await Future<void>.delayed(Duration.zero);
      expect(controller.topItems, hasLength(2));
      expect(controller.topItemsTimeRange, TopItemsTimeRange.mediumTerm);
      expect(controller.isUriSavedInLibrary('spotify:track:top_2'), isTrue);

      await controller.fetchRecentlyPlayed(limit: 1);
      expect(controller.hasMoreRecentlyPlayed, isTrue);
      await controller.loadMoreRecentlyPlayed();
      await Future<void>.delayed(Duration.zero);
      expect(controller.recentlyPlayed, hasLength(2));
      expect(controller.hasMoreRecentlyPlayed, isFalse);
      expect(controller.isUriSavedInLibrary('spotify:track:rec_2'), isTrue);

      await controller.fetchSavedTracks();
      expect(controller.savedTracks, hasLength(1));
      expect(controller.savedTracksTotal, 1);

      // Removing a saved track decrements savedTracksTotal from 1 -> 0
      final savedAfterRemove = await controller.toggleLibrarySaved(
        'spotify:track:sav_1',
      );
      expect(savedAfterRemove, isFalse);
      expect(controller.savedTracks, isEmpty);
      expect(controller.savedTracksTotal, 0);

      // Re-saving via PUT /v1/me/library
      final savedAfterAdd = await controller.toggleLibrarySaved(
        'spotify:track:sav_1',
      );
      expect(savedAfterAdd, isTrue);
      expect(libraryMutations, const <String>[
        'DELETE:spotify:track:sav_1',
        'PUT:spotify:track:sav_1',
      ]);
      expect(containsQueries, const <String>[
        'spotify:track:top_1',
        'spotify:track:top_2',
        'spotify:track:rec_1',
        'spotify:track:rec_2',
      ]);

      controller.clear();
      expect(controller.profile, isNull);
      expect(controller.topItems, isEmpty);
      expect(controller.recentlyPlayed, isEmpty);
      expect(controller.savedTracks, isEmpty);
      expect(controller.savedTracksTotal, isNull);
      expect(controller.isUriSavedInLibrary('spotify:track:sav_1'), isNull);
    });
  });
}
