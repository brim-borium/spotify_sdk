# API capability matrix and troubleshooting

Complete cross-platform reference for all 46 public members (methods, getters, and streams) on `SpotifySdk`, verified against the Android (Kotlin), iOS (Swift), and Web (Dart/JS interop) implementations.

For visual flowcharts and sequence diagrams explaining which methods use App Remote IPC vs. Serverless PKCE OAuth vs. Connect REST, see the [Auth & Architecture Guide](auth-and-architecture.md).

Legend: `✔` supported, `⚠️` platform caveat (see notes), `➖` no-op or returns `null`, `❌` throws `SpotifyUnimplementedException`.

## Auth, session, and lifecycle

| Method / Stream | Android | iOS | Web | Notes |
|---|---|---|---|---|
| `configureAuth` | ✔ | ✔ | ✔ | Mobile defaults to `InMemorySpotifyTokenStore`; Web defaults to `BrowserSpotifyTokenStore` (`localStorage`). |
| `authorize` | ✔ | ✔ | ✔ | Serverless PKCE (`S256`). Android uses native SSO + Custom Tabs; iOS uses silent `ASWebAuthenticationSession`; Web uses popup. |
| `accessTokenProvider` | ✔ | ✔ | ✔ | Returns the active `SpotifyAccessTokenProvider` to pass directly into `SpotifyPersonalWebApi` / `SpotifyWebApiHttpClient` (`spotify_sdk_web_api`). |
| `getValidAccessToken` | ✔ | ✔ | ✔ | Single-flight refresh lock (60s leeway). Auto-clears token on `invalid_grant`. |
| `clearAuth` | ✔ | ✔ | ✔ | Clears cached and persisted PKCE tokens without tearing down mobile App Remote IPC. |
| `getSwapToken` | ✔ | ✔ | ⚠️ | Optional confidential-backend flow. Returns raw auth code on Android and iOS. On Web, ignores `tokenSwapUrl` and returns a PKCE access token. |
| `connectToSpotifyRemote` | ✔ | ✔ | ✔ | Supports opt-in `reconnectPolicy` on Android/iOS; `playerName` on Web; `spotifyUri`/`asRadio` on iOS. |
| `configureReconnectPolicy` | ✔ | ✔ | ➖ | Runtime backoff/resume policy on Android/iOS; no-op on Web. |
| `isSpotifyInstalled` | ✔ | ✔ | ⚠️ | Checks native app on Android/iOS (requires `LSApplicationQueriesSchemes` on iOS). On Web, returns whether `spotify-player.js` is loaded. |
| `disconnect` | ✔ | ✔ | ✔ | Tears down remote session. On Android/iOS, keeps PKCE tokens (call `clearAuth()` to sign out); on Web, also clears PKCE tokens. |
| `subscribeConnectionStatus` | ✔ | ✔ | ✔ | Eager broadcast stream. Mobile emits all 4 `SpotifyConnectionState` phases and terminal `SpotifyConnectionException` stream errors. |

## Player API

Native reference: [Android PlayerApi](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/PlayerApi.html).

| Method / Stream | Android | iOS | Web | Notes |
|---|---|---|---|---|
| `getCrossFadeState` | ✔ | ✔ | ➖ | Always returns `null` on Web. |
| `getPlayerState` | ✔ | ✔ | ✔ | Returns cached player state on Web. |
| `getQueue` | ✔ | ✔ | ✔ | Connect REST `GET /v1/me/player/queue` via `spotify_sdk_web_api` (`401` single-flight refresh & `429` backoff; requires PKCE session). |
| `getVolume` | ✔ | ✔ | ✔ | Zero-quota local Web Playback SDK on Web (with Connect fallback); Connect REST via `spotify_sdk_web_api` on mobile (requires PKCE session). |
| `setVolume` | ✔ | ✔ | ✔ | `0.0`..`1.0`. Zero-quota local JS interop on Web when targeting the local browser player, or Connect REST `PUT /v1/me/player/volume` via `spotify_sdk_web_api` (requires PKCE session on mobile; throws `SpotifyPlaybackException(code: 'VOLUME_CONTROL_DISALLOW')` if the active device reports `supportsVolume == false`, e.g. phones). |
| `play` | ✔ | ✔ | ✔ | `asRadio` is iOS-only (ignored on Android and Web). |
| `pause` / `resume` | ✔ | ✔ | ✔ | Native `playerApi` on mobile; zero-quota local JS SDK (`Spotify.Player`) on Web when browser playback is active, falling back to Connect REST via `PlayerApi` when remote. |
| `queue` | ✔ | ✔ | ✔ | Native `playerApi` on mobile; `POST /v1/me/player/queue` via `PlayerApi` on Web. |
| `skipNext` / `skipPrevious` | ✔ | ✔ | ✔ | Native `playerApi` on mobile; zero-quota local JS SDK (`Spotify.Player`) on Web when browser playback is active, falling back to Connect REST via `PlayerApi` when remote. |
| `skipToIndex` | ✔ | ✔ | ✔ | Native `playerApi` on mobile; `PUT /v1/me/player/play` with offset via `PlayerApi` on Web. |
| `seekTo` / `seekToRelativePosition` | ✔ | ✔ | ✔ | Native on Android; relative seek calculated from `PlayerState` on iOS/Web. Zero-quota local JS SDK (`Spotify.Player.seek`) on Web when browser playback is active, falling back to Connect REST when remote. |
| `setPodcastPlaybackSpeed` | ✔ | ✔ | ➖ | 0.5x to 3.0x on Android/iOS; silent no-op on Web. |
| `setShuffle` / `toggleShuffle` | ✔ | ✔ | ✔ | Native on mobile; Connect REST on Web. |
| `setRepeatMode` / `toggleRepeat` | ✔ | ✔ | ✔ | Native on mobile; Connect REST on Web. |
| `subscribePlayerState` | ✔ | ✔ | ✔ | Eager broadcast stream on all platforms. |
| `subscribePlayerContext` | ✔ | ✔ | ✔ | Eager broadcast stream on all platforms (`subtitle` mirrors `title` on iOS). |

On Web, calling `play` before user interaction can trigger browser autoplay restrictions. The SDK ignores the initial autoplay error so you can bind `play` or `resume` to a button tap. See the [Web Playback SDK autoplay reference](https://developer.spotify.com/personal/documentation/web-playback-sdk/reference#autoplay_failed).

## Connect, user, images, and content APIs

Native references: [ConnectApi](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/ConnectApi.html), [UserApi](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/UserApi.html), [ImagesApi](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/ImagesApi.html), [ContentApi](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/ContentApi.html).

| Method / Stream | Android | iOS | Web | Notes |
|---|---|---|---|---|
| `getAvailableDevices` | ✔ | ✔ | ✔ | Connect REST `GET /v1/me/player/devices` via `spotify_sdk_web_api` (`401` single-flight refresh & `429` backoff; requires PKCE session). |
| `transferPlayback` | ✔ | ✔ | ✔ | Connect REST `PUT /v1/me/player` via `spotify_sdk_web_api` (`401` single-flight refresh & `429` backoff; requires PKCE session). |
| `switchToLocalDevice` | ✔ | ❌ | ✔ | Throws `SpotifyUnimplementedException` on iOS; use `transferPlayback` instead. |
| `setName` | ❌ | ❌ | ✔ | Renames active Web Playback SDK device; throws `SpotifyUnimplementedException` on mobile. |
| `addToLibrary` / `removeFromLibrary` / `getLibraryState` | ✔ | ✔ | ✔ | Native `userApi` on mobile; unified `/v1/me/library` endpoints on Web. |
| `getCapabilities` | ✔ | ✔ | ⚠️ | Web returns optimistic `true` until `Account Error`. |
| `subscribeCapabilities` | ✔ | ✔ | ⚠️ | Eager broadcast stream. Web emits `true` on connect and `false` on `Account Error`. |
| `subscribeUserStatus` | ✔ | ⚠️ | ⚠️ | Native `userApi` on Android; synthesized from connection/auth events on iOS and Web. |
| `getImage` | ✔ | ✔ | ✔ | `dimension` applies on Android/iOS and is ignored on Web. |
| `getRecommendedContentItems` | ✔ | ✔ | ❌ | Accepts `SpotifyContentType`. Throws `SpotifyUnimplementedException` on Web. |
| `getChildrenOfContentItem` | ✔ | ✔ | ❌ | Paginated via `limit`/`offset`. Throws `SpotifyUnimplementedException` on Web. |
| `playContentItem` | ✔ | ✔ | ❌ | Plays native `ContentItem`. Throws `SpotifyUnimplementedException` on Web. |

## Exception hierarchy

All native and HTTP errors translate into typed `SpotifyException` subclasses preserving `code`, `message`, `details`, and `cause`:

- `SpotifyNotInstalledException` (Spotify app missing on mobile)
- `SpotifyUserCancelledException` (user dismissed or denied login)
- `SpotifyPremiumRequiredException` (action requires Spotify Premium)
- `SpotifyRetryableException` (base class exposing `Duration? retryAfter`)
  - `SpotifyRateLimitException` (HTTP `429` burst rate limit)
  - `SpotifyQuotaExceededException` (HTTP `429` `QUOTA_EXCEEDED` rolling quota)
- `SpotifyAuthenticationException` (invalid credentials, `invalid_redirect_uri`, `invalid_grant`, HTTP `401`/`403`)
- `SpotifyConnectionException` (App Remote / Web Playback SDK connection errors, including `spotifyConnectionTerminated`)
- `SpotifyPlaybackException` (playback, seek, or volume errors)
- `SpotifyLibraryException` (library add/remove/state errors)
- `SpotifyImageException` (artwork fetch errors)
- `SpotifyUnimplementedException` (unsupported platform API, e.g. `ContentApi` on Web, `setName` on mobile)
- `SpotifyGeneralException` (unclassified Spotify errors)

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Android `IllegalStateException` mentioning `RedirectUriReceiverActivity` | Missing `.browser.` package segment or `android:path="/"` set on an empty-path URI | Declare `com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity` and omit `android:path*` when the redirect URI has no path. |
| `SpotifyAuthenticationException(code: 'invalid_redirect_uri')` | Using `http://localhost` or non-loopback `http://` | Switch to `http://127.0.0.1:<port>/...`, `http://[::1]:<port>/...`, `https://`, or a custom app scheme. |
| iOS reports `authorizationFailed` instead of `SpotifyNotInstalledException` | `spotify` missing from `LSApplicationQueriesSchemes` (or past Apple's 50-scheme limit) | Add `<string>spotify</string>` near the top of `LSApplicationQueriesSchemes` in `Info.plist`. |
| iOS `Socket SO_ERROR` / `spotifyConnectionTerminated` | Spotify app was terminated or suspended in the background | Reconnect via `connectToSpotifyRemote(...)` without `accessToken` so iOS wakes Spotify via `authorizeAndPlayURI`. |
| `SpotifyPlaybackException(code: 'VOLUME_CONTROL_DISALLOW')` on `setVolume` | Active playback device (such as Android/iOS phones) reports `supportsVolume == false` and disallows remote Web API volume control | Transfer playback to a desktop, web player, or Spotify Connect speaker (`device.supportsVolume == true`), or adjust system media volume locally on the phone. |
| HTTP `403` on `getAvailableDevices`, `getVolume`, `setVolume`, `transferPlayback`, or `getQueue` | Missing PKCE session/scopes, Free account, or user not allowlisted in Personal tier | Call `SpotifySdk.authorize(...)` first, verify the user is allowlisted in the Spotify Dashboard, and confirm Spotify Premium. |
| `SpotifyAuthenticationException(code: 'invalid_grant')` from `getValidAccessToken()` | Spotify's 180-day refresh-token cap expired or user revoked access | Stale tokens were already cleared; call `SpotifySdk.authorize(...)` to re-authenticate. |
| Web `SpotifyAuthenticationException(code: 'popup_blocked')` | Browser blocked `window.open` | Call `SpotifySdk.authorize(...)` directly inside a user click/tap handler. |
| Web playback does not start automatically | Browser media autoplay policy | Trigger `play()` or `resume()` from a button click after connecting. |

## Official Spotify docs

- [Spotify Android Auth Library](https://github.com/spotify/android-auth) and [Android Authorization Guide](https://developer.spotify.com/personal/documentation/android/tutorials/authorization)
- [Spotify Android App Remote Reference](https://spotify.github.io/android-sdk/app-remote-lib/docs/index.html)
- [Spotify iOS SDK](https://developer.spotify.com/personal/documentation/ios/getting-started)
- [Spotify Web Playback SDK](https://developer.spotify.com/personal/documentation/web-playback-sdk)
- [Spotify Web API](https://developer.spotify.com/personal/documentation/web-api)
