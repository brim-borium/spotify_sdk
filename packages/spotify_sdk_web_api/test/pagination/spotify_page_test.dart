import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';
import 'package:test/test.dart';

class _FakeTokenProvider implements SpotifyAccessTokenProvider {
  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async =>
      'test_token';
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
  });
}
