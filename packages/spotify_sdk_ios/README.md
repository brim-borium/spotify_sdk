# spotify_sdk_ios

Endorsed iOS implementation of [`spotify_sdk`](https://pub.dev/packages/spotify_sdk) ([GitHub](https://github.com/brim-borium/spotify_sdk)).

## Usage

This package is endorsed, so Flutter apps only need to add `spotify_sdk` to `pubspec.yaml`. You do not need to depend on `spotify_sdk_ios` directly.

## Platform details

- **Minimum iOS:** iOS `13.0+` (`17.4+` for `https://` Universal Link PKCE callbacks). Supports both **Swift Package Manager** and **CocoaPods**.
- **Silent PKCE vs. App Remote:** `SpotifySdk.authorize(...)` and `SpotifySdk.getAccessToken(...)` use `ASWebAuthenticationSession` without launching Spotify or starting playback. Local App Remote playback control uses `SpotifySdk.connectToSpotifyRemote(...)`.
- **Required `Info.plist` setup:** Declare `spotify` under `LSApplicationQueriesSchemes` and your redirect URL scheme under `CFBundleURLTypes`. No `AppDelegate` or `SceneDelegate` edits are required. See the [iOS setup instructions](https://github.com/brim-borium/spotify_sdk#platform-setup).
