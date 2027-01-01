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
/// [SpotifyAccessTokenProvider] and binding a generated paging DTO to
/// [SpotifyWebApiBase.paginate] for typed lazy traversal.
Future<void> main() async {
  final api = SpotifyPersonalWebApi(
    tokenProvider: const _StaticTokenProvider('example_access_token'),
    options: const SpotifyWebApiClientOptions(
      maxRetryWait: Duration(seconds: 15),
    ),
  );

  try {
    // In a live app, fetch `firstPage` from a typed facade endpoint, e.g.:
    //   final firstPage =
    //       await api.playlists.getAListOfCurrentUsersPlaylists();
    const firstPage = PagingPlaylistObject(
      href: 'https://api.spotify.com/v1/me/playlists?offset=0&limit=20',
      limit: 20,
      next: null,
      offset: 0,
      previous: null,
      total: 1,
      items: <SimplifiedPlaylistObject>[
        SimplifiedPlaylistObject(id: 'pl_1', name: 'Discover Weekly'),
      ],
    );

    final page = api.paginate(firstPage);
    final playlistNames = await page
        .all()
        .map((playlist) => playlist.name)
        .toList();

    print(
      'Configured SpotifyPersonalWebApi '
      '(OpenAPI ${SpotifyPersonalWebApi.specVersion}) for ${api.baseUrl}',
    );
    print('Player API ready: ${api.player.runtimeType}');
    print('Library API ready: ${api.library.runtimeType}');
    print('Typed page (${page.items.length}/${page.total}): $playlistNames');
  } finally {
    api.close();
  }
}
