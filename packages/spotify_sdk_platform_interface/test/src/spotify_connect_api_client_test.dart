import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

class _FixedTokenProvider implements SpotifyAccessTokenProvider {
  new(this.token);

  final String token;
  int callCount = 0;

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async {
    callCount++;
    return token;
  }
}

class _RefreshingTokenProvider implements SpotifyAccessTokenProvider {
  new({required this.onRefresh});

  final String Function() onRefresh;
  String _token = 'initial_token';

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async {
    if (forceRefresh) {
      _token = onRefresh();
    }
    return _token;
  }
}

void main() {
  group('New domain models JSON serialization', () {
    test('SpotifyDevice roundtrips JSON with snake_case keys', () {
      final json = <String, dynamic>{
        'id': 'device_123',
        'is_active': true,
        'is_private_session': false,
        'is_restricted': false,
        'name': 'Living Room Speaker',
        'type': 'Speaker',
        'volume_percent': 65,
        'supports_volume': true,
      };
      final device = SpotifyDevice.fromJson(json);
      expect(device.id, equals('device_123'));
      expect(device.isActive, isTrue);
      expect(device.isPrivateSession, isFalse);
      expect(device.isRestricted, isFalse);
      expect(device.name, equals('Living Room Speaker'));
      expect(device.type, equals('Speaker'));
      expect(device.volumePercent, equals(65));
      expect(device.supportsVolume, isTrue);
      expect(device.toJson(), equals(json));
    });

    test('ContentItem roundtrips JSON with snake_case keys', () {
      const item = ContentItem(
        id: 'item_1',
        uri: 'spotify:playlist:abc',
        imageUri: ImageUri('spotify:image:xyz'),
        title: 'Daily Mix 1',
        subtitle: 'Made for you',
        playable: true,
        hasChildren: true,
        contentDescription: 'Personalized playlist',
        isAvailableOffline: true,
      );
      final encoded =
          jsonDecode(jsonEncode(item.toJson())) as Map<String, dynamic>;
      final decoded = ContentItem.fromJson(encoded);
      expect(decoded.id, equals('item_1'));
      expect(decoded.uri, equals('spotify:playlist:abc'));
      expect(decoded.imageUri.raw, equals('spotify:image:xyz'));
      expect(decoded.title, equals('Daily Mix 1'));
      expect(decoded.subtitle, equals('Made for you'));
      expect(decoded.playable, isTrue);
      expect(decoded.hasChildren, isTrue);
      expect(decoded.contentDescription, equals('Personalized playlist'));
      expect(decoded.isAvailableOffline, isTrue);
    });

    test('PlaybackQueue roundtrips JSON with defaults', () {
      final empty = PlaybackQueue.fromJson(const <String, dynamic>{});
      expect(empty.currentlyPlaying, isNull);
      expect(empty.queue, isEmpty);

      final track = Track(
        Album('Album', 'spotify:album:1'),
        Artist('Artist', 'spotify:artist:1'),
        [Artist('Artist', 'spotify:artist:1')],
        180000,
        const ImageUri('https://i.scdn.co/image/1'),
        'Song',
        'spotify:track:1',
        null,
        isEpisode: false,
        isPodcast: false,
      );
      final queue = PlaybackQueue(currentlyPlaying: track, queue: [track]);
      final encoded =
          jsonDecode(jsonEncode(queue.toJson())) as Map<String, dynamic>;
      final decoded = PlaybackQueue.fromJson(encoded);
      expect(decoded.currentlyPlaying?.uri, equals('spotify:track:1'));
      expect(decoded.queue, hasLength(1));
      expect(decoded.queue.single.name, equals('Song'));
    });

    test('PlaybackQueue.fromJson parses Spotify Web API queue payloads', () {
      final decoded = PlaybackQueue.fromJson(const {
        'currently_playing': {
          'type': 'track',
          'name': 'Web API Track',
          'uri': 'spotify:track:web1',
          'duration_ms': 195000,
          'album': {
            'name': 'Web Album',
            'uri': 'spotify:album:web1',
            'images': [
              {'url': 'https://i.scdn.co/image/web1'},
            ],
          },
          'artists': [
            {'name': 'Primary Artist', 'uri': 'spotify:artist:web1'},
          ],
        },
        'queue': [
          {
            'type': 'episode',
            'name': 'Web Episode',
            'uri': 'spotify:episode:web2',
            'duration_ms': 900000,
            'images': [
              {'url': 'https://i.scdn.co/image/web2'},
            ],
            'show': {
              'name': 'Show Name',
              'uri': 'spotify:show:web2',
              'publisher': 'Show Publisher',
            },
          },
        ],
      });
      expect(decoded.currentlyPlaying?.name, equals('Web API Track'));
      expect(decoded.currentlyPlaying?.artist.name, equals('Primary Artist'));
      expect(
        decoded.currentlyPlaying?.imageUri.raw,
        equals('https://i.scdn.co/image/web1'),
      );
      expect(decoded.queue, hasLength(1));
      expect(decoded.queue.single.isEpisode, isTrue);
      expect(decoded.queue.single.album.name, equals('Show Name'));
      expect(decoded.queue.single.artist.name, equals('Show Publisher'));
    });
  });

  group('SpotifyConnectApiClient', () {
    late _FixedTokenProvider tokenProvider;

    setUp(() {
      tokenProvider = _FixedTokenProvider('pkce_bearer_token');
    });

    test('getAvailableDevices parses devices and sends bearer auth', () async {
      late http.Request captured;
      final client = SpotifyConnectApiClient(
        tokenProvider: tokenProvider,
        httpClient: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'devices': [
                {
                  'id': 'dev_1',
                  'is_active': true,
                  'is_private_session': false,
                  'is_restricted': false,
                  'name': 'MacBook Pro',
                  'type': 'Computer',
                  'volume_percent': 80,
                  'supports_volume': true,
                },
                {
                  'id': null,
                  'is_active': false,
                  'name': 'Car',
                  'type': 'Automobile',
                  'volume_percent': null,
                },
              ],
            }),
            200,
          );
        }),
      );

      final devices = await client.getAvailableDevices();
      expect(captured.method, equals('GET'));
      expect(captured.url.path, equals('/v1/me/player/devices'));
      expect(
        captured.headers['Authorization'],
        equals('Bearer pkce_bearer_token'),
      );
      expect(devices, hasLength(2));
      expect(devices.first.id, equals('dev_1'));
      expect(devices.first.isActive, isTrue);
      expect(devices.first.volumePercent, equals(80));
      expect(devices.last.id, isNull);
      expect(devices.last.volumePercent, isNull);
    });

    test('getAvailableDevices returns empty list on 204', () async {
      final client = SpotifyConnectApiClient(
        tokenProvider: tokenProvider,
        httpClient: MockClient((_) async => http.Response('', 204)),
      );

      expect(await client.getAvailableDevices(), isEmpty);
    });

    test('transferPlayback sends PUT /v1/me/player with play flag', () async {
      late http.Request captured;
      final client = SpotifyConnectApiClient(
        tokenProvider: tokenProvider,
        httpClient: MockClient((request) async {
          captured = request;
          return http.Response('', 204);
        }),
      );

      await client.transferPlayback('dev_target', play: true);
      expect(captured.method, equals('PUT'));
      expect(captured.url.path, equals('/v1/me/player'));
      expect(
        jsonDecode(captured.body),
        equals({
          'device_ids': ['dev_target'],
          'play': true,
        }),
      );
    });

    test('transferPlayback rejects blank deviceId', () async {
      final client = SpotifyConnectApiClient(
        tokenProvider: tokenProvider,
        httpClient: MockClient((_) async => http.Response('', 204)),
      );

      await expectLater(
        () => client.transferPlayback('   '),
        throwsA(isA<SpotifyConnectionException>()),
      );
    });

    test('getVolume returns active device volume or null', () async {
      final activeClient = SpotifyConnectApiClient(
        tokenProvider: tokenProvider,
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'devices': [
                {
                  'id': 'd1',
                  'is_active': false,
                  'name': 'Idle',
                  'type': 'Speaker',
                  'volume_percent': 20,
                },
                {
                  'id': 'd2',
                  'is_active': true,
                  'name': 'Active',
                  'type': 'Computer',
                  'volume_percent': 75,
                },
              ],
            }),
            200,
          ),
        ),
      );
      expect(await activeClient.getVolume(), closeTo(0.75, 0.0001));

      final noVolumeClient = SpotifyConnectApiClient(
        tokenProvider: tokenProvider,
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'devices': [
                {
                  'id': 'd3',
                  'is_active': true,
                  'name': 'iPhone',
                  'type': 'Smartphone',
                  'volume_percent': null,
                },
              ],
            }),
            200,
          ),
        ),
      );
      expect(await noVolumeClient.getVolume(), isNull);
    });

    test(
      'setVolume sends PUT /v1/me/player/volume and validates bounds',
      () async {
        late http.Request captured;
        final client = SpotifyConnectApiClient(
          tokenProvider: tokenProvider,
          httpClient: MockClient((request) async {
            captured = request;
            return http.Response('', 204);
          }),
        );

        await client.setVolume(0.64, deviceId: 'dev_42');
        expect(captured.method, equals('PUT'));
        expect(captured.url.path, equals('/v1/me/player/volume'));
        expect(captured.url.queryParameters['volume_percent'], equals('64'));
        expect(captured.url.queryParameters['device_id'], equals('dev_42'));

        for (final invalid in [-0.01, 1.01, double.nan, double.infinity]) {
          await expectLater(
            () => client.setVolume(invalid),
            throwsA(isA<SpotifyPlaybackException>()),
          );
        }
      },
    );

    test('getQueue parses TrackObject and EpisodeObject payloads', () async {
      final client = SpotifyConnectApiClient(
        tokenProvider: tokenProvider,
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'currently_playing': {
                'type': 'track',
                'name': 'Current Song',
                'uri': 'spotify:track:cur',
                'duration_ms': 210000,
                'album': {
                  'album_type': 'album',
                  'total_tracks': 10,
                  'external_urls': {
                    'spotify': 'https://open.spotify.com/album/cur',
                  },
                  'href': 'https://api.spotify.com/v1/albums/cur',
                  'id': 'cur',
                  'name': 'Current Album',
                  'release_date': '2026-01-01',
                  'release_date_precision': 'day',
                  'type': 'album',
                  'uri': 'spotify:album:cur',
                  'artists': [
                    {'name': 'Artist A', 'uri': 'spotify:artist:a'},
                  ],
                  'images': [
                    {
                      'url': 'https://i.scdn.co/image/cur',
                      'height': 640,
                      'width': 640,
                    },
                  ],
                },
                'artists': [
                  {'name': 'Artist A', 'uri': 'spotify:artist:a'},
                  {'name': 'Artist B', 'uri': 'spotify:artist:b'},
                ],
                'linked_from': {'uri': 'spotify:track:orig'},
              },
              'queue': [
                {
                  'type': 'episode',
                  'id': 'ep1',
                  'name': 'Episode 1',
                  'uri': 'spotify:episode:ep1',
                  'href': 'https://api.spotify.com/v1/episodes/ep1',
                  'description': 'Episode description',
                  'html_description': '<p>Episode description</p>',
                  'duration_ms': 1800000,
                  'explicit': false,
                  'external_urls': {
                    'spotify': 'https://open.spotify.com/episode/ep1',
                  },
                  'is_externally_hosted': false,
                  'is_playable': true,
                  'languages': ['en'],
                  'release_date': '2026-01-01',
                  'release_date_precision': 'day',
                  'images': [
                    {
                      'url': 'https://i.scdn.co/image/ep1',
                      'height': 640,
                      'width': 640,
                    },
                  ],
                  'show': {
                    'id': 'pod1',
                    'type': 'show',
                    'name': 'Tech Podcast',
                    'uri': 'spotify:show:pod1',
                    'href': 'https://api.spotify.com/v1/shows/pod1',
                    'description': 'Show description',
                    'html_description': '<p>Show description</p>',
                    'explicit': false,
                    'external_urls': {
                      'spotify': 'https://open.spotify.com/show/pod1',
                    },
                    'is_externally_hosted': false,
                    'languages': ['en'],
                    'media_type': 'audio',
                    'publisher': 'Podcast Studio',
                    'total_episodes': 10,
                    'copyrights': <Map<String, dynamic>>[],
                    'images': <Map<String, dynamic>>[],
                  },
                },
              ],
            }),
            200,
          ),
        ),
      );

      final result = await client.getQueue();
      expect(result.currentlyPlaying, isNotNull);
      expect(result.currentlyPlaying!.name, equals('Current Song'));
      expect(result.currentlyPlaying!.album.name, equals('Current Album'));
      expect(result.currentlyPlaying!.artists, hasLength(2));
      expect(
        result.currentlyPlaying!.imageUri.raw,
        equals('https://i.scdn.co/image/cur'),
      );
      expect(
        result.currentlyPlaying!.linkedFromUri,
        equals('spotify:track:orig'),
      );
      expect(result.currentlyPlaying!.isEpisode, isFalse);

      expect(result.queue, hasLength(1));
      final episode = result.queue.single;
      expect(episode.name, equals('Episode 1'));
      expect(episode.album.name, equals('Tech Podcast'));
      expect(episode.artist.name, equals('Podcast Studio'));
      expect(episode.isEpisode, isTrue);
      expect(episode.isPodcast, isTrue);
      expect(episode.imageUri.raw, equals('https://i.scdn.co/image/ep1'));
    });

    test('maps HTTP 403 PREMIUM_REQUIRED and 429 Retry-After', () async {
      final premiumClient = SpotifyConnectApiClient(
        tokenProvider: tokenProvider,
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error': {
                'status': 403,
                'message': 'Player command failed: Premium required',
                'reason': 'PREMIUM_REQUIRED',
              },
            }),
            403,
          ),
        ),
      );
      await expectLater(
        () => premiumClient.transferPlayback('dev_1'),
        throwsA(isA<SpotifyPremiumRequiredException>()),
      );

      final rateLimitClient = SpotifyConnectApiClient(
        tokenProvider: tokenProvider,
        retryDelay: (_) async {},
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error': {'status': 429, 'message': 'Too many requests'},
            }),
            429,
            headers: {'retry-after': '12'},
          ),
        ),
      );
      await expectLater(
        rateLimitClient.getQueue,
        throwsA(
          isA<SpotifyRateLimitException>().having(
            (e) => e.retryAfter,
            'retryAfter',
            const Duration(seconds: 12),
          ),
        ),
      );
    });

    test(
      'retries once on HTTP 401 refresh and backs off on transient 429',
      () async {
        var refreshCalls = 0;
        final provider = _RefreshingTokenProvider(
          onRefresh: () {
            refreshCalls++;
            return 'refreshed_token';
          },
        );
        final delays = <Duration>[];
        var attempts = 0;

        final client = SpotifyConnectApiClient(
          tokenProvider: provider,
          retryDelay: (d) async => delays.add(d),
          httpClient: MockClient((request) async {
            attempts++;
            if (attempts == 1) {
              expect(request.headers['Authorization'], 'Bearer initial_token');
              return http.Response(
                '{"error":{"status":401,"message":"Token expired"}}',
                401,
              );
            }
            if (attempts == 2) {
              expect(
                request.headers['Authorization'],
                'Bearer refreshed_token',
              );
              return http.Response(
                '{"error":{"status":429,"message":"Rate limited"}}',
                429,
                headers: const {'Retry-After': '2'},
              );
            }
            return http.Response(
              jsonEncode({'devices': <Map<String, dynamic>>[]}),
              200,
            );
          }),
        );

        final devices = await client.getAvailableDevices();
        expect(devices, isEmpty);
        expect(refreshCalls, 1);
        expect(attempts, 3);
        expect(delays, const [Duration(seconds: 2)]);
      },
    );

    test('getQueue returns empty PlaybackQueue on 204 and empty 200', () async {
      final client204 = SpotifyConnectApiClient(
        tokenProvider: tokenProvider,
        httpClient: MockClient((_) async => http.Response('', 204)),
      );
      final queue204 = await client204.getQueue();
      expect(queue204.currentlyPlaying, isNull);
      expect(queue204.queue, isEmpty);

      final clientEmpty200 = SpotifyConnectApiClient(
        tokenProvider: tokenProvider,
        httpClient: MockClient((_) async => http.Response('   ', 200)),
      );
      final queueEmpty200 = await clientEmpty200.getQueue();
      expect(queueEmpty200.currentlyPlaying, isNull);
      expect(queueEmpty200.queue, isEmpty);
      expect(await clientEmpty200.getAvailableDevices(), isEmpty);
    });

    test('getQueue parses local tracks and sparse episode payloads', () async {
      final client = SpotifyConnectApiClient(
        tokenProvider: tokenProvider,
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'currently_playing': {
                'type': 'track',
                'is_local': true,
                'name': 'Local Demo',
                'uri': 'spotify:local:Artist:Album:Local+Demo:180',
                'duration_ms': 180000,
                'album': {
                  'name': 'Local Album',
                  'uri': null,
                  'images': <dynamic>[],
                },
                'artists': [
                  {'name': 'Local Artist', 'uri': null},
                ],
              },
              'queue': [
                {
                  'type': 'episode',
                  'name': 'Sparse Episode',
                  'uri': 'spotify:episode:sparse1',
                  'duration_ms': 600000,
                  'show': {
                    'name': 'Sparse Show',
                    'uri': 'spotify:show:sparse1',
                    'publisher': 'Indie Publisher',
                  },
                },
              ],
            }),
            200,
          ),
        ),
      );

      final queue = await client.getQueue();
      expect(queue.currentlyPlaying?.name, equals('Local Demo'));
      expect(queue.currentlyPlaying?.album.name, equals('Local Album'));
      expect(queue.currentlyPlaying?.artist.name, equals('Local Artist'));
      expect(queue.queue, hasLength(1));
      expect(queue.queue.single.name, equals('Sparse Episode'));
      expect(queue.queue.single.isEpisode, isTrue);
      expect(queue.queue.single.album.name, equals('Sparse Show'));
      expect(queue.queue.single.artist.name, equals('Indie Publisher'));
    });

    test(
      'deprecated sendAuthorizedRequest injects bearer auth and maps errors',
      () async {
        final client = SpotifyConnectApiClient(tokenProvider: tokenProvider);

        Map<String, String>? seenHeaders;
        // Legacy compatibility test retained until v6.0.0 removal (#328).
        // ignore: deprecated_member_use_from_same_package
        final ok = await client.sendAuthorizedRequest(
          send: (headers) async {
            seenHeaders = headers;
            return http.Response('{"ok":true}', 200);
          },
          domain: SpotifyErrorDomain.playback,
          onError: (e) => SpotifyPlaybackException('failed', cause: e),
        );
        expect(ok.statusCode, 200);
        expect(seenHeaders?['Authorization'], 'Bearer pkce_bearer_token');
        expect(seenHeaders?['Content-Type'], 'application/json');

        await expectLater(
          // Legacy compatibility test retained until v6.0.0 removal (#328).
          // ignore: deprecated_member_use_from_same_package
          () => client.sendAuthorizedRequest(
            send: (_) async => http.Response(
              '{"error":{"status":404,"message":"Device not found"}}',
              404,
            ),
            domain: SpotifyErrorDomain.connection,
            onError: (e) => SpotifyConnectionException('failed', cause: e),
          ),
          throwsA(isA<SpotifyConnectionException>()),
        );

        final rootCause = http.ClientException('network down');
        await expectLater(
          // Legacy compatibility test retained until v6.0.0 removal (#328).
          // ignore: deprecated_member_use_from_same_package
          () => client.sendAuthorizedRequest(
            send: (_) async => throw rootCause,
            domain: SpotifyErrorDomain.playback,
            onError: (e) => SpotifyPlaybackException(
              'custom wrapped',
              code: 'customErr',
              cause: e,
            ),
          ),
          throwsA(
            isA<SpotifyPlaybackException>()
                .having((e) => e.code, 'code', 'customErr')
                .having((e) => e.cause, 'cause', same(rootCause)),
          ),
        );
      },
    );

    test('preserves underlying transport exception as cause', () async {
      final rootCause = http.ClientException('socket closed');
      final failingClient = SpotifyConnectApiClient(
        tokenProvider: tokenProvider,
        httpClient: MockClient((_) async => throw rootCause),
      );

      await expectLater(
        failingClient.getAvailableDevices,
        throwsA(
          isA<SpotifyConnectionException>().having(
            (e) => e.cause,
            'cause',
            same(rootCause),
          ),
        ),
      );
    });
  });
}
