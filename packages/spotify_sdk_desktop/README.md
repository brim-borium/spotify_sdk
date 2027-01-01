# spotify_sdk_desktop

Pure-Dart federated desktop implementation (`macos`, `windows`, `linux`) of [`spotify_sdk`](https://pub.dev/packages/spotify_sdk) ([GitHub](https://github.com/brim-borium/spotify_sdk)) with zero native C++/Swift/Win32 code.

Uses [`spotify_sdk_auth`](https://pub.dev/packages/spotify_sdk_auth) (`SpotifyAuthClient` + `LoopbackOAuthAdapter`) for serverless PKCE authentication over `127.0.0.1` / `[::1]` ephemeral loopback ports, and [`spotify_sdk_web_api`](https://pub.dev/packages/spotify_sdk_web_api) (`PlayerApi` + `LibraryApi`) for Spotify Connect playback, devices, volume, queue, and unified library endpoints.

## Features

- **Pure-Dart federated plugin** implementing `SpotifySdkPlatform` (including `SpotifyAccessTokenProvider`) for macOS, Windows, and Linux via `dartPluginClass: SpotifySdkDesktop`.
- **Pluggable driver seam (`SpotifyDesktopDriver`)** so alternative desktop transports can be activated via `SpotifySdkDesktop.useDriver(...)` without cluttering core `SpotifySdk`.
- **Default `ConnectDesktopDriver`**:
  - Serverless OAuth 2.0 PKCE via `LoopbackOAuthAdapter` (`http://127.0.0.1:<port>/callback` or `http://[::1]:<port>/callback`, rejecting `http://localhost`) with a zero-dependency system browser launcher (`open` / `xdg-open` / `cmd /c start`, injectable for tests and custom apps).
  - Full Connect playback, devices (`getAvailableDevices`, `transferPlayback`), volume (`getVolume`, `setVolume`), queue (`getQueue`), and Personal-tier unified library (`/v1/me/library*`) with automatic single-flight `401` refresh and `429` `Retry-After` backoff.
  - Artwork loading from `https://i.scdn.co/image/...` and local Spotify desktop availability detection.
  - Mobile-parity `disconnect()` vs `clearAuth()`: `disconnect()` stops polling and emits `disconnected` without wiping persisted PKCE tokens, while `clearAuth()` clears cached and stored tokens.
- **All 5 eager broadcast streams** (safe to subscribe before `connectToSpotifyRemote()`):
  - `subscribePlayerState()` and `subscribePlayerContext()` powered by intelligent adaptive polling (`DesktopPollingConfig`) that slows/backs off when paused or idle (`204 No Content`), pauses when unobserved, respects `429 Retry-After`, and pauses immediately on `QUOTA_EXCEEDED`.
  - `subscribeConnectionStatus()` emitting deterministic 4-phase `SpotifyConnectionState` (`connecting`, `connected`, `reconnecting`, `disconnected`) + `reconnectAttempt`, honoring `ReconnectPolicy`.
  - `subscribeCapabilities()` derived from `/v1/me` `product` and HTTP `403 PREMIUM_REQUIRED`.
  - `subscribeUserStatus()` derived from auth and connection lifecycle transitions.

## Setup

### 1. Register a loopback redirect URI

Per Spotify's OAuth redirect URI rules, `http://localhost` is rejected with `SpotifyAuthenticationException(code: 'invalid_redirect_uri')`. Register an explicit loopback IP in the Spotify Developer Dashboard (for example `http://127.0.0.1:8080/callback`). During PKCE authorization, `LoopbackOAuthAdapter` binds an ephemeral port on `127.0.0.1` (or `[::1]`) by default, which Spotify accepts automatically for any registered loopback IP and path.

### 2. macOS sandbox entitlements

On macOS sandboxed apps, add both network client and server entitlements to `macos/Runner/DebugProfile.entitlements` and `macos/Runner/Release.entitlements` so the app can call Spotify's API and bind the local `127.0.0.1` PKCE callback listener:

```xml
<key>com.apple.security.network.client</key>
<true/>
<key>com.apple.security.network.server</key>
<true/>
```

### 3. Persist PKCE tokens and connect

```dart
import 'package:spotify_sdk_desktop/spotify_sdk_desktop.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

Future<void> connectOnDesktop(SpotifyTokenStore persistentStore) async {
  final desktop = SpotifySdkDesktop.useConnect(
    pollingConfig: const DesktopPollingConfig(
      playingInterval: Duration(seconds: 3),
      pausedInterval: Duration(seconds: 10),
      idleInterval: Duration(seconds: 20),
    ),
  );

  desktop.configureAuth(tokenStore: persistentStore);

  await desktop.connectToSpotifyRemote(
    clientId: 'YOUR_CLIENT_ID',
    redirectUrl: 'http://127.0.0.1:8080/callback',
    reconnectPolicy: const ReconnectPolicy(),
  );
}
```

## Platform boundaries

- **Spotify Premium** is required by Spotify for `/v1/me/player/*` Connect playback endpoints; Free accounts receive `SpotifyPremiumRequiredException` and `Capabilities(canPlayOnDemand: false)`.
- `getCrossFadeState()` returns `null`.
- Mobile App Remote `ContentApi` methods (`getRecommendedContentItems`, `getChildrenOfContentItem`, `playContentItem`), `setPodcastPlaybackSpeed`, and Web-only `setName` throw `SpotifyUnimplementedException`.
