# spotify_sdk

<p align="center">
<a href="https://pub.dev/packages/spotify_sdk"><img src="https://img.shields.io/pub/v/spotify_sdk.svg" alt="pub.dev"></a>
<a href="https://github.com/brim-borium/spotify_sdk"><img src="https://img.shields.io/github/stars/brim-borium/spotify_sdk?color=deeppink" alt="build"></a>
<a href="https://github.com/brim-borium/spotify_sdk/blob/main/LICENSE"><img src="https://img.shields.io/github/license/brim-borium/spotify_sdk?color=blue" alt="build"></a>
</p>

---

## Description

This is a flutter package that wraps the native [iOS](https://github.com/spotify/ios-sdk) and [Android](https://github.com/spotify/android-sdk) Spotify "remote" SDKs as well as the [Spotify Web Playback SDK](https://developer.spotify.com/documentation/web-playback-sdk/) for web. Since it wraps the native SDKs it has the same features and limitations.

> [!IMPORTANT]
> **Upgrading to 5.0.0?** `spotify_sdk` v5.0.0 introduces **serverless OAuth 2.0 PKCE** across Android (`AuthorizationResponse.Type.CODE` + `PKCEInformation.sha256`), iOS (silent `ASWebAuthenticationSession` — no unwanted playback), and Web, powered by `spotify_sdk_auth` and Pigeon-generated native channels. See [Serverless PKCE Authentication](#serverless-pkce-authentication) and [Migration](#migration) below.

## Setup

### Android

This package uses both the Spotify App Remote SDK and the Spotify Authentication Library.

From the [Spotify Android SDK Quick Start](https://developer.spotify.com/documentation/android/quick-start/), you need to do the following:

1. **Register your app** in the [Spotify Developer Portal](https://developer.spotify.com/dashboard/). Add your package name, a SHA-1 fingerprint of your signing certificate, and a Redirect URI in the app settings on the dashboard.
2. **Register the Redirect Activity**: Inside the `<application>` tag of your `android/app/src/main/AndroidManifest.xml` file, declare `RedirectUriReceiverActivity` (note the `.browser.` in the package path required by Spotify Auth SDK `5.0.0`). `android-auth:5.0.0` validates this `<intent-filter>` at runtime before starting login — even when the Spotify app is installed:

**Custom URL scheme without a path** (e.g. `spotify-sdk://auth` — omit all `android:path*` attributes):
```xml
<activity
    android:name="com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity"
    android:exported="true">
    <intent-filter>
        <action android:name="android.intent.action.VIEW"/>
        <category android:name="android.intent.category.DEFAULT"/>
        <category android:name="android.intent.category.BROWSABLE"/>
        <data
            android:scheme="spotify-sdk"
            android:host="auth"/>
    </intent-filter>
</activity>
```

**Custom URL scheme with a path** (e.g. `spotify-sdk://auth/callback`) or **HTTPS App Link** (e.g. `https://example.com/spotify/callback`):
```xml
<activity
    android:name="com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity"
    android:exported="true">
    <!-- Add android:autoVerify="true" ONLY for https:// App Links (never for custom schemes) -->
    <intent-filter android:autoVerify="true">
        <action android:name="android.intent.action.VIEW"/>
        <category android:name="android.intent.category.DEFAULT"/>
        <category android:name="android.intent.category.BROWSABLE"/>
        <data
            android:scheme="https"
            android:host="example.com"
            android:path="/spotify/callback"/>
    </intent-filter>
</activity>
```

> [!WARNING]
> - You must use the exact class name `com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity`. The old `manifestPlaceholders` (`redirectSchemeName`, `redirectHostName`, `redirectPathPattern`) in `app/build.gradle` are no longer supported in `android-auth:5.0.0`.
> - **Path matching (`path` / `pathPrefix` / `pathPattern`)**: If your redirect URI has **no path** (such as `spotify-sdk://auth`), do **not** add `android:path="/"` or `android:pathPattern="/.*"` — Android will fail to match the empty path and `android-auth:5.0.0` will throw an error. When your redirect URI **does** include a path, prefer exact `android:path` or `android:pathPrefix` over `android:pathPattern` (which treats `.` and `*` as glob wildcards).
> - **HTTPS App Links (`android:autoVerify="true"`)**: For `https://` redirect URIs on Android 12+, set `android:autoVerify="true"` on the `<intent-filter>` and host `https://<host>/.well-known/assetlinks.json` with your package name and SHA-256 signing fingerprint. Do not set `android:autoVerify="true"` on custom URI schemes.

3. **No SDK Download Needed**: The plugin automatically resolves, downloads, and configures the `spotify-app-remote` library AAR file during compilation. You do not need to manually download AAR files or edit your `settings.gradle` file.

### iOS

Register your app in the [spotify developer portal](https://developer.spotify.com/dashboard/). You also need to register your Bundle ID as well as a Redirect URI.

Follow the instructions in the section `Setup the iOS SDK` of [Spotify iOS SDK Quick Start](https://developer.spotify.com/documentation/ios/quick-start/), including declaring `spotify` in `LSApplicationQueriesSchemes` inside your `ios/Runner/Info.plist` so `isSpotifyInstalled()` and installation error detection work accurately:

```xml
<key>LSApplicationQueriesSchemes</key>
<array>
  <string>spotify</string>
</array>
```

> [!NOTE]
> - **Silent PKCE (`authorize` / `getAccessToken`)**: On iOS, `SpotifySdk.authorize(...)` and `SpotifySdk.getAccessToken(...)` use Apple's `ASWebAuthenticationSession` with RFC 7636 PKCE (`S256`) so your app gets refreshable Web API tokens **without launching Spotify or starting audio playback**. Custom URL schemes (e.g. `spotify-sdk://auth`) work on iOS 13.0+; HTTPS Universal Link callbacks (`https://...`) require iOS 17.4+ and an Associated Domains entitlement (`webcredentials:` / `apple-app-site-association`).
> - **App Remote IPC (`connectToSpotifyRemote`)**: Declare `spotify` in `LSApplicationQueriesSchemes` (within Apple's 50-scheme limit, as an `<array>` of `<string>` entries) so `isSpotifyInstalled()` and `SpotifyNotInstalledException` detection work accurately. If `spotify` is missing, `authorizeAndPlayURI` launch failures report `authorizationFailed` (`SpotifyAuthenticationException`) with `Info.plist` guidance instead of a false-positive `spotifyNotInstalled`.

### Web

1. Register your app in the [spotify developer portal](https://developer.spotify.com/dashboard/). Provide a redirect URI pointing to a dedicated callback page on your domain (for local development, Spotify requires loopback IPs such as `http://127.0.0.1:8080/callback.html` rather than `http://localhost`).
2. Library operations (`addToLibrary`, `removeFromLibrary`, `getLibraryState`) use Spotify's unified `/v1/me/library` endpoints with full Spotify URIs (`spotify:<type>:<id>`), working out of the box on Spotify Personal-tier apps with zero extra setup.

3. Paste the following onto the webpage, which you linked to in your redirect URL.  
```html
<!DOCTYPE html>
<html>
  <head>
    <title>Authenticating Spotify</title>
  </head>
  <body>
	<p>Please wait while we authenticate Spotify...</p>
	<script type="text/javascript">
		if(window.opener) {
			window.opener.postMessage('?' + window.location.href.split('?')[1], "*");
		} else {
			window.close();
		}
	</script>
  </body>
</html>
```

3. Optionally add this to your Flutter app web/index.html to avoid a Javascript `TypeError: r.__extends is not a function` error in development mode.

```html
<script src="https://sdk.scdn.co/spotify-player.js"></script>
<script>
  window.onSpotifyWebPlaybackSDKReady = (evt) => {};
</script>
```

[You need Spotify Premium to access the Web SDK.](https://developer.spotify.com/documentation/web-playback-sdk/quick-start/)

## Usage

To start using this package first import it in your Dart file.

```dart
import 'package:spotify_sdk/spotify_sdk.dart';
```

To connect to the Spotify app you can call connectToSpotifyRemote(...) or getAccessToken(...). In both of these methods you need the client id, which you will find in the Spotify developer dashboard and the redirect url you set there for that specific client.

```dart
await SpotifySdk.connectToSpotifyRemote(clientId: "", redirectUrl: "")
```

Subscribe to `PlayerState` or `PlayerContext` streams only after connecting successfully

```dart
SpotifySdk.subscribePlayerState();
SpotifySdk.subscribePlayerContext();
```

### Serverless PKCE Authentication

`SpotifySdk.authorize(...)` performs serverless OAuth 2.0 Authorization Code with PKCE (`S256`) across Android, iOS, and Web — no backend server or Client Secret required — and returns a refreshable `SpotifyToken`:

```dart
// Optional: plug in a persistent SpotifyTokenStore (e.g. backed by flutter_secure_storage)
// once at startup so refresh tokens survive app restarts.
SpotifySdk.configureAuth(tokenStore: mySecureTokenStore);

final SpotifyToken token = await SpotifySdk.authorize(
  clientId: 'YOUR_CLIENT_ID',
  redirectUrl: 'spotify-sdk://auth',
  scope: 'app-remote-control,user-modify-playback-state,playlist-read-private',
  // Optional: force Spotify consent screen (e.g. for account switching)
  showDialog: false,
  // Optional (iOS): avoid sharing Safari cookies in ASWebAuthenticationSession
  prefersEphemeralSession: false,
);

// Later, obtain a valid bearer token (auto-refreshes when expired):
final String bearerToken = await SpotifySdk.getValidAccessToken();
```

- **Android**: Uses `AuthorizationResponse.Type.CODE` + `PKCEInformation.sha256` in `android-auth:5.0.0`, preserving native one-tap Spotify app SSO when Spotify is installed (falling back to Custom Tabs/browser otherwise), and exchanges the authorization code client-side via `spotify_sdk_auth`.
- **iOS**: Uses a silent `ASWebAuthenticationSession` without calling `authorizeAndPlayURI`, so obtaining Web API tokens never triggers audio playback.
- **Web**: Uses browser popup PKCE via `SpotifyAuthSession` and `localStorage` persistence.
- **6-Month Refresh Token Cap**: Spotify caps third-party PKCE refresh tokens at 180 days from original user authorization (not reset on refresh). If `getValidAccessToken()` encounters an `invalid_grant` response, `spotify_sdk_auth` automatically clears the stale token before throwing `SpotifyAuthenticationException` so your app can prompt `SpotifySdk.authorize(...)` again.

If you only need the bearer token string, `SpotifySdk.getAccessToken(...)` delegates directly to `SpotifySdk.authorize(...)`:

```dart
final accessToken = await SpotifySdk.getAccessToken(
  clientId: 'YOUR_CLIENT_ID',
  redirectUrl: 'spotify-sdk://auth',
  scope: 'app-remote-control,user-modify-playback-state,playlist-read-private',
);
```

### App Remote Connection vs. PKCE Tokens

- **Web**: Call `authorize(...)` / `getAccessToken(...)` and pass the token to `connectToSpotifyRemote(...)` to avoid showing two OAuth prompts.
- **iOS**: `authorize(...)` and `getAccessToken(...)` are completely silent and decoupled from `SPTAppRemote`. When you need local App Remote IPC playback control, call `connectToSpotifyRemote(...)` explicitly. Passing a PKCE token (that includes the `app-remote-control` scope) to `connectToSpotifyRemote(accessToken: ...)` connects without app-switching **only when Spotify is already running in the background**; waking a terminated or suspended Spotify app still requires calling `connectToSpotifyRemote(...)` without `accessToken`, which invokes Spotify's `authorizeAndPlayURI` and starts playback (passing an invalid URI like `"spotify:track:invalid"` remains an undocumented workaround).
- **Android**: `connectToSpotifyRemote(...)` manages local IPC to the Spotify app independently of PKCE Web API tokens.

Have a look [in the example](example/lib/main.dart) for detailed insights on how you can use this package.

### Token Swap & Utilities

If your application architecture uses an intermediate backend to exchange Spotify authorization codes and protect your Client Secret, you can retrieve the raw authorization code using `getSwapToken(...)` (powered by `AuthorizationResponse.Type.CODE` on Android and `SPTSessionManager` on iOS, without starting playback):

```dart
final authorizationCode = await SpotifySdk.getSwapToken(
  clientId: "YOUR_CLIENT_ID",
  redirectUrl: "YOUR_REDIRECT_URL",
  scope: "app-remote-control,user-modify-playback-state",
);
```

You can also check if the native Spotify application is installed on the user's device:

```dart
final isInstalled = await SpotifySdk.isSpotifyInstalled();
```

### Volume, Connect Devices, Transfer & Queue

Once authenticated via `SpotifySdk.authorize(...)` (with `user-read-playback-state` and `user-modify-playback-state` scopes), you can control volume, switch between Spotify Connect devices, and inspect the upcoming queue across Android, iOS, and Web:

```dart
// List available Spotify Connect devices and transfer playback
final List<SpotifyDevice> devices = await SpotifySdk.getAvailableDevices();
if (devices.isNotEmpty && devices.first.id != null) {
  await SpotifySdk.transferPlayback(devices.first.id!, play: true);
}

// Read and adjust playback volume (0.0..1.0)
final double? currentVolume = await SpotifySdk.getVolume();
await SpotifySdk.setVolume(0.75);

// Inspect the currently playing item and upcoming queue
final PlaybackQueue queue = await SpotifySdk.getQueue();
```

On Web, `getVolume()` and `setVolume(...)` use the local `Spotify.Player` JS interop when connected (falling back to Spotify Connect REST for remote devices), and `SpotifySdk.setName('My Web Player')` renames the active Web Playback SDK device.

### Native Mobile ContentApi (Android & iOS)

Browse Spotify's recommended home/browse feeds and drill into container items directly via the native App Remote SDK (`SpotifyAppRemote.contentApi` on Android and `SPTAppRemoteContentAPI` on iOS):

```dart
final List<ContentItem> recommended =
    await SpotifySdk.getRecommendedContentItems(ContentType.defaultType);

final ContentItem first = recommended.first;
if (first.hasChildren) {
  final List<ContentItem> children =
      await SpotifySdk.getChildrenOfContentItem(first);
  if (children.isNotEmpty) {
    await SpotifySdk.playContentItem(children.first);
  }
} else if (first.playable) {
  await SpotifySdk.playContentItem(first);
}
```

Calling `ContentApi` methods on Web throws `SpotifyUnimplementedException`.

### Auto-Reconnect & Lifecycle Resilience (Opt-In)

Native mobile App Remote sessions can disconnect after ~10 minutes of inactivity or background suspension. Pass an opt-in `ReconnectPolicy` to `connectToSpotifyRemote` (or call `SpotifySdk.configureReconnectPolicy(...)`) to automatically recover with exponential backoff and foreground resume while failing fast on terminal errors (such as iOS `Socket SO_ERROR` or a terminated Spotify app):

```dart
final connected = await SpotifySdk.connectToSpotifyRemote(
  clientId: 'YOUR_CLIENT_ID',
  redirectUrl: 'spotify-sdk://auth',
  accessToken: token.accessToken,
  reconnectPolicy: const ReconnectPolicy(
    maxRetries: 5,
    initialDelay: Duration(seconds: 1),
    maxDelay: Duration(seconds: 30),
    reconnectOnAppResume: true,
  ),
);

SpotifySdk.subscribeConnectionStatus().listen((status) {
  switch (status.state) {
    case SpotifyConnectionState.connecting:
      // Initial handshake in progress
    case SpotifyConnectionState.connected:
      // Active session
    case SpotifyConnectionState.reconnecting:
      // Retry attempt status.reconnectAttempt in progress
    case SpotifyConnectionState.disconnected:
      // Disconnected (check status.hasError() / status.errorCode)
  }
});
```

### Error Handling

All platforms (Android, iOS, and Web) translate native and HTTP errors into strongly-typed domain exceptions extending `SpotifyException`:

```dart
try {
  await SpotifySdk.connectToSpotifyRemote(
    clientId: 'YOUR_CLIENT_ID',
    redirectUrl: 'YOUR_REDIRECT_URL',
  );
} on SpotifyNotInstalledException catch (e) {
  // Prompt user to install Spotify
} on SpotifyUserCancelledException catch (e) {
  // User dismissed or denied the login prompt
} on SpotifyPremiumRequiredException catch (e) {
  // Playback control requires Spotify Premium
} on SpotifyRateLimitException catch (e) {
  // Short-term rate limit hit — wait e.retryAfter before retrying
} on SpotifyQuotaExceededException catch (e) {
  // Rolling app quota exhausted — back off for e.retryAfter
} on SpotifyAuthenticationException catch (e) {
  // Handle invalid credentials, expired tokens, or allowlist/scope errors
} on SpotifyConnectionException catch (e) {
  // Handle remote connection errors
} on SpotifyPlaybackException catch (e) {
  // Handle playback or track seek errors
} on SpotifyException catch (e) {
  // Handle any other Spotify error (e.message, e.code, e.cause)
}
```

### Api

#### Connecting/Authenticating

| Function  | Description| Android | iOS | Web |
|---|---|---|---|---|
| authorize | Serverless OAuth 2.0 PKCE login returning a refreshable `SpotifyToken` (native SSO on Android, silent `ASWebAuthenticationSession` on iOS, popup on Web) | ✔ | ✔ | ✔ |
| getValidAccessToken | Returns a valid access token, transparently refreshing expired PKCE tokens | ✔ | ✔ | ✔ |
| configureAuth | Configures a custom `SpotifyTokenStore` or `SpotifyAuthClient` for PKCE persistence & refresh | ✔ | ✔ | ✔ |
| connectToSpotifyRemote  | Connects the App to Spotify (supports optional `ReconnectPolicy` for opt-in auto-reconnect) | ✔ | ✔ | ✔ |
| configureReconnectPolicy | Updates or disables the active `ReconnectPolicy` at runtime | ✔ | ✔ | ✔ |
| getAccessToken | Convenience wrapper around `authorize` returning the access token string for the [Web Api](https://developer.spotify.com/documentation/web-api/) | ✔ | ✔ | ✔ |
| getSwapToken | Gets a non-PKCE OAuth Authorization Code for custom token swap backend servers | ✔ | ✔ | ✔ |
| isSpotifyInstalled | Checks if the Spotify application is installed on the device | ✔ | ✔ | ✔ |
| disconnect | Disconnects the app connection | ✔ | ✔ | ✔ |
| subscribeConnectionStatus | Subscribes to the current connection status. | ✔ | ✔ | ✔ |

#### Player Api

The playerApi as described [here](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/PlayerApi.html).

| Function                | Description | Android | iOS | Web |
|-------------------------|---|--|---|---|
| getCrossFadeState       | Gets the current crossfade state | ✔ | ✔ | ✔ |
| getPlayerState          | Gets the current player state |✔ |  ✔ | ✔ |
| getQueue                | Gets the currently playing item and upcoming playback queue (PKCE / Connect REST) | ✔ | ✔ | ✔ |
| getVolume               | Gets the current playback volume `0.0`..`1.0` (Web JS interop / Connect REST) | ✔ | ✔ | ✔ |
| pause                   | Pauses the current track  |✔ | ✔  | ✔ |
| play                    | Plays the given spotifyUri |✔ |  ✔ | ✔ |
| queue                   | Queues given spotifyUri |✔ | ✔  | ✔ |
| resume                  | Resumes the current track |✔ |  ✔ | ✔ |
| seekTo                  | Seeks the current track to the given position in milliseconds | ✔ | ✔ | ✔ |
| seekToRelativePosition  | Adds to the current position of the track the given milliseconds | ✔ | ✔ | ✔ |
| setPodcastPlaybackSpeed | Set playback speed for Podcast  | ✔ | ✔ | ❌ |
| setRepeatMode           | Set the repeat mode | ✔ |  ✔ | ✔ |
| setShuffle              | Set the shuffle mode | ✔ |  ✔ | ✔ |
| setVolume               | Sets the playback volume `0.0`..`1.0` (Web JS interop / Connect REST) | ✔ | ✔ | ✔ |
| skipNext                | Skips to next track | ✔ | ✔  | ✔ |
| skipPrevious            | Skips to previous track |✔ |  ✔ | ✔ |
| skipToIndex             | Skips to track at specified index in album or playlist |✔ |  ✔ | ✔ |
| subscribePlayerContext  | Subscribes to the current player context | ✔ | ✔ | ✔ |
| subscribePlayerState    | Subscribes to the current player state | ✔ | ✔ | ✔ |
| toggleRepeat            | Cycles through the repeat modes | ✔ |  ✔ | ✔ |
| toggleShuffle           | Cycles through the shuffle modes | ✔ | ✔ | ✔ |

On Web, an automatic call to play may not work due to media activation policies which send an error: "Authentication Error: Browser prevented autoplay due to lack of interaction". This error is ignored by the SDK so you can still present a button for the user to click to `play` or `resume` to start playback. See the [Web SDK Troubleshooting guide](https://developer.spotify.com/documentation/web-playback-sdk/reference/#troubleshooting) for more details.

#### Images Api

The imagesApi as described [here](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/ImagesApi.html).

| Function  | Description| Android | iOS | Web |
|---|---|---|---|---|
|  getImage | Get the image from the given spotifyUri | ✔ |  ✔ | ✔ |

#### User Api

The userApi as described [here](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/UserApi.html).

| Function  | Description| Android | iOS | Web |
|---|---|---|---|---|
|  addToLibrary | Adds the given spotifyUri to the users library | ✔ | ✔ | ✔ |
|  getCapabilities | Gets the current users capabilities | ✔ | ✔ | ✔ |
|  getLibraryState | Gets the current library state | ✔ | ✔ | ✔ |
|  removeFromLibrary | Removes the given spotifyUri to the users library | ✔ | ✔ | ✔ |
|  subscribeCapabilities |  Subscribes to the current users capabilities | ✔ | ✔ | ✔ |
|  subscribeUserStatus |  Subscribes to the current users status | ✔ | ✔ | ✔ |

#### Connect Api

The connectApi as described [here](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/ConnectApi.html), extended with Spotify Connect REST endpoints (`GET /v1/me/player/devices`, `PUT /v1/me/player`) and Web Playback SDK device naming.

| Function                   | Description                                | Android | iOS | Web |
|----------------------------|--------------------------------------------|---|---|---|
| getAvailableDevices        | Lists available Spotify Connect devices (PKCE / Connect REST) | ✔ | ✔ | ✔ |
| setName                    | Renames the active Spotify Web Playback SDK player device | ❌ | ❌ | ✔ |
| switchToLocalDevice        | Switch to play music on this (local) device | ✔ | ❌ | ✔ |
| transferPlayback           | Transfers playback to another Spotify Connect device (PKCE / Connect REST) | ✔ | ✔ | ✔ |

#### Content Api

The native mobile contentApi as described for [Android](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/ContentApi.html) and iOS (`SPTAppRemoteContentAPI`).

| Function                   | Description                                | Android | iOS | Web |
|----------------------------|--------------------------------------------|---|---|---|
| getChildrenOfContentItem   | Fetches child items of a container `ContentItem` | ✔ | ✔ | ❌ |
| getRecommendedContentItems | Fetches recommended `ContentItem` entries for a `ContentType` | ✔ | ✔ | ❌ |
| playContentItem            | Plays a native `ContentItem` | ✔ | ✔ | ❌ |

## Migration 

### Upgrading from v4.x to v5.0.0 (Mobile Serverless PKCE)
- **Android (`AuthorizationResponse.Type.TOKEN` → `Type.CODE` + `PKCEInformation.sha256`)**:
  - `getAccessToken` and `authorize` now use `AuthorizationResponse.Type.CODE` with `PKCEInformation.sha256` and perform client-side token exchange via `spotify_sdk_auth`.
  - Ensure `com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity` is declared in `AndroidManifest.xml` with a matching `<intent-filter>` (omit `android:path*` for empty-path URIs like `spotify-sdk://auth`; use `android:autoVerify="true"` only for `https://` App Links).
  - Ensure your Redirect URI matches byte-for-byte across the Spotify Developer Dashboard, `AndroidManifest.xml`, and Dart calls (no `http://localhost`; use custom schemes, HTTPS App Links, or explicit `127.0.0.1` loopback on desktop/web).
- **iOS (`authorizeAndPlayURI` → silent `ASWebAuthenticationSession` PKCE)**:
  - `getAccessToken` no longer triggers `SPTAppRemote.authorizeAndPlayURI(...)` or starts audio playback. If your app previously relied on `getAccessToken` to also establish an App Remote IPC connection, call `SpotifySdk.connectToSpotifyRemote(...)` explicitly.
  - Use `SpotifySdk.authorize(...)` + `SpotifySdk.getValidAccessToken()` (with optional `SpotifySdk.configureAuth(tokenStore: ...)`) to receive and auto-refresh `SpotifyToken` bundles.

### spotify-auth: moving from locally sourced aar to maven central
`spotify-auth` SDK is now retrieved via Maven Central instead of being sourced from an AAR file
* Steps to remove the locally sourced `spotify-auth` SDK:
   * android/settings.gradle -> remove `':spotify-auth'`
   * android/spotify-auth/build.gradle -> remove file
   * android/spotify-auth/spotify-auth-release-x.x.x.aar -> remove file

## Official Spotify Docs

- [Auth](https://spotify.github.io/android-sdk/auth-lib/docs/index.html)
- [App Remote](https://spotify.github.io/android-sdk/app-remote-lib/docs/index.html)
- [Web Playback SDK](https://developer.spotify.com/documentation/web-playback-sdk/)
