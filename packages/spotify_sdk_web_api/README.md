# spotify_sdk_web_api

<p align="center">
  <a href="https://pub.dev/packages/spotify_sdk_web_api"><img src="https://img.shields.io/pub/v/spotify_sdk_web_api.svg" alt="pub.dev"></a>
  <a href="https://github.com/brim-borium/spotify_sdk"><img src="https://img.shields.io/github/stars/brim-borium/spotify_sdk?color=deeppink" alt="GitHub stars"></a>
  <a href="https://github.com/brim-borium/spotify_sdk/blob/main/LICENSE"><img src="https://img.shields.io/github/license/brim-borium/spotify_sdk?color=blue" alt="Apache-2.0 License"></a>
</p>

<p align="center">
  <strong>Pure-Dart Spotify Web API client and HTTP transport.</strong><br>
  Separate Personal (46 paths) and Business (70 paths) OpenAPI clients, automatic <code>401</code> token refresh, <code>429</code> backoff, and pagination helpers. Built on <code>package:http</code> with no <code>dio</code>, <code>retrofit</code>, or Flutter dependency.
</p>

<p align="center">
  <a href="#installation">Installation</a> &middot;
  <a href="#quick-start">Quick start</a> &middot;
  <a href="#usage">Usage</a> &middot;
  <a href="#openapi-codegen-and-drift-sync">OpenAPI codegen</a> &middot;
  <a href="#troubleshooting">Troubleshooting</a> &middot;
  <a href="#packages">Packages</a>
</p>

---

## At a glance

| Capability | `spotify_sdk_web_api` (Personal) | `spotify_sdk_web_api/business.dart` | Modular (`player.dart` / `library.dart` / `transport.dart`) |
|---|---|---|---|
| Spotify Web API coverage | 46 Personal paths (55 ops) | 70 Business paths (96 ops) | `/v1/me/player/*`, `/v1/me/library*`, or transport only |
| Runtime dependencies | `http`, `json_annotation`, `spotify_sdk_auth` | Same | Same (tree-shaker drops unused domains) |
| Auth & retry handling | Bearer injection, single-flight `401` refresh, `429` `Retry-After` backoff, immediate `QUOTA_EXCEEDED` | Same | Same |
| Pagination helpers | `SpotifyPage<T>` & `SpotifyCursorPage<T>` (`next()`, `pages()`, lazy `all()`) | Same | Same |
| Platform & runtime support | Android, iOS, Web (JS & WASM), macOS, Windows, Linux, Dart CLI/server | Same | Same |

### Choosing an entrypoint

Spotify splits its Web API between Personal apps (46 paths, stripped response fields) and Business apps (70 paths, requires KYB approval). Pick the barrel that matches your tier and bundle budget:

```text
package:spotify_sdk_web_api/
├── spotify_sdk_web_api.dart   ──► Default Personal tier (SpotifyPersonalWebApi, 46 paths)
├── business.dart              ──► Opt-in Business tier (SpotifyBusinessWebApi, 70 paths, KYB required)
├── player.dart                ──► PlayerApi (/v1/me/player/*) + transport
├── library.dart               ──► LibraryApi (/v1/me/library*) + transport
└── transport.dart             ──► SpotifyWebApiHttpClient + SpotifyPage / SpotifyCursorPage only
```

| Entrypoint | Best for | Why |
|---|---|---|
| `spotify_sdk_web_api.dart` (`personal.dart`) | Personal-tier apps (default) | Exposes only the 46 Personal-accessible paths and schemas, so you cannot call Business-only routes that fail with HTTP `403`. |
| `business.dart` | KYB Business-tier apps | Adds all 24 Business-only paths (recommendations, audio features/analysis, browse categories, markets, legacy per-type library routes) and Business-only fields (`email`, `product`, `popularity`, `genres`). |
| `player.dart` / `library.dart` | Web/WASM & lean plugins | Pulls in only `PlayerApi` or `LibraryApi`, leaving catalog, playlist, and Business code out of your bundle. |
| `transport.dart` | Custom `http` callers & adapters | Wraps any `http.Client` consumer with auth refresh, rate-limit backoff, and `SpotifyException` mapping without generated DTOs. |

## Installation

```sh
# Flutter app (alongside spotify_sdk)
flutter pub add spotify_sdk spotify_sdk_web_api

# Pure-Dart CLI, desktop, server, or standalone Web API app
dart pub add spotify_sdk_auth spotify_sdk_web_api
```

| Target | Minimum requirement |
|---|---|
| Dart SDK | `^3.14.0` (pure Dart, no Flutter dependency) |
| Platforms | Android, iOS, Web (JS & WASM), macOS, Windows, Linux |

> **Spotify access tiers:** Personal apps require the app owner to hold Spotify Premium and cap testing at 5 allowlisted users. Calling Business-only routes without KYB approval returns HTTP `403`.

## Quick start

### With `spotify_sdk` (Flutter)

Sign in once with `SpotifySdk.authorize(...)`, then pass `SpotifySdk.accessTokenProvider` straight to `SpotifyPersonalWebApi`:

```dart
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

Future<void> loadPlaybackAndLibrary() async {
  await SpotifySdk.authorize(
    clientId: 'YOUR_CLIENT_ID',
    redirectUrl: 'spotify-sdk://auth',
  );

  final api = SpotifyPersonalWebApi(
    tokenProvider: SpotifySdk.accessTokenProvider,
  );

  try {
    final devicesResponse = await api.player.getAUsersAvailableDevices();
    final savedFlags = await api.library.checkLibraryContains(
      uris: 'spotify:track:58kNJana4w5BIjlZE2wq5m',
    );
    print('Devices: ${devicesResponse?.devices.length ?? 0}, saved: $savedFlags');
  } finally {
    api.close();
  }
}
```

### Standalone pure Dart (CLI, desktop, server)

Pair with `SpotifyAuthClient` from [`spotify_sdk_auth`](https://pub.dev/packages/spotify_sdk_auth) or your own `SpotifyAccessTokenProvider`:

```dart
import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

Future<void> inspectProfile(SpotifyAuthClient authClient) async {
  final api = SpotifyPersonalWebApi(tokenProvider: authClient);
  try {
    final me = await api.users.getCurrentUsersProfile();
    print('Signed in as ${me.displayName}');
  } finally {
    api.close();
  }
}
```

See the runnable example at [spotify_sdk_web_api_example.dart](https://github.com/brim-borium/spotify_sdk/blob/main/packages/spotify_sdk_web_api/example/spotify_sdk_web_api_example.dart).

## Usage

### Personal-tier domain clients (`SpotifyPersonalWebApi`)

`SpotifyPersonalWebApi` exposes 12 lazily initialized clients covering all 46 Personal paths (`albums`, `artists`, `audiobooks`, `chapters`, `episodes`, `library`, `player`, `playlists`, `search`, `shows`, `tracks`, `users`). You can also share a single `SpotifyWebApiHttpClient` across facades:

```dart
final httpClient = SpotifyWebApiHttpClient(
  tokenProvider: SpotifySdk.accessTokenProvider,
  options: const SpotifyWebApiClientOptions(
    maxRateLimitRetries: 3,
    maxRetryWait: Duration(seconds: 30),
  ),
);

final api = SpotifyPersonalWebApi.withClient(httpClient);
final queue = await api.player.getQueue();
```

### Business-tier domain clients (`SpotifyBusinessWebApi`)

Apps with KYB Business approval can import `package:spotify_sdk_web_api/business.dart` to access all 70 paths, including `categories`, `genres`, `markets`, recommendations, audio features/analysis, related artists, top tracks, user profiles, and legacy per-type library routes:

```dart
import 'package:spotify_sdk_web_api/business.dart';

Future<void> fetchBusinessCatalog(SpotifyAccessTokenProvider provider) async {
  final api = SpotifyBusinessWebApi(tokenProvider: provider);
  try {
    final markets = await api.markets.getAvailableMarkets();
    final categories = await api.categories.getCategories(limit: 20);
    print('Markets: ${markets.markets?.length}, categories: ${categories.categories.items.length}');
  } finally {
    api.close();
  }
}
```

### Modular imports (`player.dart`, `library.dart`)

For Web/WASM plugins or smaller apps that only need playback and library endpoints:

```dart
import 'package:spotify_sdk_web_api/library.dart';
import 'package:spotify_sdk_web_api/player.dart';

final client = SpotifyWebApiHttpClient(tokenProvider: tokenProvider);
final player = PlayerApi(client);
final library = LibraryApi(client);

await player.pauseAUsersPlayback();
await library.saveLibraryItems(uris: 'spotify:track:58kNJana4w5BIjlZE2wq5m');
```

### Standalone `SpotifyWebApiHttpClient` (`transport.dart`)

If you only want the authenticated `http.BaseClient` without generated endpoint clients or DTOs, import `package:spotify_sdk_web_api/transport.dart`:

```dart
import 'dart:convert';
import 'package:spotify_sdk_web_api/transport.dart';

Future<Map<String, dynamic>> fetchCurrentUserRaw(
  SpotifyAccessTokenProvider tokenProvider,
) async {
  final client = SpotifyWebApiHttpClient(
    tokenProvider: tokenProvider,
    options: const SpotifyWebApiClientOptions(
      maxRateLimitRetries: 3,
      maxRetryWait: Duration(seconds: 30),
    ),
  );
  try {
    final response = await client.get(Uri.https('api.spotify.com', '/v1/me'));
    return jsonDecode(response.body) as Map<String, dynamic>;
  } finally {
    client.close();
  }
}
```

### Using with `package:spotify`

If your app already uses the community [`spotify`](https://pub.dev/packages/spotify) package, you can keep its models and still share `SpotifySdk`'s PKCE session through `SpotifyWebApiHttpClient`:

```dart
import 'package:oauth2/oauth2.dart' as oauth2;
import 'package:spotify/spotify.dart' as community_spotify;
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_web_api/transport.dart';

final transport = SpotifyWebApiHttpClient(
  tokenProvider: SpotifySdk.accessTokenProvider,
  options: const SpotifyWebApiClientOptions(
    throwOnError: false, // Let package:spotify parse non-401/429 HTTP errors.
  ),
);
final spotify = community_spotify.SpotifyApi.fromClient(
  oauth2.Client(
    // Placeholder token: SpotifyWebApiHttpClient replaces Authorization on every request.
    oauth2.Credentials('managed-by-spotify-sdk'),
    httpClient: transport,
  ),
);

// For one-off calls without `package:oauth2`:
// final spotify = community_spotify.SpotifyApi.withAccessToken(
//   await SpotifySdk.getValidAccessToken(),
// );
```

### Pagination (`SpotifyPage<T>` & `SpotifyCursorPage<T>`)

Every generated offset-based and cursor-based paging DTO returned by `SpotifyPersonalWebApi`, `SpotifyBusinessWebApi`, or modular clients (`PlayerApi`) connects directly to `api.paginate(...)`, `api.paginateCursor(...)`, or `.paginate(httpClient)` with `.next()`, `.previous()`, `.pages()`, and lazy `.all()` streams that stop fetching as soon as you cancel (for example `.take(50)`):

```dart
// Typed offset pagination (no manual URLs or Map<String, dynamic> parsers):
final firstTracks = await api.tracks.getUsersSavedTracks(limit: 20);
await for (final saved in api.paginate(firstTracks).all().take(50)) {
  print(saved.track?.name);
}

// Typed cursor pagination (enveloped responses like followed artists unwrap automatically):
final recent = await api.player.getRecentlyPlayed(limit: 20);
await for (final entry in api.paginateCursor(recent).all().take(40)) {
  print(entry.track?.name);
}
```

For standalone `package:spotify_sdk_web_api/transport.dart` callers working with custom endpoints or raw JSON without generated DTOs, `SpotifyPage.fetch` and `SpotifyCursorPage.fetch` remain available.

### Typed error handling & rate limits

`SpotifyWebApiHttpClient` delegates HTTP error parsing to `SpotifyException.fromHttpResponse(...)` from `spotify_sdk_auth`. On HTTP `401`, it runs one single-flight `forceRefresh: true` refresh and retries the request once. Short-term HTTP `429` rate limits sleep for `Retry-After` up to `maxRateLimitRetries` and `maxRetryWait` before throwing `SpotifyRateLimitException`, while HTTP `429` responses with `"reason": "QUOTA_EXCEEDED"` throw `SpotifyQuotaExceededException` right away without waiting. On HTTP `403`, `PREMIUM_REQUIRED` maps to `SpotifyPremiumRequiredException` and player restrictions such as `VOLUME_CONTROL_DISALLOW` map to `SpotifyPlaybackException`.

```dart
try {
  await api.player.startAUsersPlayback();
} on SpotifyQuotaExceededException catch (e) {
  // Rolling app quota exhausted. Show guidance and avoid tight retry loops.
  print('${e.guidance} (retryAfter: ${e.retryAfter})');
} on SpotifyRateLimitException catch (e) {
  // Short-term rate limit exceeded the configured retry budget.
  print('Rate limited, retry after: ${e.retryAfter}');
} on SpotifyPremiumRequiredException {
  // Playback control requires Spotify Premium.
} on SpotifyAuthenticationException catch (e) {
  // Re-run authorize() if code == 'invalid_grant' or token is non-refreshable.
}
```

## OpenAPI codegen and drift sync

Generated clients and models are built offline from checked-in Spotify OpenAPI 3.0.3 YAML snapshots using `swagger_parser` (`http_client: http`, `serializer: json_serializable`) and `build_runner`:

- Refresh official Spotify specs: `melos run fetch:web_api_specs`
- Regenerate Dart clients and models offline: `melos run generate:web_api` (also runs in `melos run generate:all`)
- Automated weekly drift check: `.github/workflows/openapi-sync.yml` fetches upstream specs, regenerates code, runs format/analyze/tests, and opens a PR whenever Spotify updates its schema.

## Troubleshooting

<details>
<summary><strong>Common troubleshooting fixes</strong></summary>

| Symptom | Fix |
|---|---|
| HTTP `403` on Business endpoints (`categories`, `markets`, `recommendations`, `audio-features`) | Business-only endpoints require Spotify KYB Business approval. Use `SpotifyPersonalWebApi` for Personal-tier apps. |
| `SpotifyQuotaExceededException` (`QUOTA_EXCEEDED`) | Your app's rolling Spotify Web API quota is exhausted. Avoid tight retry loops, slow down polling, and rely on local SDK streams where possible. |
| `SpotifyAuthenticationException(code: 'token_refresh_failed')` | A `401` triggered `forceRefresh: true` on a non-refreshable external token provider. Supply a refreshable `SpotifyAuthClient` or `SpotifySdk.accessTokenProvider`. |
| `SpotifyAuthenticationException(code: 'invalid_grant')` | Spotify's 180-day PKCE refresh-token cap expired or access was revoked; prompt the user to re-authorize. |
| Symbol ambiguity importing both `spotify_sdk_web_api.dart` and `business.dart` | Import only one tier barrel per file, or use a Dart import prefix (`import 'package:spotify_sdk_web_api/business.dart' as business;`). |

</details>

## Packages

Part of the [`spotify_sdk`](https://github.com/brim-borium/spotify_sdk) monorepo:

| Package | Role | pub.dev |
|---|---|---|
| `spotify_sdk` | App-facing Flutter plugin (Android, iOS, Web) | [pub.dev](https://pub.dev/packages/spotify_sdk) |
| `spotify_sdk_auth` | Pure-Dart, WASM-compatible PKCE auth engine | [pub.dev](https://pub.dev/packages/spotify_sdk_auth) |
| `spotify_sdk_web_api` | Pure-Dart, WASM-compatible OpenAPI Web API client & HTTP transport | [pub.dev](https://pub.dev/packages/spotify_sdk_web_api) |
| `spotify_sdk_platform_interface` | Shared platform interface, Pigeon bridge, Connect client, models & exceptions | [pub.dev](https://pub.dev/packages/spotify_sdk_platform_interface) |
| `spotify_sdk_android` | Endorsed Android implementation | [pub.dev](https://pub.dev/packages/spotify_sdk_android) |
| `spotify_sdk_ios` | Endorsed iOS implementation | [pub.dev](https://pub.dev/packages/spotify_sdk_ios) |
| `spotify_sdk_web` | Endorsed Web implementation | [pub.dev](https://pub.dev/packages/spotify_sdk_web) |

## Roadmap, support, and contributing

Follow the [5.x roadmap (#302)](https://github.com/brim-borium/spotify_sdk/issues/302) for upcoming milestones, file bugs or feature requests on [GitHub Issues](https://github.com/brim-borium/spotify_sdk/issues), and read [CONTRIBUTING.md](https://github.com/brim-borium/spotify_sdk/blob/main/CONTRIBUTING.md) before opening a pull request.

## License

Licensed under the [Apache License 2.0](https://github.com/brim-borium/spotify_sdk/blob/main/LICENSE).
