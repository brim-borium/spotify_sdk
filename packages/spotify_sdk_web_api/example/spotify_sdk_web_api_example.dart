// Example CLI script prints configuration summary to stdout.
// ignore_for_file: avoid_print

import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

class _StaticTokenProvider implements SpotifyAccessTokenProvider {
  const new(this._token);

  final String _token;

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async =>
      _token;
}

/// Demonstrates configuring [SpotifyPersonalWebApi] with a
/// [SpotifyAccessTokenProvider] and parsing a [SpotifyPage].
void main() {
  final api = SpotifyPersonalWebApi(
    tokenProvider: const _StaticTokenProvider('example_access_token'),
    options: const SpotifyWebApiClientOptions(
      maxRetryWait: Duration(seconds: 15),
    ),
  );

  try {
    final page = SpotifyPage<String>.fromJson(
      const <String, dynamic>{
        'href': 'https://api.spotify.com/v1/me/playlists?offset=0&limit=20',
        'limit': 20,
        'offset': 0,
        'total': 1,
        'items': <Map<String, dynamic>>[
          <String, dynamic>{'name': 'Discover Weekly'},
        ],
      },
      itemFromJson: (json) => json['name'] as String,
      client: api.httpClient,
    );

    print(
      'Configured SpotifyPersonalWebApi '
      '(OpenAPI ${SpotifyPersonalWebApi.specVersion}) for ${api.baseUrl}',
    );
    print('Player API ready: ${api.player.runtimeType}');
    print('Library API ready: ${api.library.runtimeType}');
    print('Parsed page (${page.items.length}/${page.total}): ${page.items}');
  } finally {
    api.close();
  }
}
