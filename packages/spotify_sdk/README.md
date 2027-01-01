# spotify_sdk

<p align="center">
  <a href="https://pub.dev/packages/spotify_sdk"><img src="https://img.shields.io/pub/v/spotify_sdk.svg" alt="pub.dev"></a>
  <a href="https://github.com/brim-borium/spotify_sdk/actions/workflows/pull_request.yml"><img src="https://github.com/brim-borium/spotify_sdk/actions/workflows/pull_request.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/brim-borium/spotify_sdk"><img src="https://img.shields.io/github/stars/brim-borium/spotify_sdk?color=deeppink" alt="GitHub stars"></a>
  <a href="https://github.com/brim-borium/spotify_sdk/blob/main/LICENSE"><img src="https://img.shields.io/github/license/brim-borium/spotify_sdk?color=blue" alt="Apache-2.0 License"></a>
</p>

<p align="center">
  <strong>Connect Flutter apps to Spotify across Android, iOS, and Web.</strong><br>
  Serverless OAuth 2.0 PKCE auth, native App Remote &amp; Web Playback SDK controls, Spotify Connect devices/volume/queue, and opt-in auto-reconnect.
</p>

<p align="center">
  <a href="#installation">Installation</a> &middot;
  <a href="#quick-start">Quick start</a> &middot;
  <a href="#platform-setup">Platform setup</a> &middot;
  <a href="#usage">Usage</a> &middot;
  <a href="#upgrading-from-v4x-to-v500">Migration (v4 &rarr; v5)</a> &middot;
  <a href="#api-reference-and-troubleshooting">API &amp; troubleshooting</a> &middot;
  <a href="#packages">Packages</a>
</p>

---

> **Upgrading from v4.x?** v5.0.0 switches mobile auth to serverless PKCE (silent on iOS, `Type.CODE` + `RedirectUriReceiverActivity` on Android) and Pigeon native channels. Read the [v4.x to v5.0.0 migration guide](https://github.com/brim-borium/spotify_sdk/blob/main/docs/migration-v5.md) and the [v5.0.0 changelog](https://pub.dev/packages/spotify_sdk/changelog#500).

## At a glance

| Capability | Android | iOS | Web |
|---|---|---|---|
| Serverless OAuth 2.0 PKCE (`authorize`, auto-refresh, `clearAuth`) | Native SSO + Custom Tabs | Silent `ASWebAuthenticationSession` | Origin-checked popup |
| Playback & state streams (safe to subscribe before connect) | App Remote (Pigeon) | App Remote (Pigeon) | Web Playback SDK (WASM-ready) |
| Connect devices, transfer, volume & queue | Connect REST | Connect REST | Local JS + Connect REST |
| Native browse catalog (`ContentApi`) | Supported | Supported | Throws `SpotifyUnimplementedException` |
| Opt-in auto-reconnect & app-resume recovery | `ReconnectPolicy` | `ReconnectPolicy` | Built-in browser socket |

### Choosing the right flow

Spotify splits mobile capabilities across two independent sessions — **PKCE OAuth** (for Web API & Spotify Connect) and **App Remote IPC** (for local Spotify app playback & streams). See the [Architecture & Auth Flow Diagrams](https://github.com/brim-borium/spotify_sdk/blob/main/docs/auth-and-architecture.md) for visual sequence diagrams across Android, iOS, and Web.

```text
Your Flutter App
├── SpotifySdk.authorize()  ──► PKCE OAuth (accounts.spotify.com, refreshable)
│                               ├── Connect devices, transfer, volume*, queue, Web Player
│                               └── SpotifySdk.accessTokenProvider ──► SpotifyPersonalWebApi / SpotifyWebApiHttpClient
└── SpotifySdk.connectToSpotifyRemote()
                                ├── Android / iOS ──► Local Spotify App IPC (playback, library, ContentApi, streams)
                                └── Web           ──► Spotify Web Playback SDK (zero-quota local JS audio + streams)
```

| Flow | Status | Methods | What it controls |
|---|---|---|---|
| **PKCE OAuth** | **Recommended** | `authorize()`, `getValidAccessToken()`, `accessTokenProvider`, `clearAuth()` | Spotify Connect (`getAvailableDevices`, `transferPlayback`, `getVolume`, `setVolume`, `getQueue`), Web Playback SDK, and [`spotify_sdk_web_api`](https://pub.dev/packages/spotify_sdk_web_api) / custom Web API calls |
| **App Remote IPC** | **Recommended (mobile)** | `connectToSpotifyRemote()`, `disconnect()` | Local Spotify app playback (`play`, `pause`, `skip`, `seek`, `shuffle`, `repeat`, `library`, `getImage`, `ContentApi`) and live state streams |
| **Backend Token Swap** | **Advanced (optional)** | `getSwapToken()` | Confidential server-side architectures holding a `client_secret` (not needed for typical Flutter apps) |

> **Why mobile volume can return `VOLUME_CONTROL_DISALLOW`:** Spotify's App Remote SDK has no volume API, and Spotify's Connect Web API disallows remote volume changes (`supportsVolume == false`) on mobile phones because the OS owns hardware volume buttons. Remote `setVolume()` works on Connect speakers, TVs, desktops, and the Web Playback SDK (`supportsVolume == true`).

## Installation

```sh
flutter pub add spotify_sdk
```

| Target | Minimum requirement |
|---|---|
| Dart / Flutter | Dart `^3.14.0`, Flutter `>=3.50.0` |
| Android | `minSdk 21`, Java/Kotlin 17 (AAR & `android-auth:5.0.0` resolved automatically) |
| iOS | `iOS 13.0+` (`17.4+` for `https://` Universal Link callbacks), SwiftPM & CocoaPods |
| Web | [Spotify Premium](https://developer.spotify.com/personal/documentation/web-playback-sdk/tutorials/getting-started), WASM-compatible |

> **Spotify access tiers:** Personal-tier apps require the app owner to hold Spotify Premium and cap testing at 5 manually allowlisted users (others get HTTP `403`). Public or commercial apps require a registered business and KYB verification under Spotify's Business tier.

## Quick start

Finish the short [platform setup](#platform-setup) for your target, then authenticate and play with no backend token-swap server:

```dart
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:spotify_sdk/spotify_sdk.dart';

final token = await SpotifySdk.authorize(
  clientId: 'YOUR_CLIENT_ID',
  redirectUrl: 'spotify-sdk://auth', // Web: 'http://127.0.0.1:8080/callback.html'
);
await SpotifySdk.connectToSpotifyRemote(
  clientId: 'YOUR_CLIENT_ID',
  redirectUrl: 'spotify-sdk://auth',
  accessToken: kIsWeb ? token.accessToken : null,
);
await SpotifySdk.play(spotifyUri: 'spotify:track:58kNJana4w5BIjlZE2wq5m');
```

To persist refresh tokens across mobile restarts (Web already uses `localStorage`), plug in `CallbackSpotifyTokenStore` once at startup:

```dart
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:spotify_sdk/spotify_sdk.dart';

const storage = FlutterSecureStorage();
SpotifySdk.configureAuth(
  tokenStore: CallbackSpotifyTokenStore(
    onLoad: () async {
      final raw = await storage.read(key: 'spotify_token');
      return raw == null ? null : SpotifyToken.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    },
    onSave: (token) => storage.write(key: 'spotify_token', value: jsonEncode(token.toJson())),
    onClear: () => storage.delete(key: 'spotify_token'),
  ),
);
```

Explore the complete runnable demo in the [example app](https://github.com/brim-borium/spotify_sdk/tree/main/packages/spotify_sdk/example).

## Platform setup

Register your app in the [Spotify Developer Dashboard](https://developer.spotify.com/dashboard), then expand the target(s) you ship on:

<details>
<summary><strong>Android setup</strong> (package name, SHA-1, and <code>RedirectUriReceiverActivity</code>)</summary>

1. Add your package name, signing SHA-1 (`cd android && ./gradlew signingReport`), and Redirect URI in the [Spotify Developer Dashboard](https://developer.spotify.com/dashboard). See Spotify's [Android Getting Started guide](https://developer.spotify.com/personal/documentation/android/tutorials/getting-started).
2. Declare `com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity` inside `<application>` in `android/app/src/main/AndroidManifest.xml` (enforced at runtime by `android-auth:5.0.0`; legacy `manifestPlaceholders` are no longer supported):

```xml
<!-- Custom scheme without a path (e.g. spotify-sdk://auth): omit android:path* -->
<activity
    android:name="com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity"
    android:exported="true">
    <intent-filter>
        <action android:name="android.intent.action.VIEW" />
        <category android:name="android.intent.category.DEFAULT" />
        <category android:name="android.intent.category.BROWSABLE" />
        <data
            android:scheme="spotify-sdk"
            android:host="auth" />
    </intent-filter>
</activity>
```

For `https://` App Links (Android 12+), add `android:autoVerify="true"` on `<intent-filter>`, include `android:path`, and host `/.well-known/assetlinks.json`. Never set `android:autoVerify="true"` on custom schemes, and never add `android:path="/"` when your URI has no path.

No manual AAR download or `settings.gradle` edits are needed.

</details>

<details>
<summary><strong>iOS setup</strong> (<code>LSApplicationQueriesSchemes</code> and <code>CFBundleURLTypes</code>; zero <code>AppDelegate</code> edits)</summary>

1. Register your Bundle ID and Redirect URI in the [Spotify Developer Dashboard](https://developer.spotify.com/dashboard). See Spotify's [iOS Getting Started guide](https://developer.spotify.com/personal/documentation/ios/getting-started).
2. Add `LSApplicationQueriesSchemes` (within Apple's 50-scheme limit) and `CFBundleURLTypes` to `ios/Runner/Info.plist`:

```xml
<key>LSApplicationQueriesSchemes</key>
<array>
  <string>spotify</string>
</array>
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleURLName</key>
    <string>com.example.yourapp</string>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>spotify-sdk</string>
    </array>
  </dict>
</array>
```

No `AppDelegate.swift` or `SceneDelegate.swift` edits are required; `SpotifySdkPlugin` registers itself automatically. `authorize()` runs silently in `ASWebAuthenticationSession` (never starts playback); `https://` Universal Link callbacks require iOS 17.4+ and Associated Domains.

</details>

<details>
<summary><strong>Web setup</strong> (<code>127.0.0.1</code> loopback URI and same-origin <code>web/callback.html</code>)</summary>

1. Register your Redirect URI in the [Spotify Developer Dashboard](https://developer.spotify.com/dashboard). Spotify rejects `http://localhost`; use `http://127.0.0.1:8080/callback.html` locally and `https://` in production.
2. Add `web/callback.html` on the same origin as your app:

```html
<!DOCTYPE html>
<html>
  <head>
    <meta charset="UTF-8" />
    <title>Spotify OAuth Callback</title>
    <script>
      if (
        window.opener &&
        (window.location.search.includes('code=') ||
          window.location.search.includes('error='))
      ) {
        window.opener.postMessage(window.location.search, window.location.origin);
        window.close();
      } else if (window.opener) {
        window.close();
      }
    </script>
  </head>
  <body>
    <p>Completing Spotify authentication... You may close this window.</p>
  </body>
</html>
```

3. Run local dev on the matching loopback host: `flutter run -d chrome --web-hostname 127.0.0.1 --web-port 8080`. Do **not** define a stub `window.onSpotifyWebPlaybackSDKReady` in `web/index.html`; `spotify_sdk_web` (`WebPlaybackSession`) injects `spotify-player.js` automatically when connecting.

</details>

## Usage

### Auth, token refresh, and App Remote

```dart
// Refreshable PKCE token (omitting `scope` uses sensible playback + library defaults):
final SpotifyToken token = await SpotifySdk.authorize(
  clientId: 'YOUR_CLIENT_ID',
  redirectUrl: 'spotify-sdk://auth',
);

// Always obtain a valid bearer token (auto-refreshes with 60s leeway):
final String bearer = await SpotifySdk.getValidAccessToken();

// Sign out of PKCE auth on all platforms:
await SpotifySdk.clearAuth();
```

Spotify caps third-party PKCE refresh tokens at 180 days. If `getValidAccessToken()` receives `invalid_grant`, stale tokens are cleared automatically before throwing `SpotifyAuthenticationException(code: 'invalid_grant')`.

On iOS, passing `accessToken` to `connectToSpotifyRemote(...)` skips app-switching only while Spotify is already running; omit `accessToken` to wake a suspended or terminated Spotify app. For confidential backends using a Client Secret, use `SpotifySdk.getSwapToken(...)`.

### Connect devices, volume, queue, and mobile `ContentApi`

```dart
// Spotify Connect devices, transfer, volume (0.0..1.0), and queue (Android, iOS, Web):
final devices = await SpotifySdk.getAvailableDevices();
if (devices.isNotEmpty && devices.first.id != null) {
  await SpotifySdk.transferPlayback(devices.first.id!, play: true);
}
final volume = await SpotifySdk.getVolume();
await SpotifySdk.setVolume(0.75);
final queue = await SpotifySdk.getQueue();

// Native mobile ContentApi (Android & iOS; throws SpotifyUnimplementedException on Web):
final items = await SpotifySdk.getRecommendedContentItems(SpotifyContentType.defaultType);
if (items.isNotEmpty && items.first.hasChildren) {
  final children = await SpotifySdk.getChildrenOfContentItem(items.first);
  if (children.isNotEmpty) await SpotifySdk.playContentItem(children.first);
}
```

On Web, `SpotifySdk.setName('My Web Player')` renames the active browser playback device.

### Spotify Web API (`spotify_sdk_web_api`)

Add the first-party, pure-Dart [`spotify_sdk_web_api`](https://pub.dev/packages/spotify_sdk_web_api) package (`flutter pub add spotify_sdk_web_api`) to call Spotify's full Web API without duplicating OAuth flows or token plumbing. Pass `SpotifySdk.accessTokenProvider` directly — both packages can be imported together with no symbol collisions, and every request gets single-flight `401` refresh, automatic `429` `Retry-After` backoff, and immediate `SpotifyQuotaExceededException` handling:

```dart
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

Future<void> fetchWebApiData() async {
  // Personal-tier default (46 paths); KYB Business apps can opt into
  // `package:spotify_sdk_web_api/business.dart` (`SpotifyBusinessWebApi`).
  final api = SpotifyPersonalWebApi(
    tokenProvider: SpotifySdk.accessTokenProvider,
  );
  try {
    final profile = await api.users.getCurrentUsersProfile();
    final saved = await api.library.checkLibraryContains(
      uris: 'spotify:track:58kNJana4w5BIjlZE2wq5m',
    );
    print('Signed in as ${profile.displayName}, saved: $saved');
  } finally {
    api.close();
  }
}
```

For lightweight custom REST calls without generated DTOs, use `SpotifyWebApiHttpClient` from `package:spotify_sdk_web_api/transport.dart` directly:

```dart
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_web_api/transport.dart';

final client = SpotifyWebApiHttpClient(
  tokenProvider: SpotifySdk.accessTokenProvider,
);
try {
  final response = await client.get(Uri.https('api.spotify.com', '/v1/me'));
  print(response.body);
} finally {
  client.close();
}
```

<details>
<summary><strong>Zero-lock-in adapter for existing <code>package:spotify</code> users</strong></summary>

Already using the community [`spotify`](https://pub.dev/packages/spotify) package? Share `SpotifySdk.accessTokenProvider` through `SpotifyWebApiHttpClient` (`throwOnError: false` lets `package:spotify` keep its own non-`401`/`429` error handling) so you avoid duplicate login prompts while gaining single-flight `401` refresh and `429` backoff:

```dart
import 'package:oauth2/oauth2.dart' as oauth2;
import 'package:spotify/spotify.dart' as community_spotify;
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_web_api/transport.dart';

final transport = SpotifyWebApiHttpClient(
  tokenProvider: SpotifySdk.accessTokenProvider,
  throwOnError: false,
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

</details>

### Broadcast streams and opt-in auto-reconnect

All 5 streams (`subscribeConnectionStatus`, `subscribePlayerState`, `subscribePlayerContext`, `subscribeCapabilities`, `subscribeUserStatus`) are broadcast streams registered eagerly on startup, so you can listen before connecting. Pass an opt-in `ReconnectPolicy` on mobile for exponential-backoff retries and foreground resume:

```dart
SpotifySdk.subscribeConnectionStatus().listen(
  (status) {
    switch (status.state) {
      case SpotifyConnectionState.connecting:
      case SpotifyConnectionState.connected:
      case SpotifyConnectionState.reconnecting:
      case SpotifyConnectionState.disconnected:
        // Inspect status.state, status.reconnectAttempt, and status.errorCode
    }
  },
  onError: (Object error) {
    // Terminal mobile socket/app failures emit SpotifyConnectionException(code: 'spotifyConnectionTerminated')
  },
);

await SpotifySdk.connectToSpotifyRemote(
  clientId: 'YOUR_CLIENT_ID',
  redirectUrl: 'spotify-sdk://auth',
  reconnectPolicy: const ReconnectPolicy(maxRetries: 5, reconnectOnAppResume: true),
);
```

### Typed error handling

Every native and HTTP error maps to a typed `SpotifyException` subclass preserving `code`, `message`, `details`, and `cause`:

```dart
try {
  await SpotifySdk.getAvailableDevices();
} on SpotifyNotInstalledException {
  // Prompt user to install Spotify
} on SpotifyUserCancelledException {
  // User dismissed login
} on SpotifyPremiumRequiredException {
  // Feature requires Spotify Premium
} on SpotifyRetryableException catch (e) {
  // SpotifyRateLimitException or SpotifyQuotaExceededException: wait e.retryAfter
} on SpotifyAuthenticationException catch (e) {
  // Handle invalid_redirect_uri, invalid_grant (180-day cap), or 403 allowlist/scope
} on SpotifyException catch (e) {
  // Connection, playback, library, image, unimplemented, or general Spotify errors
}
```

## Upgrading from v4.x to v5.0.0

Key breaking changes since v4.5.0:

- **Single PKCE auth entry point (`authorize()`):** removed legacy `getAccessToken()` (which used implicit grant on Android and auto-playing `authorizeAndPlayURI` on iOS). Use `SpotifySdk.authorize()` + `getValidAccessToken()` + `clearAuth()`, and call `connectToSpotifyRemote(...)` explicitly for mobile App Remote IPC.
- **Removed deprecated v4 compatibility APIs:** removed the unused `spotifyUri` parameter from `getCapabilities()` and removed `SpotifyException.fromPlatformException()` (use `SpotifyPlatformExceptionMapper.fromPlatformException()` or `SpotifyException.fromErrorCode()`).
- **Android `Type.CODE` + `RedirectUriReceiverActivity`:** `android-auth:5.0.0` validates `com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity` at runtime (legacy `manifestPlaceholders` removed).
- **Strict redirect URI rules:** `http://localhost` throws `SpotifyAuthenticationException(code: 'invalid_redirect_uri')`; use `http://127.0.0.1:<port>/...` locally.
- **`subscribeConnectionStatus()` states and `onError`:** emits `connecting` immediately and emits `SpotifyConnectionException(code: 'spotifyConnectionTerminated')` on terminal mobile socket failures.
- **Web OAuth origin check:** `callback.html` must be same-origin and post to `window.location.origin` instead of `'*'`.
- **Pigeon bridge & `SpotifySdkPlatform`:** removed `MethodChannelSpotifySdk`, `PlatformChannelGateway`, and `platform_channels.dart`; added 14 methods and optional `reconnectPolicy` on `SpotifySdkPlatform`.

Read the full before/after guide in [docs/migration-v5.md](https://github.com/brim-borium/spotify_sdk/blob/main/docs/migration-v5.md) and the [v5.0.0 changelog](https://pub.dev/packages/spotify_sdk/changelog#500).

## API reference and troubleshooting

See [docs/api-matrix.md](https://github.com/brim-borium/spotify_sdk/blob/main/docs/api-matrix.md) for the complete 46-member platform capability matrix, full `SpotifyException` hierarchy, and official Spotify doc links.

<details>
<summary><strong>Common troubleshooting fixes</strong></summary>

| Symptom | Fix |
|---|---|
| Android `IllegalStateException` for `RedirectUriReceiverActivity` | Use `com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity` and omit `android:path*` when your redirect URI has no path. |
| `SpotifyAuthenticationException(code: 'invalid_redirect_uri')` | Replace `http://localhost` with `http://127.0.0.1:<port>/...`, `https://`, or a custom scheme. |
| iOS `Socket SO_ERROR` / `spotifyConnectionTerminated` | Spotify was suspended or terminated; reconnect without `accessToken` to wake it. |
| HTTP `403` on Connect devices, volume, or queue | Call `SpotifySdk.authorize(...)` first, confirm Spotify Premium, and allowlist the user in your Personal-tier Dashboard. |
| `SpotifyPlaybackException(code: 'VOLUME_CONTROL_DISALLOW')` | The active device (typically an Android/iOS phone) reports `supportsVolume == false` on Spotify Connect. Transfer playback to a Connect speaker, desktop, or Web player to control volume remotely. |
| `invalid_grant` from `getValidAccessToken()` | 180-day refresh-token cap expired or access revoked; stale tokens were cleared, so call `SpotifySdk.authorize(...)` again. |

</details>

## Packages

Flutter apps normally depend only on `spotify_sdk` (which re-exports `spotify_sdk_auth` types like `SpotifyToken`, `CallbackSpotifyTokenStore`, and `SpotifyException`):

| Package | Role | pub.dev |
|---|---|---|
| `spotify_sdk` | App-facing Flutter plugin (Android, iOS, Web) | [pub.dev](https://pub.dev/packages/spotify_sdk) |
| `spotify_sdk_auth` | Pure-Dart, WASM-compatible PKCE auth engine (also standalone for CLI/desktop/`http`/`dio`) | [pub.dev](https://pub.dev/packages/spotify_sdk_auth) |
| `spotify_sdk_web_api` | Pure-Dart, WASM-compatible OpenAPI Web API client (Personal & Business tiers) & HTTP transport | [pub.dev](https://pub.dev/packages/spotify_sdk_web_api) |
| `spotify_sdk_platform_interface` | Shared platform interface, Pigeon bridge, Connect client, models & exceptions | [pub.dev](https://pub.dev/packages/spotify_sdk_platform_interface) |
| `spotify_sdk_android` | Endorsed Android implementation | [pub.dev](https://pub.dev/packages/spotify_sdk_android) |
| `spotify_sdk_ios` | Endorsed iOS implementation | [pub.dev](https://pub.dev/packages/spotify_sdk_ios) |
| `spotify_sdk_web` | Endorsed Web implementation | [pub.dev](https://pub.dev/packages/spotify_sdk_web) |

## Roadmap, support, and contributing

- **Roadmap:** Follow the [5.x roadmap (#302)](https://github.com/brim-borium/spotify_sdk/issues/302) for upcoming milestones (Desktop support and Embeds).
- **Support:** File bugs or feature requests on [GitHub Issues](https://github.com/brim-borium/spotify_sdk/issues).
- **Contributing:** Pull requests are welcome. For public API changes, open an issue first to align on design, and read [CONTRIBUTING.md](https://github.com/brim-borium/spotify_sdk/blob/main/CONTRIBUTING.md) before submitting.

## License

Licensed under the [Apache License 2.0](https://github.com/brim-borium/spotify_sdk/blob/main/LICENSE).
