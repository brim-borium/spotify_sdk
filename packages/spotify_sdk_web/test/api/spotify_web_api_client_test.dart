// Legacy SpotifyWebApiClient compatibility test suite retained until v6.0.0.
// ignore_for_file: deprecated_member_use_from_same_package

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';
import 'package:spotify_sdk_web/spotify_sdk_web.dart';

void main() {
  group('SpotifyWebApiClient', () {
    late InMemorySpotifyTokenStore storage;
    late SpotifyAuthClient authClient;
    late http.Client httpClient;
    late SpotifyWebApiClient client;
    late List<http.BaseRequest> requests;

    setUp(() {
      requests = [];
      storage = InMemorySpotifyTokenStore();
      final nowSec = (DateTime.now().millisecondsSinceEpoch / 1000).round();
      storage.save(
        SpotifyToken(
          clientId: 'client_123',
          accessToken: 'test_token_abc',
          refreshToken: 'refresh_xyz',
          expiry: nowSec + 3600,
        ),
      );
      authClient = SpotifyAuthClient(tokenStore: storage);

      httpClient = MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/v1/me/library/contains') {
          return http.Response(jsonEncode([true]), 200);
        } else if (request.url.path.contains('image')) {
          return http.Response.bytes([1, 2, 3, 4], 200);
        }
        return http.Response('', 200);
      });

      client = SpotifyWebApiClient(
        tokenProvider: authClient,
        httpClient: httpClient,
      );
    });

    tearDown(() {
      authClient.close();
    });

    test(
      'getLibraryState calls /v1/me/library/contains with full URI',
      () async {
        final state = await client.getLibraryState(
          spotifyUri: 'spotify:track:track123',
        );

        expect(state, isNotNull);
        expect(state!.isSaved, isTrue);
        expect(requests.length, 1);
        expect(
          requests.first.headers['Authorization'],
          'Bearer test_token_abc',
        );
        expect(
          requests.first.url.toString(),
          'https://api.spotify.com/v1/me/library/contains?uris=spotify%3Atrack%3Atrack123',
        );
        expect(
          requests.first.url.queryParameters['uris'],
          'spotify:track:track123',
        );
      },
    );

    test('addToLibrary sends PUT to /v1/me/library with encoded URIs', () async {
      const uris = [
        'spotify:track:track456',
        'spotify:album:alb123',
        'spotify:episode:ep456',
        'spotify:show:show789',
        'spotify:audiobook:book001',
        'spotify:playlist:pl999',
      ];
      for (final uri in uris) {
        await client.addToLibrary(spotifyUri: uri);
      }

      expect(requests.length, uris.length);
      for (var i = 0; i < uris.length; i++) {
        expect(requests[i].method, 'PUT');
        expect(requests[i].url.path, '/v1/me/library');
        expect(requests[i].url.queryParameters['uris'], uris[i]);
        expect(
          requests[i].url.toString(),
          'https://api.spotify.com/v1/me/library?uris=${Uri.encodeQueryComponent(uris[i])}',
        );
      }
    });

    test('removeFromLibrary sends DELETE to /v1/me/library with full URI', () async {
      await client.removeFromLibrary(spotifyUri: 'spotify:album:album789');

      expect(requests.length, 1);
      expect(requests.first.method, 'DELETE');
      expect(
        requests.first.url.toString(),
        'https://api.spotify.com/v1/me/library?uris=spotify%3Aalbum%3Aalbum789',
      );
    });

    test(
      'library methods reject empty spotifyUri with SpotifyLibraryException',
      () async {
        await expectLater(
          () => client.addToLibrary(spotifyUri: '   '),
          throwsA(isA<SpotifyLibraryException>()),
        );
        await expectLater(
          () => client.removeFromLibrary(spotifyUri: ''),
          throwsA(isA<SpotifyLibraryException>()),
        );
        await expectLater(
          () => client.getLibraryState(spotifyUri: ''),
          throwsA(isA<SpotifyLibraryException>()),
        );
      },
    );

    test(
      'library methods surface HTTP >= 400 errors instead of swallowing',
      () async {
        final errClient = SpotifyWebApiClient(
          tokenProvider: authClient,
          httpClient: MockClient(
            (request) async => http.Response(
              jsonEncode({
                'error': {
                  'status': 429,
                  'message': 'Quota exceeded',
                  'reason': 'QUOTA_EXCEEDED',
                },
              }),
              429,
              headers: {'Retry-After': '60'},
            ),
          ),
        );

        await expectLater(
          () => errClient.addToLibrary(spotifyUri: 'spotify:track:1'),
          throwsA(
            isA<SpotifyQuotaExceededException>().having(
              (e) => e.retryAfter,
              'retryAfter',
              const Duration(seconds: 60),
            ),
          ),
        );
        await expectLater(
          () => errClient.removeFromLibrary(spotifyUri: 'spotify:track:1'),
          throwsA(isA<SpotifyQuotaExceededException>()),
        );
        await expectLater(
          () => errClient.getLibraryState(spotifyUri: 'spotify:track:1'),
          throwsA(isA<SpotifyQuotaExceededException>()),
        );
      },
    );

    test(
      'playback controls surface HTTP >= 400 errors as typed exceptions',
      () async {
        final premiumClient = SpotifyWebApiClient(
          tokenProvider: authClient,
          httpClient: MockClient(
            (request) async => http.Response(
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
          () => premiumClient.pause(deviceId: 'dev1'),
          throwsA(isA<SpotifyPremiumRequiredException>()),
        );
        await expectLater(
          () => premiumClient.resume(deviceId: 'dev1'),
          throwsA(isA<SpotifyPremiumRequiredException>()),
        );
        await expectLater(
          () => premiumClient.seekTo(
            positionedMilliseconds: 1000,
            deviceId: 'dev1',
          ),
          throwsA(isA<SpotifyPremiumRequiredException>()),
        );
        await expectLater(
          () => premiumClient.skipNext(deviceId: 'dev1'),
          throwsA(isA<SpotifyPremiumRequiredException>()),
        );
        await expectLater(
          () => premiumClient.skipPrevious(deviceId: 'dev1'),
          throwsA(isA<SpotifyPremiumRequiredException>()),
        );
      },
    );

    test(
      'playback controls map HTTP 429 rate limit with Retry-After',
      () async {
        final rateLimitClient = SpotifyWebApiClient(
          tokenProvider: authClient,
          retryDelay: (_) async {},
          httpClient: MockClient(
            (request) async => http.Response(
              jsonEncode({
                'error': {'status': 429, 'message': 'Rate limit exceeded'},
              }),
              429,
              headers: {'Retry-After': '15'},
            ),
          ),
        );

        await expectLater(
          () => rateLimitClient.pause(deviceId: 'dev1'),
          throwsA(
            isA<SpotifyRateLimitException>().having(
              (e) => e.retryAfter,
              'retryAfter',
              const Duration(seconds: 15),
            ),
          ),
        );
      },
    );

    test(
      'playback controls throw SpotifyConnectionException without deviceId',
      () async {
        await expectLater(
          () => client.pause(deviceId: null),
          throwsA(isA<SpotifyConnectionException>()),
        );
        await expectLater(
          () => client.resume(deviceId: ''),
          throwsA(isA<SpotifyConnectionException>()),
        );
        await expectLater(
          () => client.seekTo(positionedMilliseconds: 0, deviceId: null),
          throwsA(isA<SpotifyConnectionException>()),
        );
        await expectLater(
          () => client.skipNext(deviceId: null),
          throwsA(isA<SpotifyConnectionException>()),
        );
        await expectLater(
          () => client.skipPrevious(deviceId: null),
          throwsA(isA<SpotifyConnectionException>()),
        );
      },
    );

    test(
      'skipToIndex throws SpotifyConnectionException when deviceId null',
      () async {
        expect(
          () => client.skipToIndex(
            spotifyUri: 'spotify:album:123',
            trackIndex: 2,
            deviceId: null,
          ),
          throwsA(isA<SpotifyConnectionException>()),
        );
      },
    );

    test(
      'switchToLocalDevice throws SpotifyConnectionException when empty',
      () async {
        expect(
          () => client.switchToLocalDevice(deviceId: ''),
          throwsA(isA<SpotifyConnectionException>()),
        );
      },
    );

    test('getImage fetches byte data for spotify image URI', () async {
      final bytes = await client.getImage(
        imageUri: const ImageUri('spotify:image:abc123hash'),
      );

      expect(bytes, isNotNull);
      expect(bytes, Uint8List.fromList([1, 2, 3, 4]));
      expect(
        requests.first.url.toString(),
        'https://i.scdn.co/image/abc123hash',
      );
    });

    test(
      'player endpoints safely percent-encode deviceId query parameters',
      () async {
        const trickyDeviceId = 'dev&evil=1#frag 2';

        await client.play(uri: 'spotify:track:t1', deviceId: trickyDeviceId);
        await client.queue(uri: 'spotify:track:t2', deviceId: trickyDeviceId);
        await client.pause(deviceId: trickyDeviceId);
        await client.seekTo(
          positionedMilliseconds: 2500,
          deviceId: trickyDeviceId,
        );
        await client.setShuffle(shuffleEnabled: true, deviceId: trickyDeviceId);
        await client.setRepeatMode(
          repeatMode: SpotifyRepeatMode.context,
          deviceId: trickyDeviceId,
        );
        await client.skipToIndex(
          spotifyUri: 'spotify:album:a1',
          trackIndex: 3,
          deviceId: trickyDeviceId,
        );

        expect(requests, hasLength(7));
        for (final request in requests) {
          expect(
            request.url.queryParameters['device_id'],
            equals(trickyDeviceId),
          );
          expect(request.url.queryParameters['evil'], isNull);
          expect(request.url.fragment, isEmpty);
        }
        expect(
          requests[1].url.queryParameters['uri'],
          equals('spotify:track:t2'),
        );
        expect(requests[3].url.queryParameters['position_ms'], equals('2500'));
      },
    );

    test('close() only closes internally owned clients', () {
      var externalClosed = false;
      final externalHttp = _TrackingHttpClient(
        onClose: () {
          externalClosed = true;
        },
      );
      final injectedClient = SpotifyWebApiClient(
        tokenProvider: authClient,
        httpClient: externalHttp,
      )..close();
      expect(externalClosed, isFalse);
      // Owned client closes cleanly without throwing.
      SpotifyWebApiClient().close();
      expect(injectedClient, isNotNull);
    });

    test('reuses injected connectApiClient transport when provided', () async {
      final seenPaths = <String>[];
      final connectClient = SpotifyConnectApiClient(
        tokenProvider: authClient,
        httpClient: MockClient((request) async {
          seenPaths.add('${request.method} ${request.url.path}');
          return http.Response('', 204);
        }),
      );

      final delegated = SpotifyWebApiClient(connectApiClient: connectClient);
      await delegated.pause(deviceId: 'dev_shared');
      await delegated.addToLibrary(spotifyUri: 'spotify:track:shared');
      delegated.close();

      expect(seenPaths, const <String>[
        'PUT /v1/me/player/pause',
        'PUT /v1/me/library',
      ]);
      connectClient.close();
    });
  });
}

class _TrackingHttpClient extends http.BaseClient {
  new({required this.onClose});

  final void Function() onClose;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(const Stream.empty(), 200);

  @override
  void close() {
    onClose();
    super.close();
  }
}
