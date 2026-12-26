# spotify_sdk

<p align="center">
<a href="https://pub.dev/packages/spotify_sdk"><img src="https://img.shields.io/pub/v/spotify_sdk.svg" alt="pub.dev"></a>
<a href="https://github.com/brim-borium/spotify_sdk"><img src="https://img.shields.io/github/stars/brim-borium/spotify_sdk?color=deeppink" alt="GitHub stars"></a>
<a href="https://github.com/brim-borium/spotify_sdk/blob/main/LICENSE"><img src="https://img.shields.io/github/license/brim-borium/spotify_sdk?color=blue" alt="License"></a>
</p>

---

Flutter plugin wrapping the native [Spotify iOS SDK](https://github.com/spotify/ios-sdk) and [Spotify Android SDK](https://github.com/spotify/android-sdk) alongside the [Spotify Web Playback SDK](https://developer.spotify.com/personal/documentation/web-playback-sdk) and Spotify Connect REST controls.

Authentication runs on [spotify_sdk_auth](https://pub.dev/packages/spotify_sdk_auth) using serverless OAuth 2.0 PKCE (`S256`) with automatic token refresh. Native Android and iOS channels are generated with Pigeon for compile-time type safety and eager broadcast stream registration.

> **Upgrading from v4.x?** See the [Migration guide (v4.x to v5.0.0)](#migration-guide-v4x-to-v500) below for breaking changes, Android `RedirectUriReceiverActivity` rules, iOS silent PKCE behavior, and before/after code snippets.

## Quick start

Add `spotify_sdk` to `pubspec.yaml`, finish the short [platform setup](#platform-setup) for your target, and start playing with no backend token-swap server:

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

Passing `accessToken: token.accessToken` on Web reuses the PKCE session so the browser does not open a second OAuth popup. Omitting `accessToken` on iOS lets `connectToSpotifyRemote` wake the Spotify app if it is not already running in the background. On Android, `connectToSpotifyRemote` manages App Remote IPC directly.

To persist refresh tokens across app restarts on mobile (Web already persists to `localStorage`), plug in `CallbackSpotifyTokenStore` once at startup in under 10 lines:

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

See the full runnable demo in the [example app](https://github.com/brim-borium/spotify_sdk/tree/main/packages/spotify_sdk/example).

## Platform setup

> **Spotify access tiers (Developer Policy):** Spotify separates apps into **Personal** and **Business** tiers. Personal-tier apps require the app owner to hold Spotify Premium and allow up to 5 manually allowlisted users (non-allowlisted users receive HTTP `403`). Public or commercial apps require a registered business and KYB verification under the Business tier.

### Android

Requirements: `minSdk 21`, Java/Kotlin 17.

1. **Register your app** in the [Spotify Developer Dashboard](https://developer.spotify.com/dashboard). Add your Android package name, signing certificate SHA-1 (`cd android && ./gradlew signingReport`), and Redirect URI. See the [Spotify Android Getting Started guide](https://developer.spotify.com/personal/documentation/android/tutorials/getting-started) for dashboard details.
2. **Declare `RedirectUriReceiverActivity`** inside `<application>` in `android/app/src/main/AndroidManifest.xml`. Spotify Auth SDK `5.0.0` checks for this `<intent-filter>` at runtime before starting login, even when the Spotify app is installed.

Custom URL scheme without a path (for example `spotify-sdk://auth`, omit all `android:path*` attributes):

```xml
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

HTTPS App Link (for example `https://example.com/spotify/callback`):

```xml
<activity
    android:name="com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity"
    android:exported="true">
    <!-- Use android:autoVerify="true" only for https:// App Links, never custom schemes -->
    <intent-filter android:autoVerify="true">
        <action android:name="android.intent.action.VIEW" />
        <category android:name="android.intent.category.DEFAULT" />
        <category android:name="android.intent.category.BROWSABLE" />
        <data
            android:scheme="https"
            android:host="example.com"
            android:path="/spotify/callback" />
    </intent-filter>
</activity>
```

> **Android manifest rules (`android-auth:5.0.0`):**
> - Use the exact class name `com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity` (note `.browser.`). The legacy `manifestPlaceholders` (`redirectSchemeName`, `redirectHostName`, `redirectPathPattern`) in `app/build.gradle` no longer work in `android-auth:5.0.0`.
> - If your redirect URI has no path (`spotify-sdk://auth`), do not add `android:path="/"` or `android:pathPattern="/.*"`. Android fails to match the empty path and `android-auth:5.0.0` throws an `IllegalStateException`. When your URI has a path, prefer `android:path` or `android:pathPrefix`.
> - For `https://` App Links on Android 12+, set `android:autoVerify="true"` and host `https://<host>/.well-known/assetlinks.json`. Never set `android:autoVerify="true"` on custom schemes.

3. **No manual AAR download:** The plugin downloads and wires the `spotify-app-remote` (`0.8.0`) AAR and Maven Central `com.spotify.android:auth:5.0.0` automatically during Gradle builds. You do not need to edit `settings.gradle`.

### iOS

Requirements: **iOS 13.0+** (or **iOS 17.4+** for `https://` Universal Link PKCE callbacks). Both **Swift Package Manager** and **CocoaPods** are supported.

1. **Register your app** in the [Spotify Developer Dashboard](https://developer.spotify.com/dashboard) with your Bundle ID and Redirect URI. See the [Spotify iOS Getting Started guide](https://developer.spotify.com/personal/documentation/ios/getting-started).
2. **Update `ios/Runner/Info.plist`** with `LSApplicationQueriesSchemes` (for Spotify app detection) and `CFBundleURLTypes` (for custom-scheme callbacks in `connectToSpotifyRemote`, `authorize`, and `getSwapToken`):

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

3. **No `AppDelegate` or `SceneDelegate` edits needed:** `SpotifySdkPlugin` registers itself as both a Flutter application lifecycle delegate and a `UIWindowSceneDelegate` automatically.

> **iOS notes:**
> - `SpotifySdk.authorize(...)` and `SpotifySdk.getAccessToken(...)` use `ASWebAuthenticationSession` with PKCE (`S256`). They never launch Spotify or start audio playback. Custom URL schemes work on iOS 13.0+; `https://` Universal Link callbacks require iOS 17.4+ and the Associated Domains entitlement.
> - Keep `spotify` inside Apple's 50-entry limit for `LSApplicationQueriesSchemes`. If `spotify` is missing, `isSpotifyInstalled()` returns `false` and App Remote launch failures report `authorizationFailed` (`SpotifyAuthenticationException`) instead of `SpotifyNotInstalledException`.

### Web

Requirements: [Spotify Premium](https://developer.spotify.com/personal/documentation/web-playback-sdk/tutorials/getting-started) for the Web Playback SDK.

1. **Register your redirect URI** in the [Spotify Developer Dashboard](https://developer.spotify.com/dashboard). Spotify rejects `http://localhost`; use an explicit loopback IP such as `http://127.0.0.1:8080/callback.html` for local development and `https://` in production.
2. **Add `web/callback.html`** to receive the OAuth popup redirect and post the query string back to the opener on the same origin:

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

3. **Let the plugin load `spotify-player.js`:** `WebSdkLoader` injects `https://sdk.scdn.co/spotify-player.js` automatically on first connection. Do **not** define a stub `window.onSpotifyWebPlaybackSDKReady = () => {}` in `web/index.html`, because doing so makes the loader think the SDK has already finished loading.

Run local development on the matching loopback host and port:

```sh
flutter run -d chrome --web-hostname 127.0.0.1 --web-port 8080
```

Library calls (`addToLibrary`, `removeFromLibrary`, `getLibraryState`) use Spotify's unified `/v1/me/library` endpoints with full Spotify URIs (`spotify:<type>:<id>`), which work on Spotify Personal-tier apps.

## Usage guide

### Serverless PKCE authentication

`SpotifySdk.authorize(...)` performs OAuth 2.0 Authorization Code with PKCE (`S256`) across Android, iOS, and Web without a backend server or Client Secret, returning a refreshable `SpotifyToken`:

```dart
final SpotifyToken token = await SpotifySdk.authorize(
  clientId: 'YOUR_CLIENT_ID',
  redirectUrl: 'spotify-sdk://auth',
  // Optional: omitting `scope` requests sensible playback + library defaults.
  // Pass `scope: ''` to omit the OAuth scope parameter completely.
  scope: 'app-remote-control user-read-playback-state '
      'user-modify-playback-state user-read-currently-playing',
  showDialog: false,
  prefersEphemeralSession: false, // iOS ASWebAuthenticationSession only
);

// Later, get a valid bearer token (auto-refreshes with a 60s safety margin):
final String bearerToken = await SpotifySdk.getValidAccessToken();

// Sign out of PKCE auth (clears cached and stored tokens on all platforms):
await SpotifySdk.clearAuth();
```

- **Android:** Uses `AuthorizationResponse.Type.CODE` + `PKCEInformation.sha256` in `android-auth:5.0.0`, keeping one-tap native Spotify app SSO when Spotify is installed (falling back to Custom Tabs/browser otherwise) and exchanging the code client-side.
- **iOS:** Uses silent `ASWebAuthenticationSession` without calling `authorizeAndPlayURI`.
- **Web:** Uses a browser popup with origin-checked `postMessage` and `localStorage` persistence.
- **180-day refresh-token cap:** Spotify caps third-party PKCE refresh tokens at 180 days from initial user authorization (not extended on refresh). If `getValidAccessToken()` receives `invalid_grant`, stale tokens are cleared automatically before throwing `SpotifyAuthenticationException(code: 'invalid_grant')` so your app can prompt `SpotifySdk.authorize(...)` again.

If you only need the bearer token string, `SpotifySdk.getAccessToken(...)` delegates directly to `SpotifySdk.authorize(...)`.

### App Remote connection vs. PKCE tokens

- **Android:** `connectToSpotifyRemote(...)` manages local App Remote IPC independently from PKCE tokens.
- **iOS:** `authorize(...)` and `getAccessToken(...)` never connect `SPTAppRemote`. Call `connectToSpotifyRemote(...)` explicitly when you need local App Remote IPC control. Passing a PKCE `accessToken` (with the `app-remote-control` scope) connects without app-switching **only when Spotify is already running in the background**; waking a suspended or terminated Spotify app requires calling `connectToSpotifyRemote(...)` without `accessToken`, which invokes `authorizeAndPlayURI`.
- **Web:** Passing `accessToken: token.accessToken` from `authorize(...)` skips a second OAuth popup while keeping automatic refresh active. Passing an externally obtained `accessToken` also works directly with the Web Playback SDK.

### Subscribing to streams

All 5 event streams are broadcast streams registered eagerly on engine attach. You can subscribe before calling `connectToSpotifyRemote(...)`:

```dart
SpotifySdk.subscribePlayerState().listen((state) { /* ... */ });
SpotifySdk.subscribePlayerContext().listen((ctx) { /* ... */ });
SpotifySdk.subscribeCapabilities().listen((caps) { /* ... */ });
SpotifySdk.subscribeUserStatus().listen((user) { /* ... */ });
```

### Auto-reconnect and lifecycle resilience (opt-in)

Mobile App Remote sessions can drop after ~10 minutes of inactivity or background suspension. Pass an opt-in `ReconnectPolicy` to `connectToSpotifyRemote(...)` (or call `SpotifySdk.configureReconnectPolicy(...)`) to recover automatically with exponential backoff and foreground resume while failing fast on terminal errors (such as iOS `Socket SO_ERROR` when Spotify is terminated):

```dart
SpotifySdk.subscribeConnectionStatus().listen(
  (status) {
    switch (status.state) {
      case SpotifyConnectionState.connecting:
        // Initial handshake in progress
      case SpotifyConnectionState.connected:
        // Active session
      case SpotifyConnectionState.reconnecting:
        // Retry attempt status.reconnectAttempt in progress
      case SpotifyConnectionState.disconnected:
        // Disconnected (inspect status.hasError() / status.errorCode)
    }
  },
  onError: (Object error) {
    if (error is SpotifyConnectionException &&
        error.code == 'spotifyConnectionTerminated') {
      // Terminal socket/app error: retries stopped. Prompt user to reconnect.
    }
  },
);

await SpotifySdk.connectToSpotifyRemote(
  clientId: 'YOUR_CLIENT_ID',
  redirectUrl: 'spotify-sdk://auth',
  reconnectPolicy: const ReconnectPolicy(
    maxRetries: 5,
    initialDelay: Duration(seconds: 1),
    maxDelay: Duration(seconds: 30),
    reconnectOnAppResume: true,
  ),
);

// Turn off auto-reconnect at any time:
SpotifySdk.configureReconnectPolicy(ReconnectPolicy.disabled);
```

Always attach an `onError` callback to `subscribeConnectionStatus()`: terminal mobile socket/app failures emit both a `disconnected` status and a `SpotifyConnectionException` stream error.

### Volume, Connect devices, transfer, and queue

Once authorized via `SpotifySdk.authorize(...)` (`user-read-playback-state`, `user-modify-playback-state`, `user-read-currently-playing`), these controls work across Android, iOS, and Web:

```dart
final List<SpotifyDevice> devices = await SpotifySdk.getAvailableDevices();
if (devices.isNotEmpty && devices.first.id != null) {
  await SpotifySdk.transferPlayback(devices.first.id!, play: true);
}

final double? currentVolume = await SpotifySdk.getVolume();
await SpotifySdk.setVolume(0.75);

final PlaybackQueue queue = await SpotifySdk.getQueue();
```

On Web, `getVolume()` and `setVolume(...)` target the local `Spotify.Player` when local playback is active (falling back to Spotify Connect REST for remote devices), and `SpotifySdk.setName('My Web Player')` renames the active browser device.

### Native mobile ContentApi (Android and iOS)

Browse Spotify's recommended feeds and drill into container items via native App Remote (`SpotifyAppRemote.contentApi` on Android, `SPTAppRemoteContentAPI` on iOS):

```dart
final List<ContentItem> recommended =
    await SpotifySdk.getRecommendedContentItems(SpotifyContentType.defaultType);

final ContentItem first = recommended.first;
if (first.hasChildren) {
  final List<ContentItem> children =
      await SpotifySdk.getChildrenOfContentItem(first, limit: 25, offset: 0);
  if (children.isNotEmpty) {
    await SpotifySdk.playContentItem(children.first);
  }
} else if (first.playable) {
  await SpotifySdk.playContentItem(first);
}
```

Calling ContentApi methods on Web throws `SpotifyUnimplementedException`.

### Token swap and utilities

If your backend exchanges authorization codes with a Client Secret, call `getSwapToken(...)` (non-PKCE `Type.CODE` on Android, `SPTSessionManager` on iOS):

```dart
final authorizationCode = await SpotifySdk.getSwapToken(
  clientId: 'YOUR_CLIENT_ID',
  redirectUrl: 'YOUR_REDIRECT_URL',
  scope: 'app-remote-control,user-modify-playback-state',
);

final isInstalled = await SpotifySdk.isSpotifyInstalled();
```

### Error handling

Every platform translates native and HTTP errors into typed `SpotifyException` subclasses (preserving `code`, `message`, `details`, and `cause`):

```dart
try {
  await SpotifySdk.getAvailableDevices();
} on SpotifyNotInstalledException catch (e) {
  // Spotify app is not installed on mobile
} on SpotifyUserCancelledException catch (e) {
  // User dismissed or denied login
} on SpotifyPremiumRequiredException catch (e) {
  // Playback/Connect control requires Spotify Premium
} on SpotifyRateLimitException catch (e) {
  // Short-term HTTP 429 burst limit: wait e.retryAfter before retrying
} on SpotifyQuotaExceededException catch (e) {
  // Rolling app quota exhausted (HTTP 429 QUOTA_EXCEEDED): back off e.retryAfter
} on SpotifyRetryableException catch (e) {
  // Common base class for rate-limit and quota exceptions exposing e.retryAfter
} on SpotifyAuthenticationException catch (e) {
  // Invalid credentials, invalid_redirect_uri, invalid_grant (180-day cap), or 403 allowlist/scope
} on SpotifyConnectionException catch (e) {
  // App Remote / Web Playback SDK connection errors (including spotifyConnectionTerminated)
} on SpotifyPlaybackException catch (e) {
  // Playback, seek, or volume errors
} on SpotifyLibraryException catch (e) {
  // Library add/remove/state errors
} on SpotifyImageException catch (e) {
  // Artwork fetch errors
} on SpotifyUnimplementedException catch (e) {
  // API not supported on this platform (e.g. ContentApi on Web, setName on mobile)
} on SpotifyGeneralException catch (e) {
  // Unclassified Spotify errors
} on SpotifyException catch (e) {
  // Catch-all for any Spotify SDK error
}
```

## API capability matrix

Legend: `✔` supported, `⚠️` platform caveat (see notes), `➖` no-op / returns `null`, `❌` throws `SpotifyUnimplementedException`.

### Auth, session, and lifecycle

| Method / Stream | Android | iOS | Web | Notes |
|---|---|---|---|---|
| `configureAuth` | ✔ | ✔ | ✔ | Mobile defaults to `InMemorySpotifyTokenStore`; Web defaults to `BrowserAuthStorage` (`localStorage`). |
| `authorize` | ✔ | ✔ | ✔ | Serverless PKCE (`S256`). Android uses native SSO + Custom Tabs; iOS uses silent `ASWebAuthenticationSession`; Web uses popup. |
| `getValidAccessToken` | ✔ | ✔ | ✔ | Single-flight refresh lock (60s leeway). Auto-clears token on `invalid_grant`. |
| `clearAuth` | ✔ | ✔ | ✔ | Clears cached and persisted PKCE tokens without tearing down mobile App Remote IPC. |
| `getAccessToken` | ✔ | ✔ | ✔ | Delegates to `authorize` and returns `token.accessToken` (`spotifyUri` and `asRadio` are deprecated and ignored). |
| `getSwapToken` | ✔ | ✔ | ⚠️ | Returns raw auth code on Android and iOS. On Web, ignores `tokenSwapUrl` and returns a PKCE access token. |
| `connectToSpotifyRemote` | ✔ | ✔ | ✔ | Supports opt-in `reconnectPolicy` on Android/iOS; `playerName` on Web; `spotifyUri`/`asRadio` on iOS. |
| `configureReconnectPolicy` | ✔ | ✔ | ➖ | Runtime backoff/resume policy on Android/iOS; no-op on Web. |
| `isSpotifyInstalled` | ✔ | ✔ | ⚠️ | Checks native app on Android/iOS (requires `LSApplicationQueriesSchemes` on iOS). On Web, returns whether `spotify-player.js` is loaded. |
| `disconnect` | ✔ | ✔ | ✔ | Tears down remote session. On Android/iOS, keeps PKCE tokens (call `clearAuth()` to sign out); on Web, also clears PKCE tokens. |
| `subscribeConnectionStatus` | ✔ | ✔ | ✔ | Eager broadcast stream. Mobile emits all 4 `SpotifyConnectionState` phases and terminal `SpotifyConnectionException` stream errors. |

### Player API

Native reference: [Android PlayerApi](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/PlayerApi.html).

| Method / Stream | Android | iOS | Web | Notes |
|---|---|---|---|---|
| `getCrossFadeState` | ✔ | ✔ | ➖ | Always returns `null` on Web. |
| `getPlayerState` | ✔ | ✔ | ✔ | Returns cached player state on Web. |
| `getQueue` | ✔ | ✔ | ✔ | Connect REST `GET /v1/me/player/queue` (requires PKCE session). |
| `getVolume` | ✔ | ✔ | ✔ | Local Web Playback SDK on Web (with Connect fallback); Connect REST on mobile (requires PKCE session). |
| `setVolume` | ✔ | ✔ | ✔ | `0.0`..`1.0`. Local JS interop on Web or Connect REST `PUT /v1/me/player/volume` (requires PKCE session on mobile). |
| `play` | ✔ | ✔ | ✔ | `asRadio` is iOS-only (ignored on Android and Web). |
| `pause` / `resume` | ✔ | ✔ | ✔ | Native `playerApi` on mobile; Connect REST on Web. |
| `queue` | ✔ | ✔ | ✔ | Native `playerApi` on mobile; `POST /v1/me/player/queue` on Web. |
| `skipNext` / `skipPrevious` | ✔ | ✔ | ✔ | Native `playerApi` on mobile; Connect REST on Web. |
| `skipToIndex` | ✔ | ✔ | ✔ | Native `playerApi` on mobile; `PUT /v1/me/player/play` with offset on Web. |
| `seekTo` / `seekToRelativePosition` | ✔ | ✔ | ✔ | Native on Android; relative seek calculated from `PlayerState` on iOS/Web. |
| `setPodcastPlaybackSpeed` | ✔ | ✔ | ➖ | 0.5x to 3.0x on Android/iOS; silent no-op on Web. |
| `setShuffle` / `toggleShuffle` | ✔ | ✔ | ✔ | Native on mobile; Connect REST on Web. |
| `setRepeatMode` / `toggleRepeat` | ✔ | ✔ | ✔ | Native on mobile; Connect REST on Web. |
| `subscribePlayerState` | ✔ | ✔ | ✔ | Eager broadcast stream on all platforms. |
| `subscribePlayerContext` | ✔ | ✔ | ✔ | Eager broadcast stream on all platforms (`subtitle` mirrors `title` on iOS). |

On Web, calling `play` before user interaction can trigger browser autoplay restrictions. The SDK ignores the initial autoplay error so you can bind `play` or `resume` to a button tap. See the [Web Playback SDK autoplay reference](https://developer.spotify.com/personal/documentation/web-playback-sdk/reference#autoplay_failed).

### Connect, user, images, and content APIs

Native references: [ConnectApi](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/ConnectApi.html), [UserApi](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/UserApi.html), [ImagesApi](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/ImagesApi.html), [ContentApi](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/ContentApi.html).

| Method / Stream | Android | iOS | Web | Notes |
|---|---|---|---|---|
| `getAvailableDevices` | ✔ | ✔ | ✔ | Connect REST `GET /v1/me/player/devices` (requires PKCE session). |
| `transferPlayback` | ✔ | ✔ | ✔ | Connect REST `PUT /v1/me/player` (requires PKCE session). |
| `switchToLocalDevice` | ✔ | ❌ | ✔ | Throws `SpotifyUnimplementedException` on iOS; use `transferPlayback` instead. |
| `setName` | ❌ | ❌ | ✔ | Renames active Web Playback SDK device; throws `SpotifyUnimplementedException` on mobile. |
| `addToLibrary` / `removeFromLibrary` / `getLibraryState` | ✔ | ✔ | ✔ | Native `userApi` on mobile; unified `/v1/me/library` endpoints on Web. |
| `getCapabilities` | ✔ | ✔ | ⚠️ | `spotifyUri` parameter is deprecated and ignored. Web returns optimistic `true` until `Account Error`. |
| `subscribeCapabilities` | ✔ | ✔ | ⚠️ | Eager broadcast stream. Web emits `true` on connect and `false` on `Account Error`. |
| `subscribeUserStatus` | ✔ | ⚠️ | ⚠️ | Native `userApi` on Android; synthesized from connection/auth events on iOS and Web. |
| `getImage` | ✔ | ✔ | ✔ | `dimension` applies on Android/iOS and is ignored on Web. |
| `getRecommendedContentItems` | ✔ | ✔ | ❌ | Accepts `SpotifyContentType`. Throws `SpotifyUnimplementedException` on Web. |
| `getChildrenOfContentItem` | ✔ | ✔ | ❌ | Paginated via `limit`/`offset`. Throws `SpotifyUnimplementedException` on Web. |
| `playContentItem` | ✔ | ✔ | ❌ | Plays native `ContentItem`. Throws `SpotifyUnimplementedException` on Web. |

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Android `IllegalStateException` mentioning `RedirectUriReceiverActivity` | Missing `.browser.` package segment or `android:path="/"` set on an empty-path URI | Declare `com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity` and omit `android:path*` when the redirect URI has no path. |
| `SpotifyAuthenticationException(code: 'invalid_redirect_uri')` | Using `http://localhost` or non-loopback `http://` | Switch to `http://127.0.0.1:<port>/...`, `http://[::1]:<port>/...`, `https://`, or a custom app scheme. |
| iOS reports `authorizationFailed` instead of `SpotifyNotInstalledException` | `spotify` missing from `LSApplicationQueriesSchemes` (or past Apple's 50-scheme limit) | Add `<string>spotify</string>` near the top of `LSApplicationQueriesSchemes` in `Info.plist`. |
| iOS `Socket SO_ERROR` / `spotifyConnectionTerminated` | Spotify app was terminated or suspended in the background | Reconnect via `connectToSpotifyRemote(...)` without `accessToken` so iOS wakes Spotify via `authorizeAndPlayURI`. |
| HTTP `403` on `getAvailableDevices`, `getVolume`, `setVolume`, `transferPlayback`, or `getQueue` | Missing PKCE session/scopes, Free account, or user not allowlisted in Personal tier | Call `SpotifySdk.authorize(...)` first, verify the user is allowlisted in the Spotify Dashboard, and check for Spotify Premium. |
| `SpotifyAuthenticationException(code: 'invalid_grant')` from `getValidAccessToken()` | Spotify's 180-day refresh-token cap expired or user revoked access | Stale tokens were already cleared; call `SpotifySdk.authorize(...)` to re-authenticate. |
| Web `SpotifyAuthenticationException(code: 'popup_blocked')` | Browser blocked `window.open` | Call `SpotifySdk.authorize(...)` directly inside a user click/tap handler. |
| Web playback does not start automatically | Browser media autoplay policy | Trigger `play()` or `resume()` from a button click after connecting. |

## Migration guide (v4.x to v5.0.0)

Minimum requirements: **Dart `^3.14.0`**, **Flutter `>=3.50.0`**, **Android `minSdk 21`**, **iOS `13.0+`** (`17.4+` for HTTPS Universal Links).

### 1. Authentication (PKCE) and iOS App Remote decoupling

In v4.x, `getAccessToken` used implicit grant (`Type.TOKEN`) on Android and `SPTAppRemote.authorizeAndPlayURI` on iOS (launching Spotify and starting playback). In v5.0.0, `authorize` and `getAccessToken` run serverless PKCE (`S256`) and never connect App Remote. `spotifyUri` and `asRadio` on `getAccessToken` are deprecated and ignored.

Before (v4.x):

```dart
final token = await SpotifySdk.getAccessToken(
  clientId: clientId,
  redirectUrl: redirectUrl,
  spotifyUri: 'spotify:track:...', // launched Spotify on iOS
  asRadio: false,
  scope: 'app-remote-control,user-read-playback-state',
);
```

After (v5.0.0):

```dart
final SpotifyToken token = await SpotifySdk.authorize(
  clientId: clientId,
  redirectUrl: redirectUrl,
  scope: 'app-remote-control user-read-playback-state '
      'user-modify-playback-state user-read-currently-playing',
);
final String validAccessToken = await SpotifySdk.getValidAccessToken();

// Connect App Remote explicitly when local mobile playback IPC is needed:
await SpotifySdk.connectToSpotifyRemote(
  clientId: clientId,
  redirectUrl: redirectUrl,
  reconnectPolicy: const ReconnectPolicy(),
);
```

### 2. Android `RedirectUriReceiverActivity` and redirect URI validation

- `android-auth:5.0.0` validates `com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity` at runtime on every `authorize()` / `getAccessToken()` call. Remove legacy `manifestPlaceholders` from `app/build.gradle` and add the `<activity>` entry shown in [Android setup](#android).
- `http://localhost` redirect URIs are rejected across all platforms with `SpotifyAuthenticationException(code: 'invalid_redirect_uri')`. Replace `http://localhost:8080/...` with `http://127.0.0.1:8080/...` in both your Dashboard and code.

### 3. `ConnectionStatus` lifecycle and stream `onError`

In v5.0.0, `connectToSpotifyRemote` emits `SpotifyConnectionState.connecting` before the handshake finishes, and terminal mobile socket/app failures emit a `SpotifyConnectionException(code: 'spotifyConnectionTerminated')` error on `subscribeConnectionStatus()`.

Before (v4.x):

```dart
SpotifySdk.subscribeConnectionStatus().listen((status) {
  setConnected(status.connected);
});
```

After (v5.0.0):

```dart
SpotifySdk.subscribeConnectionStatus().listen(
  (status) {
    switch (status.state) {
      case SpotifyConnectionState.connecting:
        showConnecting();
      case SpotifyConnectionState.connected:
        showConnected();
      case SpotifyConnectionState.reconnecting:
        showReconnecting(attempt: status.reconnectAttempt);
      case SpotifyConnectionState.disconnected:
        showDisconnected(status.errorCode);
    }
  },
  onError: (Object error) {
    if (error is SpotifyConnectionException &&
        error.code == 'spotifyConnectionTerminated') {
      promptManualReconnect();
    }
  },
);
```

### 4. Custom `SpotifySdkPlatform` mocks and Pigeon bridge removals

PR #329 migrated Android and iOS channels to Pigeon and removed `MethodChannelSpotifySdk`, `PlatformChannelGateway`, `platform_channels.dart`, and `SpotifySdkPlugin.handleMethodCall`.

If your tests mock `SpotifySdkPlatform`:

- Extend `SpotifySdkPlatform` with `MockPlatformInterfaceMixin` (or inject fakes into `PigeonSpotifySdk` from `spotify_sdk_platform_interface`).
- Add the new optional `ReconnectPolicy? reconnectPolicy` parameter to any `connectToSpotifyRemote` override.
- Implement any of the new v5.0.0 methods exercised by your tests (`configureAuth`, `authorize`, `getValidAccessToken`, `clearAuth`, `configureReconnectPolicy`, `getAvailableDevices`, `transferPlayback`, `getVolume`, `setVolume`, `getQueue`, `getRecommendedContentItems`, `getChildrenOfContentItem`, `playContentItem`, `setName`).
- If you imported `SpotifyAuthSession` directly from `spotify_sdk_web`, `authorize(...)` now returns `Future<SpotifyToken>` instead of `Future<String>` and `getValidToken()` is deprecated in favor of `getValidAccessToken()`.

### 5. Pre-v4.x `spotify-auth` local AAR cleanup

If you are upgrading from an older v3.x/v4.x checkout that vendored `spotify-auth` locally, remove `':spotify-auth'` from `android/settings.gradle` and delete `android/spotify-auth/`.

## Federated packages

`spotify_sdk` is organized as a federated monorepo. Flutter apps normally depend only on `spotify_sdk` (which re-exports `spotify_sdk_auth` types such as `SpotifyToken`, `SpotifyTokenStore`, `CallbackSpotifyTokenStore`, and `SpotifyException`):

| Package | Purpose | pub.dev |
|---|---|---|
| `spotify_sdk` | App-facing Flutter plugin (Android, iOS, Web) | [pub.dev/packages/spotify_sdk](https://pub.dev/packages/spotify_sdk) |
| `spotify_sdk_auth` | Pure-Dart, WASM-compatible OAuth 2.0 PKCE engine (also usable standalone in CLI, desktop, or `http`/`dio` apps) | [pub.dev/packages/spotify_sdk_auth](https://pub.dev/packages/spotify_sdk_auth) |
| `spotify_sdk_platform_interface` | Shared platform interface, Pigeon bridge, Connect REST client, models, and exceptions | [pub.dev/packages/spotify_sdk_platform_interface](https://pub.dev/packages/spotify_sdk_platform_interface) |
| `spotify_sdk_android` | Endorsed Android implementation | [pub.dev/packages/spotify_sdk_android](https://pub.dev/packages/spotify_sdk_android) |
| `spotify_sdk_ios` | Endorsed iOS implementation | [pub.dev/packages/spotify_sdk_ios](https://pub.dev/packages/spotify_sdk_ios) |
| `spotify_sdk_web` | Endorsed Web implementation | [pub.dev/packages/spotify_sdk_web](https://pub.dev/packages/spotify_sdk_web) |

## Official Spotify docs

- [Spotify Android Auth Library](https://github.com/spotify/android-auth) and [Android Authorization Guide](https://developer.spotify.com/personal/documentation/android/tutorials/authorization)
- [Spotify Android App Remote Reference](https://spotify.github.io/android-sdk/app-remote-lib/docs/index.html)
- [Spotify iOS SDK](https://developer.spotify.com/personal/documentation/ios/getting-started)
- [Spotify Web Playback SDK](https://developer.spotify.com/personal/documentation/web-playback-sdk)
- [Spotify Web API](https://developer.spotify.com/personal/documentation/web-api)
