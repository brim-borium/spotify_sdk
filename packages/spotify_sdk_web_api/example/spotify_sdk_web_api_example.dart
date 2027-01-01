// Example CLI script prints configuration and API summaries to stdout.
// ignore_for_file: avoid_print

import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

const _accessToken = String.fromEnvironment('SPOTIFY_ACCESS_TOKEN');
const _clientId = String.fromEnvironment('SPOTIFY_CLIENT_ID');
const _redirectUrl = String.fromEnvironment(
  'SPOTIFY_REDIRECT_URL',
  defaultValue: 'http://127.0.0.1:8080/callback.html',
);
const _liveScopes =
    'user-read-private user-read-playback-state playlist-read-private';

class _StaticTokenProvider implements SpotifyAccessTokenProvider {
  const new(this._token);

  final String _token;

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async =>
      _token;
}

/// Demonstrates [SpotifyPersonalWebApi] with [SpotifyWebApiClientOptions],
/// typed `api.paginate(...)` traversal, and optional live Spotify Web API
/// requests via either `-DSPOTIFY_ACCESS_TOKEN` or loopback PKCE login via
/// `-DSPOTIFY_CLIENT_ID`.
Future<void> main() async {
  const options = SpotifyWebApiClientOptions(
    maxRetryWait: Duration(seconds: 15),
  );
  final token = _accessToken.trim();
  final clientId = _clientId.trim();

  if (token.isNotEmpty) {
    final api = SpotifyPersonalWebApi(
      tokenProvider: _StaticTokenProvider(token),
      options: options,
    );
    try {
      await _runLiveDemo(api);
    } finally {
      api.close();
    }
    return;
  }

  if (clientId.isNotEmpty) {
    final redirectUri = RedirectUriValidator.validate(
      _redirectUrl,
      requireLoopback: true,
    );
    final authClient = SpotifyAuthClient(
      oauthAdapter: LoopbackOAuthAdapter(
        useEphemeralPort: !redirectUri.hasPort,
        launchUrl: (authorizationUri) {
          print('Open this URL in your browser to authorize:');
          print(authorizationUri);
        },
      ),
    );
    final api = SpotifyPersonalWebApi(
      tokenProvider: authClient,
      options: options,
    );
    try {
      print('Waiting for Spotify PKCE callback on $redirectUri ...');
      await authClient.authorize(
        clientId: clientId,
        redirectUrl: redirectUri.toString(),
        scopes: _liveScopes,
      );
      await _runLiveDemo(api);
    } on SpotifyException catch (e) {
      _printSpotifyError('Authorization', e);
    } finally {
      api.close();
      authClient.close();
    }
    return;
  }

  final api = SpotifyPersonalWebApi(
    tokenProvider: const _StaticTokenProvider('example_access_token'),
    options: options,
  );
  try {
    await _runOfflineDemo(api);
  } finally {
    api.close();
  }
}

Future<void> _runOfflineDemo(SpotifyPersonalWebApi api) async {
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
  print('');
  print('Tip: run live against Spotify with PKCE loopback login:');
  print(
    '  dart run -DSPOTIFY_CLIENT_ID=<client_id> '
    '-DSPOTIFY_REDIRECT_URL=http://127.0.0.1:8080/callback.html '
    'example/spotify_sdk_web_api_example.dart',
  );
  print('Or pass an existing access token:');
  print(
    '  dart run -DSPOTIFY_ACCESS_TOKEN=<token> '
    'example/spotify_sdk_web_api_example.dart',
  );
}

Future<void> _runLiveDemo(SpotifyPersonalWebApi api) async {
  print(
    'Running live SpotifyPersonalWebApi '
    '(OpenAPI ${SpotifyPersonalWebApi.specVersion}) against ${api.baseUrl}',
  );

  try {
    final profile = await api.users.getCurrentUsersProfile();
    final name = profile.displayName ?? profile.id ?? '(unknown)';
    print('Profile: $name (id: ${profile.id ?? 'n/a'})');
  } on SpotifyException catch (e) {
    _printSpotifyError('getCurrentUsersProfile', e);
    return;
  }

  try {
    final response = await api.player.getAUsersAvailableDevices();
    final devices = response?.devices ?? const <DeviceObject>[];
    final summary = devices
        .map((device) => '${device.name ?? 'Unnamed'} (${device.type ?? '?'})')
        .toList();
    print('Available devices (${devices.length}): $summary');
  } on SpotifyException catch (e) {
    _printSpotifyError('getAUsersAvailableDevices', e);
  }

  try {
    final firstPage = await api.playlists.getAListOfCurrentUsersPlaylists(
      limit: 5,
    );
    final playlists = await api.paginate(firstPage).all().take(10).toList();
    final names = playlists
        .map((playlist) => playlist.name ?? '(untitled)')
        .toList();
    print('Playlists (${playlists.length}/${firstPage.total}): $names');
  } on SpotifyException catch (e) {
    _printSpotifyError('getAListOfCurrentUsersPlaylists', e);
  }
}

void _printSpotifyError(String operation, SpotifyException error) {
  print('$operation failed: $error');
  if (error is SpotifyQuotaExceededException) {
    print('Guidance: ${error.guidance}');
  }
}
