# spotify_sdk_web_api

Pure-Dart, WASM-compatible Spotify Web API HTTP transport with automatic OAuth token refresh, HTTP `429` `Retry-After` backoff, and generic pagination helpers.

`spotify_sdk_web_api` is the official Web API transport behind [`spotify_sdk`](https://pub.dev/packages/spotify_sdk) ([GitHub monorepo](https://github.com/brim-borium/spotify_sdk)). It depends only on `package:http` and `spotify_sdk_auth` (zero `dio`, `retrofit`, or Flutter dependencies).

## Features

- **`SpotifyWebApiHttpClient` (`extends http.BaseClient`)**:
  - Injects `Authorization: Bearer <token>` from any `SpotifyAccessTokenProvider` (such as `SpotifySdk.accessTokenProvider` or `SpotifyAuthClient`).
  - Automatically handles HTTP `401` by triggering a single-flight `tokenProvider.getValidAccessToken(forceRefresh: true)` and retrying the request once (guarded against infinite loops).
  - Reuses `SpotifyException.fromHttpResponse(...)` from `spotify_sdk_auth` to map `401`, `403` (`PREMIUM_REQUIRED`, playback restrictions), `429`, and domain HTTP errors without duplicate parsing.
  - Automatically backs off and retries on short-term HTTP `429` rate limits respecting `Retry-After` up to configurable retry and wait caps, while immediately throwing `SpotifyQuotaExceededException` when Spotify returns `"reason": "QUOTA_EXCEEDED"`.
- **Generic pagination (`SpotifyPage<T>` & `SpotifyCursorPage<T>`)**:
  - Offset-based (`SpotifyPage<T>`) and cursor-based (`SpotifyCursorPage<T>`) paging with `next()`, `pages()`, and lazy `all()` item streams.

## Quick start

```dart
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

Future<void> fetchSavedTracks(SpotifyAccessTokenProvider tokenProvider) async {
  final client = SpotifyWebApiHttpClient(tokenProvider: tokenProvider);

  try {
    final firstPage = await SpotifyPage.fetch<Map<String, dynamic>>(
      client: client,
      uri: Uri.https('api.spotify.com', '/v1/me/tracks', {'limit': '20'}),
      itemFromJson: (json) => json,
    );

    await for (final savedTrack in firstPage.all().take(50)) {
      // Process each saved track lazily page by page.
      print(savedTrack['track']);
    }
  } finally {
    client.close();
  }
}
```

When using Flutter with [`spotify_sdk`](https://pub.dev/packages/spotify_sdk), pass `SpotifySdk.accessTokenProvider` directly:

```dart
final client = SpotifyWebApiHttpClient(
  tokenProvider: SpotifySdk.accessTokenProvider,
);
```

See the runnable example at [spotify_sdk_web_api_example.dart](https://github.com/brim-borium/spotify_sdk/blob/main/packages/spotify_sdk_web_api/example/spotify_sdk_web_api_example.dart).
