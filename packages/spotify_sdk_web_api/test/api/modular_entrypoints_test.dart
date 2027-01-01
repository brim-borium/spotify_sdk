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
  });
}
