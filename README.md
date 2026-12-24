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
> **Upgrading to 4.0.0?** Check out the [4.0.0 Migration Guide](https://pub.dev/packages/spotify_sdk/changelog#400) for important migration instructions regarding Android zero-configuration setup, Spotify Android Auth SDK v5.0.0 manifest registration, and typed `SpotifyException` domain error handling.

## Setup

### Android

This package uses both the Spotify App Remote SDK and the Spotify Authentication Library.

From the [Spotify Android SDK Quick Start](https://developer.spotify.com/documentation/android/quick-start/), you need to do the following:

1. **Register your app** in the [Spotify Developer Portal](https://developer.spotify.com/dashboard/). Add your package name, a SHA-1 fingerprint of your signing certificate, and a Redirect URI in the app settings on the dashboard.
2. **Register the Redirect Activity**: Inside the `<application>` tag of your `android/app/src/main/AndroidManifest.xml` file, declare the `RedirectUriReceiverActivity` (note the `.browser.` in the package path required by Spotify Auth SDK v5.0.0):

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

> [!WARNING]
> You must use the exact class name `com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity`. The old `manifestPlaceholders` in `app/build.gradle` are no longer supported.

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
> On iOS, `LSApplicationQueriesSchemes` must declare `spotify` within Apple's 50-scheme limit (as an `<array>` of `<string>` entries) for `spotifyNotInstalled` (`SpotifyNotInstalledException`) detection to work. If `spotify` is missing from `LSApplicationQueriesSchemes`, launch failures from `authorizeAndPlayURI` report `authorizationFailed` (`SpotifyAuthenticationException`) with `Info.plist` setup guidance instead of a false-positive `spotifyNotInstalled`.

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

If you want to use the web api as well you have to use this method to get the access token. 
You can specify multiple scopes by separating them with a comma "," as shown below. For more information on scopes you can refer to [Spotify Authorization Scopes Guide](https://developer.spotify.com/documentation/general/guides/authorization/scopes/)

```dart
final accessToken = await SpotifySdk.getAccessToken(clientId: "", redirectUrl: "", scope: "app-remote-control,user-modify-playback-state,playlist-read-private");
```

On Web you can use the token that you get from `getAccessToken(...)` and then pass it to `connectToSpotifyRemote(...)`. This will avoid having to send user through two Spotify OAuth prompts. You should not persist this token, nor supply a different token, because the refresh token is only set interally by `getAccessToken` or `connectToSpotifyRemote`.

On iOS you can store the token that you get from `getAccessToken(...)` and then pass it to `connectToSpotifyRemote(...)` during the next session. This will avoid having to switch to the Spotify app for establishing the connection. This library does not handle storing the token. It is up to you to persist it wherever you see fit. Keep in mind that this feature is currently quite buggy in the native iOS SDK and has many side effects like random disconnections. Proceed with caution.

On iOS Spotify starts playing music when attempting connection. This is a default behavior and there is no official way to prevent this with the currently supported authentication flows. You have the option to pass a Spotify URI upon connection or set it to a blank string to play the last played song. There is an undocumented workaround if you don't want music to start playing which is to pass an invalid Spotify URI instead. This is not officially supported by the Spotify SDK or this library and it can fail or stop working at any time!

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
| connectToSpotifyRemote  | Connects the App to Spotify | ✔ | ✔ | ✔ |
| getAccessToken | Gets the Access Token that you can use to work with the [Web Api](https://developer.spotify.com/documentation/web-api/) | ✔ |  ✔ | ✔ |
| getSwapToken | Gets an OAuth Authorization Code for custom token swap backend servers | ✔ | ✔ | ✔ |
| isSpotifyInstalled | Checks if the Spotify application is installed on the device | ✔ | ✔ | ✔ |
| disconnect | Disconnects the app connection | ✔ |  ✔ | ✔ |
| subscribeConnectionStatus | Subscribes to the current connection status. | ✔ |  ✔ | ✔ |

#### Player Api

The playerApi as described [here](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/PlayerApi.html).

| Function                | Description | Android | iOS | Web |
|-------------------------|---|--|---|---|
| getCrossFadeState       | Gets the current crossfade state | ✔ | ✔ | ✔ |
| getPlayerState          | Gets the current player state |✔ |  ✔ | ✔ |
| pause                   | Pauses the current track  |✔ | ✔  | ✔ |
| play                    | Plays the given spotifyUri |✔ |  ✔ | ✔ |
| queue                   | Queues given spotifyUri |✔ | ✔  | ✔ |
| resume                  | Resumes the current track |✔ |  ✔ | ✔ |
| seekTo                  | Seeks the current track to the given position in milliseconds | ✔ | ✔ | ✔ |
| seekToRelativePosition  | Adds to the current position of the track the given milliseconds | ✔ | ✔ | ✔ |
| setPodcastPlaybackSpeed | Set playback speed for Podcast  | ✔ | ✔ | ❌ |
| setRepeatMode           | Set the repeat mode | ✔ |  ✔ | ✔ |
| setShuffle              | Set the shuffle mode | ✔ |  ✔ | ✔ |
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

The connectApi as described [here](https://spotify.github.io/android-sdk/app-remote-lib/docs/com/spotify/android/appremote/api/ConnectApi.html).

| Function                   | Description                                | Android | iOS | Web |
|----------------------------|--------------------------------------------|---|---|---|
| switchToLocalDevice        | Switch to play music on this (local) device | ✔ | ❌ | ✔ |

## Migration 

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
