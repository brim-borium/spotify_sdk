import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_web_api/business.dart' as business;
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';
import 'package:test/test.dart';

class _FakeTokenProvider implements SpotifyAccessTokenProvider {
  new([this._handler]);

  final Future<String> Function({required bool forceRefresh})? _handler;
  final List<bool> forceRefreshCalls = <bool>[];

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async {
    forceRefreshCalls.add(forceRefresh);
    final handler = _handler;
    if (handler != null) {
      return await handler(forceRefresh: forceRefresh);
    }
    return 'test_token';
  }
}

void main() {
  group('SpotifyPage', () {
    test(
      'parses direct paging payload, skips null items, and exposes metadata',
      () {
        final page = SpotifyPage<String>.fromJson(const <String, dynamic>{
          'href': 'https://api.spotify.com/v1/me/tracks?offset=2&limit=2',
          'limit': 2,
          'offset': 2,
          'total': 5,
          'next': 'https://api.spotify.com/v1/me/tracks?offset=4&limit=2',
          'previous': 'https://api.spotify.com/v1/me/tracks?offset=0&limit=2',
          'items': <dynamic>[
            <String, dynamic>{'id': 'track_3'},
            null,
            <String, dynamic>{'id': 'track_4'},
          ],
        }, itemFromJson: (json) => json['id'] as String);

        expect(page.items, const <String>['track_3', 'track_4']);
        expect(() => page.items.add('x'), throwsUnsupportedError);
        expect(page.limit, 2);
        expect(page.offset, 2);
        expect(page.total, 5);
        expect(
          page.href,
          Uri.parse('https://api.spotify.com/v1/me/tracks?offset=2&limit=2'),
        );
        expect(page.hasNext, isTrue);
        expect(page.hasPrevious, isTrue);
        expect(page.isNotEmpty, isTrue);
        expect(page.isEmpty, isFalse);
      },
    );

    test('parses enveloped paging payload and validates malformed inputs', () {
      final page = SpotifyPage<String>.fromJson(
        const <String, dynamic>{
          'tracks': <String, dynamic>{
            'limit': 1,
            'offset': 0,
            'total': 1,
            'items': <Map<String, dynamic>>[
              <String, dynamic>{'name': 'Track A'},
            ],
          },
        },
        envelopeKey: 'tracks',
        itemFromJson: (json) => json['name'] as String,
      );

      expect(page.items, const <String>['Track A']);
      expect(page.hasNext, isFalse);
      expect(page.hasPrevious, isFalse);

      expect(
        () => SpotifyPage<String>.fromJson(
          const <String, dynamic>{},
          envelopeKey: 'tracks',
          itemFromJson: (json) => json['name'] as String,
        ),
        throwsFormatException,
      );
      expect(
        () => SpotifyPage<String>.fromJson(
          const <String, dynamic>{
            'items': <dynamic>[null],
          },
          skipNullItems: false,
          itemFromJson: (json) => json['name'] as String,
        ),
        throwsFormatException,
      );
      expect(
        () => SpotifyPage<String>.fromJson(const <String, dynamic>{
          'items': 'not-a-list',
        }, itemFromJson: (json) => json['name'] as String),
        throwsFormatException,
      );
      expect(
        () => SpotifyPage<String>.fromJson(const <String, dynamic>{
          'items': <dynamic>[42],
        }, itemFromJson: (json) => json['name'] as String),
        throwsFormatException,
      );
    });

    test('fetches pages via next(), previous(), pages(), and all()', () async {
      final requestedUris = <Uri>[];
      final webClient = SpotifyWebApiHttpClient(
        tokenProvider: _FakeTokenProvider(),
        options: SpotifyWebApiClientOptions(
          inner: MockClient((request) async {
            requestedUris.add(request.url);
            final offset = int.parse(
              request.url.queryParameters['offset'] ?? '0',
            );
            if (offset == 0) {
              return http.Response(
                jsonEncode(const <String, dynamic>{
                  'href':
                      'https://api.spotify.com/v1/me/tracks?offset=0&limit=2',
                  'limit': 2,
                  'offset': 0,
                  'total': 5,
                  'next':
                      'https://api.spotify.com/v1/me/tracks?offset=2&limit=2',
                  'previous': null,
                  'items': <Map<String, dynamic>>[
                    <String, dynamic>{'id': '1'},
                    <String, dynamic>{'id': '2'},
                  ],
                }),
                200,
              );
            }
            if (offset == 2) {
              return http.Response(
                jsonEncode(const <String, dynamic>{
                  'href':
                      'https://api.spotify.com/v1/me/tracks?offset=2&limit=2',
                  'limit': 2,
                  'offset': 2,
                  'total': 5,
                  'next':
                      'https://api.spotify.com/v1/me/tracks?offset=4&limit=2',
                  'previous':
                      'https://api.spotify.com/v1/me/tracks?offset=0&limit=2',
                  'items': <Map<String, dynamic>>[
                    <String, dynamic>{'id': '3'},
                    <String, dynamic>{'id': '4'},
                  ],
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode(const <String, dynamic>{
                'href': 'https://api.spotify.com/v1/me/tracks?offset=4&limit=2',
                'limit': 2,
                'offset': 4,
                'total': 5,
                'next': null,
                'previous':
                    'https://api.spotify.com/v1/me/tracks?offset=2&limit=2',
                'items': <Map<String, dynamic>>[
                  <String, dynamic>{'id': '5'},
                ],
              }),
              200,
            );
          }),
        ),
      );

      final first = await SpotifyPage.fetch<String>(
        client: webClient,
        uri: Uri.parse('https://api.spotify.com/v1/me/tracks?offset=0&limit=2'),
        itemFromJson: (json) => json['id'] as String,
      );

      final allItems = await first.all().toList();
      expect(allItems, const <String>['1', '2', '3', '4', '5']);
      expect(requestedUris, hasLength(3));

      // Verify previous() navigation from page 2 back to page 1.
      final second = await first.next();
      expect(second, isNotNull);
      expect(second!.offset, 2);
      final backToFirst = await second.previous();
      expect(backToFirst, isNotNull);
      expect(backToFirst!.offset, 0);
      expect(await backToFirst.previous(), isNull);

      final third = await second.next();
      expect(third, isNotNull);
      expect(await third!.next(), isNull);
    });

    test('lazily stops fetching pages when consumer cancels all()', () async {
      var requests = 0;
      final client = MockClient((request) async {
        requests++;
        final offset = int.parse(request.url.queryParameters['offset'] ?? '0');
        return http.Response(
          jsonEncode(<String, dynamic>{
            'href': request.url.toString(),
            'limit': 2,
            'offset': offset,
            'total': 100,
            'next':
                'https://api.spotify.com/v1/me/tracks?offset=${offset + 2}&limit=2',
            'items': <Map<String, dynamic>>[
              <String, dynamic>{'id': '${offset + 1}'},
              <String, dynamic>{'id': '${offset + 2}'},
            ],
          }),
          200,
        );
      });

      final first = await SpotifyPage.fetch<String>(
        client: client,
        uri: Uri.parse('https://api.spotify.com/v1/me/tracks?offset=0&limit=2'),
        itemFromJson: (json) => json['id'] as String,
      );

      final subset = await first.all().take(3).toList();
      expect(subset, const <String>['1', '2', '3']);
      expect(requests, 2);
    });

    test('stops pagination if server repeats a next URI', () async {
      var fetches = 0;
      final sameUri = Uri.parse(
        'https://api.spotify.com/v1/me/tracks?offset=2',
      );
      final page = SpotifyPage<String>(
        items: const <String>['a'],
        limit: 1,
        offset: 0,
        total: 2,
        href: Uri.parse('https://api.spotify.com/v1/me/tracks?offset=0'),
        nextUri: sameUri,
        fetchPage: (uri) async {
          fetches++;
          return SpotifyPage<String>(
            items: const <String>['b'],
            limit: 1,
            offset: 1,
            total: 2,
            href: sameUri,
            nextUri: sameUri,
          );
        },
      );

      final items = await page.all().toList();
      expect(items, const <String>['a', 'b']);
      expect(fetches, 1);
    });

    test('throws StateError when navigating without a fetcher', () async {
      final page = SpotifyPage<String>(
        items: const <String>['a'],
        limit: 1,
        offset: 1,
        total: 3,
        nextUri: Uri.parse('https://api.spotify.com/v1/me/tracks?offset=2'),
        previousUri: Uri.parse('https://api.spotify.com/v1/me/tracks?offset=0'),
      );

      await expectLater(page.next(), throwsStateError);
      await expectLater(page.previous(), throwsStateError);
    });

    test('maps HTTP error responses to SpotifyException on fetch()', () async {
      final rawClient = MockClient(
        (_) async => http.Response(
          jsonEncode(const <String, dynamic>{
            'error': <String, dynamic>{
              'status': 429,
              'message': 'Quota exceeded',
              'reason': 'QUOTA_EXCEEDED',
            },
          }),
          429,
        ),
      );

      await expectLater(
        SpotifyPage.fetch<String>(
          client: rawClient,
          uri: Uri.https('api.spotify.com', '/v1/me/tracks'),
          itemFromJson: (json) => json['id'] as String,
        ),
        throwsA(isA<SpotifyQuotaExceededException>()),
      );
    });
  });

  group('SpotifyCursorPage & SpotifyCursors', () {
    test('SpotifyCursors supports JSON roundtrip and toString', () {
      final cursors = SpotifyCursors.fromJson(const <String, dynamic>{
        'after': '1700000001000',
        'before': '1700000000000',
      });

      expect(cursors.after, '1700000001000');
      expect(cursors.before, '1700000000000');
      expect(cursors.toJson(), const <String, dynamic>{
        'after': '1700000001000',
        'before': '1700000000000',
      });
      expect(cursors.toString(), contains('1700000001000'));
    });

    test('fetches enveloped cursor pages with next() and all()', () async {
      final client = SpotifyWebApiHttpClient(
        tokenProvider: _FakeTokenProvider(),
        options: SpotifyWebApiClientOptions(
          inner: MockClient((request) async {
            final after = request.url.queryParameters['after'];
            if (after == null) {
              return http.Response(
                jsonEncode(const <String, dynamic>{
                  'artists': <String, dynamic>{
                    'href': 'https://api.spotify.com/v1/me/following?type=artist&limit=2',
                    'limit': 2,
                    'total': 3,
                    'next': 'https://api.spotify.com/v1/me/following?type=artist&after=art_2&limit=2',
                    'cursors': <String, dynamic>{'after': 'art_2'},
                    'items': <Map<String, dynamic>>[
                      <String, dynamic>{'id': 'art_1'},
                      <String, dynamic>{'id': 'art_2'},
                    ],
                  },
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode(const <String, dynamic>{
                'artists': <String, dynamic>{
                  'href': 'https://api.spotify.com/v1/me/following?type=artist&after=art_2&limit=2',
                  'limit': 2,
                  'total': 3,
                  'next': null,
                  'cursors': <String, dynamic>{'after': null},
                  'items': <Map<String, dynamic>>[
                    <String, dynamic>{'id': 'art_3'},
                  ],
                },
              }),
              200,
            );
          }),
        ),
      );

      final first = await SpotifyCursorPage.fetch<String>(
        client: client,
        uri: Uri.parse(
          'https://api.spotify.com/v1/me/following?type=artist&limit=2',
        ),
        envelopeKey: 'artists',
        itemFromJson: (json) => json['id'] as String,
      );

      expect(first.total, 3);
      expect(first.limit, 2);
      expect(first.cursors?.after, 'art_2');
      expect(first.cursors?.before, isNull);
      expect(first.hasNext, isTrue);
      expect(first.isNotEmpty, isTrue);
      expect(first.isEmpty, isFalse);

      final allArtists = await first.all().toList();
      expect(allArtists, const <String>['art_1', 'art_2', 'art_3']);

      final second = await first.next();
      expect(second, isNotNull);
      expect(second!.items, const <String>['art_3']);
      expect(await second.next(), isNull);
    });

    test(
      'handles cursor page without total and throws StateError without fetcher',
      () async {
        final page = SpotifyCursorPage<String>.fromJson(const <String, dynamic>{
          'limit': 1,
          'next':
              'https://api.spotify.com/v1/me/player/recently-played?before=1',
          'cursors': <String, dynamic>{'before': '1'},
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'id': 'recent_1'},
          ],
        }, itemFromJson: (json) => json['id'] as String);

        expect(page.total, isNull);
        expect(page.cursors?.before, '1');
        expect(page.cursors?.after, isNull);
        await expectLater(page.next(), throwsStateError);
      },
    );

    test('guards against repeated next URI in cursor pagination', () async {
      var fetches = 0;
      final repeatedUri = Uri.parse(
        'https://api.spotify.com/v1/me/player/recently-played?before=1',
      );
      final page = SpotifyCursorPage<String>(
        items: const <String>['r1'],
        limit: 1,
        nextUri: repeatedUri,
        fetchPage: (uri) async {
          fetches++;
          return SpotifyCursorPage<String>(
            items: const <String>['r2'],
            limit: 1,
            nextUri: repeatedUri,
          );
        },
      );

      final items = await page.all().toList();
      expect(items, const <String>['r1', 'r2']);
      expect(fetches, 1);
    });

    test('plain http.Client fetch infers SpotifyErrorDomain consistently with '
        'SpotifyWebApiHttpClient', () async {
      final rawClient = MockClient(
        (_) async => http.Response(
          '{"error":{"status":404,"message":"Not found"}}',
          404,
        ),
      );

      await expectLater(
        SpotifyCursorPage.fetch<String>(
          client: rawClient,
          uri: Uri.https('api.spotify.com', '/v1/me/player/recently-played'),
          itemFromJson: (json) => json['id'] as String,
        ),
        throwsA(isA<SpotifyPlaybackException>()),
      );
      await expectLater(
        SpotifyPage.fetch<String>(
          client: rawClient,
          uri: Uri.https('api.spotify.com', '/v1/me/library'),
          itemFromJson: (json) => json['id'] as String,
        ),
        throwsA(isA<SpotifyLibraryException>()),
      );
    });
  });

  group('Typed generated paging models over SpotifyWebApiHttpClient', () {
    test(
      'paginates PagingSavedTrackObject via SpotifyPersonalWebApi with '
      'next(), previous(), lazy take(), skipNullItems, and 401/429 recovery',
      () async {
        final provider = _FakeTokenProvider(
          ({required forceRefresh}) async =>
              forceRefresh ? 'fresh_tok' : 'stale_tok',
        );
        final delays = <Duration>[];
        var page2Attempts = 0;
        var totalHttpCalls = 0;

        final api = SpotifyPersonalWebApi(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(
            delay: (d) async => delays.add(d),
            inner: MockClient((request) async {
              totalHttpCalls++;
              expect(request.url.path, '/v1/me/tracks');
              final offset = int.parse(
                request.url.queryParameters['offset'] ?? '0',
              );

              if (offset == 0) {
                return http.Response(
                  jsonEncode(<String, dynamic>{
                    'href':
                        'https://api.spotify.com/v1/me/tracks?offset=0&limit=2',
                    'limit': 2,
                    'offset': 0,
                    'total': 5,
                    'next':
                        'https://api.spotify.com/v1/me/tracks?offset=2&limit=2',
                    'previous': null,
                    'items': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'added_at': '2026-01-01T00:00:00Z',
                        'track': <String, dynamic>{
                          'id': 't1',
                          'name': 'Track 1',
                        },
                      },
                      <String, dynamic>{
                        'added_at': '2026-01-02T00:00:00Z',
                        'track': <String, dynamic>{
                          'id': 't2',
                          'name': 'Track 2',
                        },
                      },
                    ],
                  }),
                  200,
                );
              }

              if (offset == 2) {
                page2Attempts++;
                if (page2Attempts == 1) {
                  return http.Response(
                    '{"error":{"status":401,"message":"Token expired"}}',
                    401,
                  );
                }
                if (page2Attempts == 2) {
                  expect(request.headers['Authorization'], 'Bearer fresh_tok');
                  return http.Response(
                    '{"error":{"status":429,"message":"Rate limited"}}',
                    429,
                    headers: const <String, String>{'Retry-After': '1'},
                  );
                }
                return http.Response(
                  jsonEncode(<String, dynamic>{
                    'href':
                        'https://api.spotify.com/v1/me/tracks?offset=2&limit=2',
                    'limit': 2,
                    'offset': 2,
                    'total': 5,
                    'next':
                        'https://api.spotify.com/v1/me/tracks?offset=4&limit=2',
                    'previous':
                        'https://api.spotify.com/v1/me/tracks?offset=0&limit=2',
                    'items': <dynamic>[
                      <String, dynamic>{
                        'added_at': '2026-01-03T00:00:00Z',
                        'track': <String, dynamic>{
                          'id': 't3',
                          'name': 'Track 3',
                        },
                      },
                      null,
                      <String, dynamic>{
                        'added_at': '2026-01-04T00:00:00Z',
                        'track': <String, dynamic>{
                          'id': 't4',
                          'name': 'Track 4',
                        },
                      },
                    ],
                  }),
                  200,
                );
              }

              return http.Response(
                jsonEncode(<String, dynamic>{
                  'href':
                      'https://api.spotify.com/v1/me/tracks?offset=4&limit=2',
                  'limit': 2,
                  'offset': 4,
                  'total': 5,
                  'next': null,
                  'previous':
                      'https://api.spotify.com/v1/me/tracks?offset=2&limit=2',
                  'items': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'added_at': '2026-01-05T00:00:00Z',
                      'track': <String, dynamic>{'id': 't5', 'name': 'Track 5'},
                    },
                  ],
                }),
                200,
              );
            }),
          ),
        );

        final firstDto = await api.tracks.getUsersSavedTracks(limit: 2);
        final firstPage = api.paginate(firstDto);

        // Lazy cancellation: taking 3 items fetches page 1 + page 2 (including
        // 401 refresh + 429 retry), and never fetches page 3.
        final firstThree = await firstPage.all().take(3).toList();
        expect(
          firstThree.map((item) => item.track?.id).toList(),
          const <String>['t1', 't2', 't3'],
        );
        expect(provider.forceRefreshCalls, const <bool>[false, false, true]);
        expect(delays, const <Duration>[Duration(seconds: 1)]);
        // 1 initial + 3 attempts for page 2 (401, 429, 200) = 4 total; page 3
        // was never fetched.
        expect(totalHttpCalls, 4);

        // Verify next() -> previous() navigation and skipNullItems: true.
        final secondPage = await firstPage.next();
        expect(secondPage, isNotNull);
        expect(
          secondPage!.items.map((item) => item.track?.id).toList(),
          const <String>['t3', 't4'],
        );
        final backToFirst = await secondPage.previous();
        expect(backToFirst?.offset, 0);
        expect(
          backToFirst?.items.map((item) => item.track?.id).toList(),
          const <String>['t1', 't2'],
        );

        // Verify full traversal through page 3.
        final allIds = await firstPage
            .all()
            .map((item) => item.track?.id)
            .toList();
        expect(allIds, const <String>['t1', 't2', 't3', 't4', 't5']);

        // Verify skipNullItems: false rejects null entries on subsequent pages.
        final strictPage = api.paginate(firstDto, skipNullItems: false);
        await expectLater(strictPage.next(), throwsFormatException);

        api.close();
      },
    );

    test(
      'paginates PagingPlaylistTrackObject via SpotifyPersonalWebApi',
      () async {
        final api = SpotifyPersonalWebApi(
          tokenProvider: _FakeTokenProvider(),
          options: SpotifyWebApiClientOptions(
            inner: MockClient((request) async {
              expect(request.url.path, '/v1/playlists/pl_1/items');
              final offset = int.parse(
                request.url.queryParameters['offset'] ?? '0',
              );
              if (offset == 0) {
                return http.Response(
                  jsonEncode(<String, dynamic>{
                    'href': 'https://api.spotify.com/v1/playlists/pl_1/items?offset=0&limit=1',
                    'limit': 1,
                    'offset': 0,
                    'total': 2,
                    'next': 'https://api.spotify.com/v1/playlists/pl_1/items?offset=1&limit=1',
                    'previous': null,
                    'items': <Map<String, dynamic>>[
                      <String, dynamic>{'is_local': false},
                    ],
                  }),
                  200,
                );
              }
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'href': 'https://api.spotify.com/v1/playlists/pl_1/items?offset=1&limit=1',
                  'limit': 1,
                  'offset': 1,
                  'total': 2,
                  'next': null,
                  'previous': 'https://api.spotify.com/v1/playlists/pl_1/items?offset=0&limit=1',
                  'items': <Map<String, dynamic>>[
                    <String, dynamic>{'is_local': true},
                  ],
                }),
                200,
              );
            }),
          ),
        );

        final first = await api.playlists.getPlaylistsItems(
          playlistId: 'pl_1',
          limit: 1,
        );
        final items = await api.paginate(first).all().toList();
        expect(items, hasLength(2));
        expect(items[0]?.isLocal, isFalse);
        expect(items[1]?.isLocal, isTrue);

        api.close();
      },
    );

    test('paginates CursorPagingPlayHistoryObject via api.paginateCursor and '
        'modular .paginate(client) with transport domain errors', () async {
      var requests = 0;
      final api = SpotifyPersonalWebApi(
        tokenProvider: _FakeTokenProvider(),
        options: SpotifyWebApiClientOptions(
          inner: MockClient((request) async {
            requests++;
            expect(request.url.path, '/v1/me/player/recently-played');
            final before = request.url.queryParameters['before'];
            if (before == null) {
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'href': 'https://api.spotify.com/v1/me/player/recently-played?limit=2',
                  'limit': 2,
                  'next': 'https://api.spotify.com/v1/me/player/recently-played?before=1000&limit=2',
                  'cursors': <String, dynamic>{
                    'before': '1000',
                    'after': '2000',
                  },
                  'items': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'track': <String, dynamic>{'id': 'r1', 'name': 'One'},
                    },
                    <String, dynamic>{
                      'track': <String, dynamic>{'id': 'r2', 'name': 'Two'},
                    },
                  ],
                }),
                200,
              );
            }
            if (before == '1000') {
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'href': 'https://api.spotify.com/v1/me/player/recently-played?before=1000&limit=2',
                  'limit': 2,
                  'next': 'https://api.spotify.com/v1/me/player/recently-played?before=500&limit=2',
                  'cursors': <String, dynamic>{'before': '500'},
                  'items': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'track': <String, dynamic>{'id': 'r3', 'name': 'Three'},
                    },
                    <String, dynamic>{
                      'track': <String, dynamic>{'id': 'r4', 'name': 'Four'},
                    },
                  ],
                }),
                200,
              );
            }
            return http.Response(
              '{"error":{"status":404,"message":"History expired"}}',
              404,
            );
          }),
        ),
      );

      final firstDto = await api.player.getRecentlyPlayed(limit: 2);
      final page = api.paginateCursor(firstDto);
      expect(page.cursors?.before, '1000');
      expect(page.cursors?.after, '2000');

      // Lazy take(3) fetches only page 1 and page 2 without hitting page 3.
      final subset = await page.all().take(3).toList();
      expect(subset.map((entry) => entry.track?.id).toList(), const <String>[
        'r1',
        'r2',
        'r3',
      ]);
      expect(requests, 2);

      // Modular extension `.paginate(httpClient)` works identically, and a
      // mid-pagination 404 on `/me/player/recently-played` surfaces
      // `SpotifyPlaybackException` via SpotifyWebApiHttpClient.
      final second = await firstDto.paginate(api.httpClient).next();
      expect(second?.cursors?.before, '500');
      await expectLater(
        second!.next(),
        throwsA(isA<SpotifyPlaybackException>()),
      );

      api.close();
    });

    test('auto-unwraps enveloped CursorPagingSimplifiedArtistObject from '
        'api.users.getFollowed()', () async {
      final api = SpotifyPersonalWebApi(
        tokenProvider: _FakeTokenProvider(),
        options: SpotifyWebApiClientOptions(
          inner: MockClient((request) async {
            expect(request.url.path, '/v1/me/following');
            final after = request.url.queryParameters['after'];
            if (after == null) {
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'artists': <String, dynamic>{
                    'href': 'https://api.spotify.com/v1/me/following?type=artist&limit=2',
                    'limit': 2,
                    'total': 3,
                    'next': 'https://api.spotify.com/v1/me/following?type=artist&after=a2&limit=2',
                    'cursors': <String, dynamic>{'after': 'a2'},
                    'items': <Map<String, dynamic>>[
                      <String, dynamic>{'id': 'a1', 'name': 'Artist 1'},
                      <String, dynamic>{'id': 'a2', 'name': 'Artist 2'},
                    ],
                  },
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode(<String, dynamic>{
                'artists': <String, dynamic>{
                  'href': 'https://api.spotify.com/v1/me/following?type=artist&after=a2&limit=2',
                  'limit': 2,
                  'total': 3,
                  'next': null,
                  'cursors': <String, dynamic>{'after': null},
                  'items': <Map<String, dynamic>>[
                    <String, dynamic>{'id': 'a3', 'name': 'Artist 3'},
                  ],
                },
              }),
              200,
            );
          }),
        ),
      );

      final followed = await api.users.getFollowed(
        type: GetFollowedType.artist,
        limit: 2,
      );
      final artists = await api
          .paginateCursor(followed.artists)
          .all()
          .map((artist) => artist.id)
          .toList();
      expect(artists, const <String>['a1', 'a2', 'a3']);

      api.close();
    });

    test(
      'auto-unwraps enveloped SearchResponse200 and flags ambiguous multi-key '
      'envelopes unless envelopeKey is specified',
      () async {
        final api = SpotifyPersonalWebApi(
          tokenProvider: _FakeTokenProvider(),
          options: SpotifyWebApiClientOptions(
            inner: MockClient((request) async {
              final offset = int.parse(
                request.url.queryParameters['offset'] ?? '0',
              );
              if (offset == 0) {
                return http.Response(
                  jsonEncode(<String, dynamic>{
                    'tracks': <String, dynamic>{
                      'href': 'https://api.spotify.com/v1/search?q=rock&type=track&offset=0&limit=1',
                      'limit': 1,
                      'offset': 0,
                      'total': 2,
                      'next': 'https://api.spotify.com/v1/search?q=rock&type=track&offset=1&limit=1',
                      'previous': null,
                      'items': <Map<String, dynamic>>[
                        <String, dynamic>{'id': 'st1', 'name': 'Song 1'},
                      ],
                    },
                  }),
                  200,
                );
              }
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'tracks': <String, dynamic>{
                    'href': 'https://api.spotify.com/v1/search?q=rock&type=track&offset=1&limit=1',
                    'limit': 1,
                    'offset': 1,
                    'total': 2,
                    'next': null,
                    'previous': null,
                    'items': <Map<String, dynamic>>[
                      <String, dynamic>{'id': 'st2', 'name': 'Song 2'},
                    ],
                  },
                  'artists': <String, dynamic>{
                    'href': 'https://api.spotify.com/v1/search?q=rock&type=artist&offset=1&limit=1',
                    'limit': 1,
                    'offset': 1,
                    'total': 1,
                    'next': null,
                    'previous': null,
                    'items': <Map<String, dynamic>>[],
                  },
                }),
                200,
              );
            }),
          ),
        );

        final search = await api.search.search(
          q: 'rock',
          type: const <SearchTypeItem>[SearchTypeItem.track],
          limit: 1,
        );

        // Multi-key envelope without explicit envelopeKey fails cleanly.
        await expectLater(
          api.paginate(search.tracks!).next(),
          throwsFormatException,
        );

        // Explicit envelopeKey disambiguates cleanly.
        final tracks = await api
            .paginate(search.tracks!, envelopeKey: 'tracks')
            .all()
            .map((t) => t.id)
            .toList();
        expect(tracks, const <String>['st1', 'st2']);

        api.close();
      },
    );

    test('paginates enveloped Business GetCategoriesResponse200Categories via '
        'SpotifyBusinessWebApi', () async {
      final api = business.SpotifyBusinessWebApi(
        tokenProvider: _FakeTokenProvider(),
        options: SpotifyWebApiClientOptions(
          inner: MockClient((request) async {
            expect(request.url.path, '/v1/browse/categories');
            final offset = int.parse(
              request.url.queryParameters['offset'] ?? '0',
            );
            if (offset == 0) {
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'categories': <String, dynamic>{
                    'href': 'https://api.spotify.com/v1/browse/categories?offset=0&limit=1',
                    'limit': 1,
                    'offset': 0,
                    'total': 2,
                    'next': 'https://api.spotify.com/v1/browse/categories?offset=1&limit=1',
                    'previous': null,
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
            return http.Response(
              jsonEncode(<String, dynamic>{
                'categories': <String, dynamic>{
                  'href': 'https://api.spotify.com/v1/browse/categories?offset=1&limit=1',
                  'limit': 1,
                  'offset': 1,
                  'total': 2,
                  'next': null,
                  'previous': 'https://api.spotify.com/v1/browse/categories?offset=0&limit=1',
                  'items': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'href':
                          'https://api.spotify.com/v1/browse/categories/rock',
                      'icons': <Map<String, dynamic>>[],
                      'id': 'rock',
                      'name': 'Rock',
                    },
                  ],
                },
              }),
              200,
            );
          }),
        ),
      );

      final first = await api.categories.getCategories(limit: 1);
      final categoryIds = await first.categories
          .paginate(api.httpClient)
          .all()
          .map((category) => category.id)
          .toList();
      expect(categoryIds, const <String>['pop', 'rock']);

      api.close();
    });

    test('handles double numeric paging fields, non-object JSON responses, and '
        'SpotifyWebApiHttpClient with throwOnError: false', () async {
      final page = SpotifyPage<String>.fromJson(const <String, dynamic>{
        'limit': 2.0,
        'offset': 0.0,
        'total': 1.0,
        'items': <Map<String, dynamic>>[
          <String, dynamic>{'id': 'one'},
        ],
      }, itemFromJson: (json) => json['id'] as String);
      expect(page.limit, 2);
      expect(page.offset, 0);
      expect(page.total, 1);

      final nonObjectClient = MockClient(
        (_) async => http.Response('["not-an-object"]', 200),
      );
      await expectLater(
        SpotifyPage.fetch<String>(
          client: nonObjectClient,
          uri: Uri.https('api.spotify.com', '/v1/me/tracks'),
          itemFromJson: (json) => json['id'] as String,
        ),
        throwsFormatException,
      );

      final rawModeTransport = SpotifyWebApiHttpClient(
        tokenProvider: _FakeTokenProvider(),
        options: SpotifyWebApiClientOptions(
          throwOnError: false,
          defaultErrorDomain: SpotifyErrorDomain.image,
          inner: MockClient(
            (_) async => http.Response(
              '{"error":{"status":404,"message":"Missing"}}',
              404,
            ),
          ),
        ),
      );
      await expectLater(
        SpotifyPage.fetch<String>(
          client: rawModeTransport,
          uri: Uri.https('api.spotify.com', '/v1/custom/page'),
          itemFromJson: (json) => json['id'] as String,
        ),
        throwsA(isA<SpotifyImageException>()),
      );
    });
  });
}
