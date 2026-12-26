# Migration guide: v4.x to v5.0.0

This guide covers every breaking change, behavioral shift, and deprecation between `spotify_sdk` `v4.5.0` and `v5.0.0` across all six workspace packages.

Minimum requirements remain **Dart `^3.14.0`**, **Flutter `>=3.50.0`**, **Android `minSdk 21`**, and **iOS `13.0+`** (**iOS `17.4+`** for `https://` Universal Link PKCE callbacks).

## 1. Authentication (PKCE) and iOS App Remote decoupling

In v4.x, `getAccessToken` used implicit grant (`Type.TOKEN`) on Android and `SPTAppRemote.authorizeAndPlayURI` on iOS (launching Spotify, starting playback, and establishing an App Remote session).

In v5.0.0, `SpotifySdk.authorize` and `SpotifySdk.getAccessToken` run serverless OAuth 2.0 PKCE (`S256`) powered by `spotify_sdk_auth`:

- On **iOS**, authentication runs silently in `ASWebAuthenticationSession`. It never launches Spotify, never starts playback, and never connects `SPTAppRemote`.
- On **Android**, authentication uses `AuthorizationResponse.Type.CODE` with `PKCEInformation.sha256`, keeping native Spotify app SSO in `android-auth:5.0.0` and exchanging the authorization code client-side.
- `spotifyUri` and `asRadio` on `getAccessToken` are `@Deprecated` and ignored.
- Call `SpotifySdk.connectToSpotifyRemote(...)` explicitly whenever you need local mobile App Remote IPC playback control.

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

`com.spotify.android:auth:5.0.0` validates `com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity` at runtime on every `authorize()` / `getAccessToken()` call, even when the Spotify app is installed.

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

`RedirectUriValidator` now runs before every `authorize()` / `getAccessToken()` call on Android, iOS, Web, and Desktop:

- `http://localhost`, `*.localhost`, and non-loopback `http://` URIs throw `SpotifyAuthenticationException(code: 'invalid_redirect_uri')`.
- Use explicit loopback IPs (`http://127.0.0.1:<port>/callback.html` or `http://[::1]:<port>/callback.html`) for local development, `https://` in production Web, or custom schemes on mobile.
- On iOS `ASWebAuthenticationSession`, `http://` URIs are always rejected and `https://` Universal Link callbacks require **iOS 17.4+** with Associated Domains.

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
- `SpotifySdkAndroid` and `SpotifySdkIOS` now extend `PigeonSpotifySdk` (test constructors accept `{SpotifyHostApi? api, SpotifyAuthClient? authClient, Logger? logger, math.Random? random}`).
- `SpotifySdkPlatform` now implements `SpotifyAccessTokenProvider`, adds optional `ReconnectPolicy? reconnectPolicy` to `connectToSpotifyRemote(...)`, and adds 14 methods (`configureAuth`, `authorize`, `getValidAccessToken`, `clearAuth`, `configureReconnectPolicy`, `getAvailableDevices`, `transferPlayback`, `getVolume`, `setVolume`, `getQueue`, `getRecommendedContentItems`, `getChildrenOfContentItem`, `playContentItem`, `setName`).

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

## 9. Deprecations (scheduled for removal in v6.0.0, #328)

- `SpotifySdk.getAccessToken` / `SpotifySdkPlatform.getAccessToken`: `spotifyUri` and `asRadio` parameters (ignored under PKCE).
- `SpotifySdk.getCapabilities` / `SpotifySdkPlatform.getCapabilities`: `spotifyUri` parameter (now optional and ignored).
- `SpotifyException.fromPlatformException`: use `SpotifyPlatformExceptionMapper.fromPlatformException` or `SpotifyException.fromErrorCode`.

## Upgrading from v3.x?

If you are skipping `v4.x` and upgrading directly from `v3.x` to `v5.0.0`, review [migration-v4.md](migration-v4.md) first (removal of locally vendored `spotify-app-remote` / `spotify-auth` AARs, `RedirectUriReceiverActivity`, and typed `SpotifyException` handling).
