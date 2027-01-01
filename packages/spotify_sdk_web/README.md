# spotify_sdk_web

Endorsed Web implementation of [`spotify_sdk`](https://pub.dev/packages/spotify_sdk) ([GitHub](https://github.com/brim-borium/spotify_sdk)), powered by [`spotify_sdk_auth`](https://pub.dev/packages/spotify_sdk_auth) for serverless OAuth 2.0 PKCE authentication and modular [`spotify_sdk_web_api`](https://pub.dev/packages/spotify_sdk_web_api) (`player.dart` / `library.dart`) clients with zero-quota local Web Playback SDK JS controls.

## Usage

This package is endorsed, so Flutter apps only need to add `spotify_sdk` to `pubspec.yaml`. You do not need to depend on `spotify_sdk_web` directly.

## Requirements & setup

- **Spotify Premium** is required for the Spotify Web Playback SDK.
- **Redirect URI security:** Per Spotify's redirect URI rules, `http://localhost` redirect URIs are rejected with `SpotifyAuthenticationException(code: 'invalid_redirect_uri')`. Use `https://` in production or an explicit loopback IP (`http://127.0.0.1:<port>/callback.html` or `http://[::1]:<port>/callback.html`) for local development.
- **Popup callback page:** Host a small `callback.html` that posts `window.location.search` to `window.opener` using `window.location.origin`. See the [Web setup instructions](https://github.com/brim-borium/spotify_sdk#platform-setup).
- **Platform boundaries:** `SpotifySdk.setName(...)` is supported on Web. Mobile App Remote `ContentApi` methods (`getRecommendedContentItems`, `getChildrenOfContentItem`, `playContentItem`) throw `SpotifyUnimplementedException` on Web.
