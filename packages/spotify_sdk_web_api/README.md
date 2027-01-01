# spotify_sdk_web_api

<p align="center">
  <a href="https://pub.dev/packages/spotify_sdk_web_api"><img src="https://img.shields.io/pub/v/spotify_sdk_web_api.svg" alt="pub.dev"></a>
  <a href="https://github.com/brim-borium/spotify_sdk/actions/workflows/pull_request.yml"><img src="https://github.com/brim-borium/spotify_sdk/actions/workflows/pull_request.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/brim-borium/spotify_sdk"><img src="https://img.shields.io/github/stars/brim-borium/spotify_sdk?color=deeppink" alt="GitHub stars"></a>
  <a href="https://github.com/brim-borium/spotify_sdk/blob/main/LICENSE"><img src="https://img.shields.io/github/license/brim-borium/spotify_sdk?color=blue" alt="Apache-2.0 License"></a>
</p>

<p align="center">
  <strong>First-party, pure-Dart Spotify Web API client and HTTP transport.</strong><br>
  Tier-segregated Personal (46 paths) &amp; Business (70 paths) OpenAPI 3.0 clients, automatic OAuth `401` single-flight refresh, `429` `Retry-After` backoff, and pagination helpers — zero `dio`, `retrofit`, or Flutter dependencies.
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
| Spotify Web API coverage | All **46 Personal paths** (55 ops) | All **70 Business paths** (96 ops) | Focused `/v1/me/player/*`, `/v1/me/library*`, or transport only |
| Runtime dependencies | `http`, `json_annotation`, `spotify_sdk_auth` | Same (zero `dio`/`retrofit`/Flutter) | Same — Dart tree-shaker drops unused domains |
| Auth & error resilience | Bearer injection, `401` single-flight refresh, `429` `Retry-After` backoff, immediate `QUOTA_EXCEEDED` | Same | Same |
| Pagination helpers | `SpotifyPage<T>` & `SpotifyCursorPage<T>` (`next()`, `pages()`, lazy `all()`) | Same | Same |
| Platform & runtime support | Android, iOS, Web (**WASM-ready**), macOS, Windows, Linux, Dart CLI/server | Same | Same |

### Choosing the right entrypoint

Spotify enforces strict developer tier boundaries between **Personal** (46 paths, stripped response fields) and **Business** (70 paths, requires KYB verification). Choose the entrypoint matching your app's tier and footprint:

```text
package:spotify_sdk_web_api/
├── spotify_sdk_web_api.dart   ──► Default Personal tier (SpotifyPersonalWebApi, 46 paths, safe for Personal apps)
├── business.dart              ──► Opt-in Business tier (SpotifyBusinessWebApi, 70 paths, requires KYB Business access)
├── player.dart                ──► Tree-shakeable PlayerApi (/v1/me/player/*) + transport
├── library.dart               ──► Tree-shakeable LibraryApi (/v1/me/library*) + transport
└── transport.dart             ──► Core SpotifyWebApiHttpClient + SpotifyPage / SpotifyCursorPage only
```

| Entrypoint | Recommended for | Why |
|---|---|---|
| `spotify_sdk_web_api.dart` (`personal.dart`) | **Personal-tier apps (default)** | Exposes only the 46 Personal-accessible paths and Personal response schemas so apps cannot accidentally call Business-only endpoints that return HTTP `403`. |
| `business.dart` | **KYB Business-tier apps** | Opts into all 70 Business paths (recommendations, audio features/analysis, browse categories, markets, legacy per-type library routes) and Business-only fields (`email`, `product`, `popularity`, `genres`). |
| `player.dart` / `library.dart` | **Web/WASM & lightweight plugins** | Imports only `PlayerApi` or `LibraryApi` so Dart's tree-shaker drops unused catalog, playlist, and Business code. |
| `transport.dart` | **Custom `http` callers & adapters** | Gives any `http.Client` consumer automatic `401` refresh, `429` backoff, and `SpotifyException` mapping with zero generated DTOs. |

## Installation

```sh
# Flutter app (alongside spotify_sdk)
flutter pub add spotify_sdk spotify_sdk_web_api

# Pure-Dart CLI, desktop, server, or standalone Web API app
dart pub add spotify_sdk_auth spotify_sdk_web_api
```

| Target | Minimum requirement |
|---|---|
| Dart SDK | `^3.14.0` (pure Dart, zero Flutter dependency) |
| Platforms | Android, iOS, Web (JS & **WASM**), macOS, Windows, Linux |

> **Spotify access tiers:** Personal-tier apps require the app owner to hold Spotify Premium and cap testing at 5 allowlisted users. Calling Business-only endpoints without KYB Business approval returns HTTP `403`.

## Quick start

### With `spotify_sdk` (Flutter — single auth, zero plumbing)

Authenticate once via `SpotifySdk.authorize(...)` and pass `SpotifySdk.accessTokenProvider` directly into `SpotifyPersonalWebApi`:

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
    // Automatic single-flight 401 refresh & 429 Retry-After backoff on every call.
    print('Devices: ${devicesResponse?.devices.length ?? 0}, saved: $savedFlags');
  } finally {
    api.close();
  }
}
```

### Standalone pure Dart (CLI, desktop, server)

Pair with `SpotifyAuthClient` from [`spotify_sdk_auth`](https://pub.dev/packages/spotify_sdk_auth) or any custom `SpotifyAccessTokenProvider`:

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

`SpotifyPersonalWebApi` exposes 12 lazily-initialized modular clients covering all 46 Personal paths (`albums`, `artists`, `audiobooks`, `chapters`, `episodes`, `library`, `player`, `playlists`, `search`, `shows`, `tracks`, `users`). You can also share a single `SpotifyWebApiHttpClient` across facades:

```dart
final httpClient = SpotifyWebApiHttpClient(
  tokenProvider: SpotifySdk.accessTokenProvider,
  maxRateLimitRetries: 3,
  maxRetryWait: const Duration(seconds: 30),
);

final api = SpotifyPersonalWebApi.withClient(httpClient);
final queue = await api.player.getQueue();
```

### Business-tier domain clients (`SpotifyBusinessWebApi`)

Apps with KYB Business access opt in via `package:spotify_sdk_web_api/business.dart` to unlock all 70 paths (`categories`, `genres`, `markets`, recommendations, audio features/analysis, related artists, top tracks, user profiles, and legacy per-type library mutations):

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

### Modular tree-shakeable imports (`player.dart`, `library.dart`)

For Web/WASM plugins or lean apps that only call playback and library endpoints:

```dart
import 'package:spotify_sdk_web_api/library.dart';
import 'package:spotify_sdk_web_api/player.dart';

final client = SpotifyWebApiHttpClient(tokenProvider: tokenProvider);
final player = PlayerApi(client, baseUrl: SpotifyWebApiHttpClient.defaultBaseUri);
final library = LibraryApi(client, baseUrl: SpotifyWebApiHttpClient.defaultBaseUri);

await player.pauseAUsersPlayback();
await library.saveLibraryItems(uris: 'spotify:track:58kNJana4w5BIjlZE2wq5m');
```

### Standalone `SpotifyWebApiHttpClient` (`transport.dart`)

Need only the authenticated `http.BaseClient` without generated endpoint clients or DTO models? Import `package:spotify_sdk_web_api/transport.dart` to get automatic `Authorization: Bearer` injection, single-flight `401` refresh, `429` `Retry-After` backoff, and typed `SpotifyException` mapping:

```dart
import 'dart:convert';
import 'package:spotify_sdk_web_api/transport.dart';

Future<Map<String, dynamic>> fetchCurrentUserRaw(
  SpotifyAccessTokenProvider tokenProvider,
) async {
  final client = SpotifyWebApiHttpClient(
    tokenProvider: tokenProvider,
    maxRateLimitRetries: 3,
    maxRetryWait: const Duration(seconds: 30),
  );
  try {
    final response = await client.get(Uri.https('api.spotify.com', '/v1/me'));
    return jsonDecode(response.body) as Map<String, dynamic>;
  } finally {
    client.close();
  }
}
```

### Zero-lock-in adapter for existing `package:spotify` users

If your app already uses the community [`spotify`](https://pub.dev/packages/spotify) package, you can keep its existing models and endpoints while sharing `SpotifySdk`'s PKCE session, single-flight `401` refresh, and `429` backoff via `SpotifyWebApiHttpClient`:

```dart
import 'package:oauth2/oauth2.dart' as oauth2;
import 'package:spotify/spotify.dart' as community_spotify;
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_web_api/transport.dart';

final transport = SpotifyWebApiHttpClient(
  tokenProvider: SpotifySdk.accessTokenProvider,
  throwOnError: false, // Let package:spotify parse non-401/429 HTTP errors.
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

Use `SpotifyPage.fetch` (offset-based) or `SpotifyCursorPage.fetch` (cursor-based) with `.next()`, `.pages()`, or lazy `.all()` streams that stop fetching immediately when cancelled (e.g. `.take(50)`):

```dart
final firstPage = await SpotifyPage.fetch<Map<String, dynamic>>(
  client: httpClient,
  uri: Uri.https('api.spotify.com', '/v1/me/tracks', {'limit': '20'}),
  itemFromJson: (json) => json,
);

await for (final savedTrack in firstPage.all().take(50)) {
  print(savedTrack['track']);
}
```

### Typed error handling & rate-limit policy

`SpotifyWebApiHttpClient` delegates HTTP error parsing to `SpotifyException.fromHttpResponse(...)` from `spotify_sdk_auth`:

- **HTTP `401`:** triggers a single-flight `tokenProvider.getValidAccessToken(forceRefresh: true)` and retries the request once (guarded against infinite loops).
- **HTTP `429` short-term rate limit:** sleeps for `Retry-After` and retries up to `maxRateLimitRetries` / `maxRetryWait`, then throws `SpotifyRateLimitException`.
- **HTTP `429` with `"reason": "QUOTA_EXCEEDED"`:** throws `SpotifyQuotaExceededException` immediately without waiting or retrying.
- **HTTP `403`:** maps `PREMIUM_REQUIRED` to `SpotifyPremiumRequiredException` and player restriction codes (like `VOLUME_CONTROL_DISALLOW`) to `SpotifyPlaybackException`.

```dart
try {
  await api.player.startAUsersPlayback();
} on SpotifyQuotaExceededException catch (e) {
  // Rolling app quota exhausted — surface actionable guidance; do not tight-loop.
  print('${e.guidance} (retryAfter: ${e.retryAfter})');
} on SpotifyRateLimitException catch (e) {
  // Short-term rate limit exceeded configured retry budget.
  print('Rate limited, retry after: ${e.retryAfter}');
} on SpotifyPremiumRequiredException {
  // Playback control requires Spotify Premium.
} on SpotifyAuthenticationException catch (e) {
  // Re-run authorize() if code == 'invalid_grant' or token is non-refreshable.
}
```

## OpenAPI codegen and drift sync

Generated clients and models are built **100% offline** from checked-in official Spotify OpenAPI 3.0.3 YAML snapshots using `swagger_parser` (`http_client: http`, `serializer: json_serializable`) + `build_runner`:

- Refresh official Spotify specs: `melos run fetch:web_api_specs`
- Regenerate Dart clients and models offline: `melos run generate:web_api` (also invoked by `melos run generate:all`)
- Automated weekly drift detection: `.github/workflows/openapi-sync.yml` fetches upstream specs on a weekly schedule, regenerates, verifies formatting/analysis/tests, and opens a PR whenever Spotify updates its schema.

## Troubleshooting

<details>
<summary><strong>Common troubleshooting fixes</strong></summary>

| Symptom | Fix |
|---|---|
| HTTP `403` on Business endpoints (`categories`, `markets`, `recommendations`, `audio-features`) | Business-only endpoints require Spotify KYB Business approval. Use `SpotifyPersonalWebApi` for Personal-tier apps. |
| `SpotifyQuotaExceededException` (`QUOTA_EXCEEDED`) | Your app's rolling Spotify Web API quota is exhausted. Never tight-loop retries; reduce polling and rely on local SDK streams where possible. |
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

- **Roadmap:** Follow the [5.x roadmap (#302)](https://github.com/brim-borium/spotify_sdk/issues/302).
- **Support:** File bugs or feature requests on [GitHub Issues](https://github.com/brim-borium/spotify_sdk/issues).
- **Contributing:** Read [CONTRIBUTING.md](https://github.com/brim-borium/spotify_sdk/blob/main/CONTRIBUTING.md) before submitting a pull request.

## License

Licensed under the [Apache License 2.0](https://github.com/brim-borium/spotify_sdk/blob/main/LICENSE).
