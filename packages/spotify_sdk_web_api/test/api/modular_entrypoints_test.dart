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
    test(
      'PlayerApi and LibraryApi work standalone with SpotifyWebApiHttpClient',
      () async {
        final seenRequests = <String>[];
        final client = SpotifyWebApiHttpClient(
          tokenProvider: const _StaticTokenProvider(),
          inner: MockClient((request) async {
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
        );

        final player = PlayerApi(
          client,
          baseUrl: SpotifyWebApiHttpClient.defaultBaseUri,
        );
        final library = LibraryApi(
          client,
          baseUrl: SpotifyWebApiHttpClient.defaultBaseUri,
        );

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
      },
    );
  });
}
