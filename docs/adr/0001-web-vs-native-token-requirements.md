# 1. Web vs Native Access Token Requirements for Remote Connection

- **Status**: Accepted (updated by [ADR-0004](0004-serverless-pkce-auth-across-platforms.md))
- **Date**: 2026-07-31

## Context

The `spotify_sdk` plugin bridges native Spotify SDK capabilities across Android, iOS, and Web. On mobile platforms (Android and iOS), connection to Spotify is established via local IPC (Inter-Process Communication) to the installed Spotify application. The native Mobile App Remote SDK handles authorization and authentication out of band with the Spotify client app.

On the Web platform, Spotify does not provide a local IPC app remote. Playback control is instead driven by the Web Playback SDK in the browser, which requires an active, valid OAuth access token provided directly during player initialization.

## Decision

We accept a platform-dependent token lifecycle requirement for `connectToSpotifyRemote`:

1. On **iOS and Android**, `accessToken` is optional when calling `connectToSpotifyRemote`, as the underlying native App Remote SDK initiates IPC authentication with the installed Spotify application.
2. On **Web**, `accessToken` is optional when calling `connectToSpotifyRemote`: if omitted, `SpotifySdkPlugin` runs serverless PKCE via `SpotifyAuthClient.authorize(...)` (with `BrowserWindowAdapter`) automatically; if an explicit `accessToken` is passed (either from `SpotifySdk.authorize(...)` or an external OAuth flow), `WebPlaybackSession` forwards it to the Web Playback SDK without triggering a second OAuth popup.
3. If an `accessToken` is provided on native platforms, it is passed to the native remote session (on iOS, calling `SPTAppRemote.connect()` directly without `authorizeAndPlayURI`, which succeeds only when the Spotify app is already active in the background) and is not required for standard IPC connection startup.
4. For Web API authentication across Android, iOS, and Web, OAuth token acquisition (`SpotifySdk.authorize`, `SpotifySdk.getAccessToken`, `SpotifySdk.getValidAccessToken`, and `SpotifySdk.clearAuth`) is decoupled from mobile App Remote IPC and uses serverless OAuth 2.0 PKCE via `spotify_sdk_auth` — see [ADR-0004](0004-serverless-pkce-auth-across-platforms.md).

## Consequences

- **Developer Experience**: Host applications targeting Web can either let `connectToSpotifyRemote` trigger PKCE automatically, pass a token from `SpotifySdk.authorize(...)` to avoid a second popup while keeping auto-refresh, or supply an externally managed OAuth token.
- **Error Handling**: `ConnectionStatus` on Web reflects authentication failure or token expiration errors distinct from IPC connection drops on mobile.
- **API Contract**: The `accessToken` parameter on `SpotifySdk.connectToSpotifyRemote` remains optional across all platforms.
