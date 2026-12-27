# Migration guide: v4.x to v5.0.0

This guide covers every breaking change, behavioral shift, and API removal between `spotify_sdk` `v4.5.0` and `v5.0.0` across all six workspace packages.

For a visual overview of how App Remote IPC, Serverless PKCE OAuth, and Spotify Connect REST fit together, see the [Auth & Architecture Guide](auth-and-architecture.md).

Minimum requirements remain **Dart `^3.14.0`**, **Flutter `>=3.50.0`**, **Android `minSdk 21`**, and **iOS `13.0+`** (**iOS `17.4+`** for `https://` Universal Link PKCE callbacks).

## 1. Authentication (`authorize()` replaces `getAccessToken()`) and iOS App Remote decoupling

In v4.x, `SpotifySdk.getAccessToken(...)` used Implicit Grant (`Type.TOKEN`, removed by Spotify in November 2025) on Android and `SPTAppRemote.authorizeAndPlayURI` on iOS (which launched Spotify, started audio playback, and opened an App Remote session).

In v5.0.0, **`SpotifySdk.getAccessToken(...)` is removed**. Serverless OAuth 2.0 PKCE (`S256`) powered by `spotify_sdk_auth` is now the single recommended auth flow via `SpotifySdk.authorize(...)`, `SpotifySdk.getValidAccessToken()`, and `SpotifySdk.clearAuth()`:

- On **Android**, `authorize()` uses `AuthorizationResponse.Type.CODE` with `PKCEInformation.sha256` via `com.spotify.android:auth:5.0.0` (native Spotify SSO when available, with automatic Chrome Custom Tabs fallback when Spotify is not installed or rejects native PKCE SSO with `AUTHENTICATION_SERVICE_UNAVAILABLE`) and exchanges the code client-side.
- On **iOS**, `authorize()` runs silently in `ASWebAuthenticationSession`. It never launches Spotify, never starts playback, and never connects `SPTAppRemote`.
- On **Web**, `authorize()` opens a browser OAuth popup and exchanges the code client-side.
- Omitting `scope` on mobile `authorize()` now requests default playback and library scopes (`app-remote-control` + `SpotifyAuthClient.defaultScopes`, matching Web). Pass `scope: ''` explicitly to omit the `scope` parameter.
- Call `SpotifySdk.connectToSpotifyRemote(...)` explicitly whenever you need local mobile App Remote IPC playback control (or the browser Web Playback SDK on Web).
- If you run a confidential backend server with a `client_secret`, `SpotifySdk.getSwapToken(...)` remains available to return a raw non-PKCE authorization code on Android and iOS.

Before (v4.x):

```dart
final token = await SpotifySdk.getAccessToken(
  clientId: clientId,
  redirectUrl: redirectUrl,
  spotifyUri: 'spotify:track:...', // launched Spotify & started playback on iOS
  asRadio: false,
  scope: 'app-remote-control,user-read-playback-state',
);
```

After (v5.0.0):

```dart
try {
  final SpotifyToken token = await SpotifySdk.authorize(
    clientId: clientId,
    redirectUrl: redirectUrl,
    scope: 'app-remote-control user-read-playback-state '
        'user-modify-playback-state user-read-currently-playing',
    showDialog: false,
    prefersEphemeralSession: false, // iOS ASWebAuthenticationSession only
  );

  // Later, obtain a fresh bearer token (single-flight automatic refresh):
  final String validAccessToken = await SpotifySdk.getValidAccessToken();

  // Connect App Remote explicitly for local mobile IPC control:
  await SpotifySdk.connectToSpotifyRemote(
    clientId: clientId,
    redirectUrl: redirectUrl,
    reconnectPolicy: const ReconnectPolicy(),
  );
} on SpotifyUserCancelledException {
  // User dismissed login
} on SpotifyAuthenticationException catch (e) {
  if (e.code == 'invalid_grant') {
    // Refresh token expired (180-day Spotify PKCE cap) or was revoked.
    // Stale tokens were already cleared; prompt SpotifySdk.authorize() again.
  }
}
```

## 2. Persistent token storage (`configureAuth`) and PKCE logout (`clearAuth`)

Mobile defaults to `InMemorySpotifyTokenStore` (tokens live for the current process), while Web defaults to `BrowserSpotifyTokenStore` (`localStorage`). To persist refresh tokens across mobile restarts, call `SpotifySdk.configureAuth` once at startup:

```dart
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:spotify_sdk/spotify_sdk.dart';

const storage = FlutterSecureStorage();
SpotifySdk.configureAuth(
  tokenStore: CallbackSpotifyTokenStore(
    onLoad: () async {
      final raw = await storage.read(key: 'spotify_token');
      return raw == null
          ? null
          : SpotifyToken.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    },
    onSave: (token) => storage.write(
      key: 'spotify_token',
      value: jsonEncode(token.toJson()),
    ),
    onClear: () => storage.delete(key: 'spotify_token'),
  ),
);
```

To sign a user out of PKCE authentication on Android, iOS, or Web, call `await SpotifySdk.clearAuth()`. On mobile, `disconnect()` only closes App Remote IPC and preserves PKCE tokens.

## 3. Android `RedirectUriReceiverActivity` and manifest changes

`com.spotify.android:auth:5.0.0` validates `com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity` at runtime on every `authorize()` and `getSwapToken()` call, even when the Spotify app is installed. `spotify_sdk_android` pre-checks this activity before launching `LoginActivity` and throws `SpotifyAuthenticationException(code: 'invalid_redirect_uri')` with a clear message if the manifest `<intent-filter>` is missing or mismatched.

- Remove legacy `manifestPlaceholders` (`redirectSchemeName`, `redirectHostName`, `redirectPathPattern`) from `app/build.gradle`.
- Declare `RedirectUriReceiverActivity` inside `<application>` in `android/app/src/main/AndroidManifest.xml`:

```xml
<!-- Custom scheme without a path (e.g. spotify-sdk://auth): omit android:path* -->
<activity
    android:name="com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity"
    android:exported="true">
    <intent-filter>
        <action android:name="android.intent.action.VIEW" />
        <category android:name="android.intent.category.DEFAULT" />
        <category android:name="android.intent.category.BROWSABLE" />
        <data android:scheme="spotify-sdk" android:host="auth" />
    </intent-filter>
</activity>
```

- For `https://` App Links (Android 12+), add `android:autoVerify="true"` on `<intent-filter>` and host `/.well-known/assetlinks.json`. Never set `android:autoVerify="true"` on custom schemes.
- Do not add `android:path="/"` when your redirect URI has no path; Android fails to match the empty path and `android-auth:5.0.0` throws an `IllegalStateException`.
- The plugin manifest removed the obsolete v1.x `com.spotify.sdk.android.authentication.LoginActivity` and now declares `android.permission.INTERNET`.

## 4. Strict redirect URI validation (`http://localhost` rejected)

`RedirectUriValidator` now runs before every `authorize()` call on Android, iOS, Web, and Desktop, alongside platform-specific redirect checks:

- `http://localhost`, `*.localhost`, and non-loopback `http://` URIs throw `SpotifyAuthenticationException(code: 'invalid_redirect_uri')`.
- Use explicit loopback IPs (`http://127.0.0.1:<port>/callback.html` or `http://[::1]:<port>/callback.html`) for local development, `https://` in production Web, or custom schemes on mobile.
- On **Android**, `RedirectUriReceiverActivity` must declare a matching `<intent-filter>` in `AndroidManifest.xml`.
- On **iOS**, `http://` URIs are always rejected (both in `ASWebAuthenticationSession` and App Switch `connectToSpotifyRemote`/`getSwapToken`), custom schemes must be declared in `CFBundleURLSchemes`, and `https://` Universal Link callbacks require **iOS 17.4+** with Associated Domains.
- On **Web**, custom mobile schemes (such as `spotify-sdk://auth`) are rejected before opening a popup; use an `http://127.0.0.1:<port>/...`, `http://[::1]:<port>/...`, or `https://` callback URL.

## 5. `subscribeConnectionStatus()` lifecycle states and stream `onError`

In v5.0.0, `connectToSpotifyRemote(...)` immediately emits `ConnectionStatus(..., connected: false, state: SpotifyConnectionState.connecting)` before the connection finishes. On mobile, terminal socket or terminated-app failures (such as iOS `Socket SO_ERROR`, `ECONNREFUSED`, or `EPIPE`) emit both a `disconnected` status and a `SpotifyConnectionException(code: 'spotifyConnectionTerminated')` stream error.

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

## 6. Web OAuth `postMessage` origin enforcement

`BrowserWindowAdapter` now verifies `event.origin` against the origin of `redirect_uri` instead of accepting wildcard `'*'` messages. Host `web/callback.html` on the same origin as your app and post to `window.location.origin`:

```html
<script>
  if (
    window.opener &&
    (window.location.search.includes('code=') ||
      window.location.search.includes('error='))
  ) {
    window.opener.postMessage(window.location.search, window.location.origin);
    window.close();
  }
</script>
```

Also remove any stub `window.onSpotifyWebPlaybackSDKReady = () => {}` from `web/index.html`; `WebPlaybackSession` (`BrowserWebPlaybackSdkAdapter`) loads `https://sdk.scdn.co/spotify-player.js` automatically on `connectToSpotifyRemote` and treats a pre-defined callback as already loaded.

## 7. Pigeon bridge removals and `SpotifySdkPlatform` subclasses/mocks

Android and iOS channels now use Pigeon (`SpotifyHostApi`):

- Removed `MethodChannelSpotifySdk`, `PlatformChannelGateway`, `platform_channels.dart` (`EventChannels`, `MethodChannels`, `MethodNames`, `ParamNames`), `SpotifySdkPlugin.handleMethodCall`, `SpotifySdkConstants.kt`, and `SpotifySdkConstants.swift`.
- Removed `extensions/image_dimension_extension.dart` (`ImageDimensionExtension`) and `extensions/podcast_playback_speed_extension.dart` (`PodcastPlaybackSpeedExtension`); `.value` now lives directly on the `ImageDimension` and `PodcastPlaybackSpeed` enhanced enums.
- `SpotifySdkAndroid` and `SpotifySdkIOS` now extend `PigeonSpotifySdk` (test constructors accept `{SpotifyHostApi? api, SpotifyAuthClient? authClient, Logger? logger, math.Random? random}`).
- `SpotifySdkPlatform` now implements `SpotifyAccessTokenProvider`, adds optional `ReconnectPolicy? reconnectPolicy` to `connectToSpotifyRemote(...)`, removes `getAccessToken(...)` and `getCapabilities(spotifyUri:)`, and adds 14 methods (`configureAuth`, `authorize`, `getValidAccessToken`, `clearAuth`, `configureReconnectPolicy`, `getAvailableDevices`, `transferPlayback`, `getVolume`, `setVolume`, `getQueue`, `getRecommendedContentItems`, `getChildrenOfContentItem`, `playContentItem`, `setName`).

Updated test mock shape:

```dart
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

class FakeSpotifySdkPlatform extends SpotifySdkPlatform
    with MockPlatformInterfaceMixin {
  @override
  Future<bool> connectToSpotifyRemote({
    required String clientId,
    required String redirectUrl,
    String spotifyUri = '',
    bool asRadio = false,
    String? scope,
    String playerName = 'Spotify SDK',
    String? accessToken,
    ReconnectPolicy? reconnectPolicy,
  }) async => true;
}
```

## 8. Direct `spotify_sdk_web` callers

Web PKCE authentication now delegates directly to `spotify_sdk_auth`:

- Removed `SpotifyAuthSession` (use `SpotifyAuthClient` from `spotify_sdk_auth` or `SpotifySdk.authorize()` / `SpotifySdk.getValidAccessToken()` / `SpotifySdk.clearAuth()`).
- Removed `AuthSessionStorage`, `BrowserAuthStorage`, and `InMemoryAuthStorage` (use `SpotifyTokenStore`, `BrowserSpotifyTokenStore`, and `InMemorySpotifyTokenStore` from `spotify_sdk_auth`).
- Removed `OAuthWindowAdapter`, `OAuthWindowAdapterBridge`, and the exported test fake `FakeWindowAdapter` (implement `SpotifyOAuthAdapter` directly; `BrowserWindowAdapter` now implements `SpotifyOAuthAdapter` directly).
- Removed `WebSdkLoader`, `WebPlayerManager`, and `WebPlayerDispatcher` (consolidated into internal `WebPlaybackSession` backed by `WebPlaybackSdkAdapter` / `BrowserWebPlaybackSdkAdapter`).
- `SpotifySdkPlugin` test constructor replaces `authSession:` with `authClient:`, `tokenStore:`, and `oauthAdapter:`, and replaces `sdkLoader:`, `playerDispatcher:`, and `playerManager:` with `playbackSdkAdapter:` and `playerConnectTimeout:`; `SpotifyWebApiClient` renames `authSession:` to `tokenProvider:` and adds `close()`.

## 9. Removed v4 compatibility APIs and exception mapping updates

Because `v5.0.0` is a major release, the following deprecated v4 compatibility APIs have been removed rather than carried forward:

| Removed in v5.0.0 | Replacement |
|---|---|
| `SpotifySdk.getAccessToken(...)` / `SpotifySdkPlatform.getAccessToken(...)` | `SpotifySdk.authorize(...)` (returns `SpotifyToken`) + `SpotifySdk.getValidAccessToken()` |
| `SpotifySdk.getCapabilities(spotifyUri: ...)` / `SpotifySdkPlatform.getCapabilities(spotifyUri: ...)` | `SpotifySdk.getCapabilities()` (the unused `spotifyUri` parameter was removed) |
| `SpotifyException.fromPlatformException(e)` | `SpotifyPlatformExceptionMapper.fromPlatformException(e)` (Flutter) or `SpotifyException.fromException(e)` / `SpotifyException.fromErrorCode(...)` (pure Dart) |

### Connect player restriction errors (`VOLUME_CONTROL_DISALLOW`)

Spotify Connect Web API `403 Forbidden` responses with player restriction reason codes (such as `VOLUME_CONTROL_DISALLOW` when calling `setVolume()` on a mobile phone where Spotify forbids remote software volume control) now throw `SpotifyPlaybackException` instead of `SpotifyAuthenticationException`. Check `device.supportsVolume` from `SpotifySdk.getAvailableDevices()` to disable volume sliders for unsupported devices.

## Upgrading from v3.x?

If you are skipping `v4.x` and upgrading directly from `v3.x` to `v5.0.0`, review [migration-v4.md](migration-v4.md) first (removal of locally vendored `spotify-app-remote` / `spotify-auth` AARs, `RedirectUriReceiverActivity`, and typed `SpotifyException` handling).
