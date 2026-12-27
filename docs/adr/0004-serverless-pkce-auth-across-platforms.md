# 4. Serverless OAuth 2.0 PKCE Authentication Across Platforms

- **Status**: Accepted
- **Date**: 2026-12-24
- **Updates**: [ADR-0001](0001-web-vs-native-token-requirements.md)

## Context

Spotify removed the OAuth Implicit Grant flow (`response_type=token`) on November 27, 2025, requiring public clients (mobile, web, and desktop) to use the **Authorization Code with PKCE (`S256`)** flow. Previously in `spotify_sdk`:

1. **Android** called `AuthorizationRequest.Builder(..., AuthorizationResponse.Type.TOKEN, ...)`, relying on the deprecated implicit grant type and returning a short-lived, non-refreshable access token.
2. **iOS** routed `getAccessToken` through `SPTAppRemote.authorizeAndPlayURI(...)`, forcing Spotify to launch and begin audio playback just to obtain a Web API access token ([#86](https://github.com/brim-borium/spotify_sdk/issues/86)), while also returning a non-refreshable token.
3. **Web** already delegated OAuth 2.0 PKCE and single-flight token refresh to `SpotifyAuthClient` in `spotify_sdk_auth`.

In addition, Spotify's June–July 2026 refresh-token policy caps third-party Authorization Code & PKCE refresh tokens at an absolute 6-month (180-day) lifetime from original user authorization (not extended on refresh), failing with HTTP `400` (`invalid_grant`) upon expiry or revocation.

## Decision

Unify OAuth 2.0 PKCE token acquisition and refresh across Android, iOS, and Web on top of pure-Dart `spotify_sdk_auth`, while keeping mobile App Remote IPC and backend token-swap flows explicitly separated:

1. **Pure-Dart PKCE Core (`spotify_sdk_auth`)**:
   - All cryptographic PKCE generation (`SpotifyPkce.createPair`, `S256`), CSRF `state` verification, redirect URI validation (`RedirectUriValidator`), direct client-side `/api/token` code exchange (`SpotifyAuthClient.exchangeAuthCode`), refresh-token rotation persistence, single-flight token refresh (`SpotifyAuthClient.getValidAccessToken`), and pluggable persistence (`SpotifyTokenStore`) live in `spotify_sdk_auth`.
   - When a refresh attempt fails with `SpotifyAuthenticationException(code: 'invalid_grant')` (e.g., after Spotify's 6-month absolute refresh token lifetime or user revocation), `SpotifyAuthClient.getValidAccessToken` automatically clears the cached and persisted token before rethrowing so host apps avoid retry loops and can prompt interactive re-authorization.
   - When `scope` is omitted (`null`), `SpotifySdk.authorize` requests sensible default playback and library scopes (`app-remote-control` plus `SpotifyAuthClient.defaultScopes` on mobile; `SpotifyAuthClient.defaultScopes` on Web). Passing an explicit empty string (`scope: ''`) omits the `scope` query parameter rather than sending an empty `scope=`.

2. **Unified Pigeon Native Auth Primitive (`SpotifyHostApi.authorizePkce`)**:
   - Replace the legacy native `getAccessToken` Pigeon method with `authorizePkce(PkceAuthRequestDto) -> PkceAuthResultDto`.
   - **Android (`AuthHandler.kt`)**:
     - Builds `AuthorizationRequest.Builder(clientId, AuthorizationResponse.Type.CODE, redirectUrl)` with `.setState(state)`, `.setShowDialog(showDialog)`, normalized `.setScopes(...)`, and `.setPkceInformation(PKCEInformation.sha256(codeVerifier, codeChallenge))`, launching `AuthorizationClient.openLoginActivity(...)`.
     - Preserves native Spotify app SSO via `com.spotify.android:auth:5.0.0` (`SpotifyNativeAuthUtil` forwards `CODE_CHALLENGE` and `CODE_CHALLENGE_METHOD=S256` without sending `codeVerifier` over IPC, falling back to Custom Tabs/browser when Spotify is not installed or when the Spotify app rejects native PKCE SSO with `AUTHENTICATION_SERVICE_UNAVAILABLE`).
     - Maps both `AuthorizationResponse.Type.CANCELLED` and `Activity.RESULT_CANCELED` with `Type.EMPTY` (working around `AuthorizationClient.getResponse` converting non-`RESULT_OK` intents to `Type.EMPTY`) to `SpotifyUserCancelledException`.
     - Pre-validates `RedirectUriReceiverActivity` via `PackageManager.queryIntentActivities` before starting `LoginActivity` (in addition to catching synchronous `IllegalStateException`) so missing or mismatched manifest intent-filters surface an actionable `SpotifyAuthenticationException` instead of crashing `LoginActivity.onCreate()`.
     - Returns `PkceAuthResultDto(code, state)` (from native SSO) or `PkceAuthResultDto(callbackUrl)` (from Custom Tabs fallback) to `PigeonSpotifySdk` for state validation and client-side code exchange via `SpotifyAuthClient`.
   - **iOS (`OAuthHandler.swift`)**:
     - Presents a silent browser PKCE session using `ASWebAuthenticationSession` without invoking `SPTAppRemote.authorizeAndPlayURI(...)`, eliminating unwanted audio playback ([#86](https://github.com/brim-borium/spotify_sdk/issues/86)).
     - Uses `ASWebAuthenticationSession(url:callback:completionHandler:)` with `.https(host:path:)` or `.customScheme(_:)` on iOS 17.4+, and falls back to `ASWebAuthenticationSession(url:callbackURLScheme:completionHandler:)` for custom URL schemes on iOS 13.0–17.3 (rejecting unsupported `https://` callbacks on iOS < 17.4 with an actionable error).
     - Resolves `ASPresentationAnchor` from the active foreground `UIWindowScene` (`scene.keyWindow` on iOS 15+) before calling `session.start()`, avoiding deprecated `UIApplication.shared.keyWindow` and unattached-window `.presentationContextInvalid` failures.
     - Returns `PkceAuthResultDto(callbackUrl)` to `PigeonSpotifySdk`, where `SpotifyPkce.parseCallbackUri` validates CSRF `state` and `error=access_denied` identically to Web and Desktop before exchanging the code client-side.

3. **Public Dart API & Separation from App Remote IPC (Updating ADR-0001)**:
   - `SpotifySdkPlatform` implements `SpotifyAccessTokenProvider` and exposes:
     - `SpotifySdk.authorize(...) -> Future<SpotifyToken>` (full refreshable token bundle with `accessToken`, `refreshToken`, `expiry`, `scope`, optional `showDialog` and iOS `prefersEphemeralSession`).
     - `SpotifySdk.getValidAccessToken({bool forceRefresh = false}) -> Future<String>` (returns a valid bearer token with automatic single-flight refresh).
     - `SpotifySdk.configureAuth({SpotifyTokenStore? tokenStore, SpotifyAuthClient? authClient})` (plugs in persistent storage such as `flutter_secure_storage` once at app startup).
     - `SpotifySdk.clearAuth() -> Future<void>` (clears cached and persisted PKCE tokens across Android, iOS, and Web without tearing down a mobile App Remote IPC session).
   - `SpotifySdk.getAccessToken(...) -> Future<String>` now delegates to `authorize(...)` across Android, iOS, and Web, returning `token.accessToken` silently on iOS and via `Type.CODE` + PKCE on Android (`spotifyUri` and `asRadio` are retained for backwards compatibility and ignored).
   - **App Remote IPC remains separate**: `SpotifySdk.connectToSpotifyRemote(...)` continues to manage local IPC to the installed Spotify mobile app. On iOS, passing a PKCE-obtained access token (with the `app-remote-control` scope) to `connectToSpotifyRemote(accessToken: ...)` connects without app-switching **only when Spotify is already running in the background**; waking a terminated or suspended Spotify app still requires calling `connectToSpotifyRemote` without `accessToken` (`authorizeAndPlayURI`).
   - **Backend Token Swap remains separate**: `SpotifySdk.getSwapToken(...)` continues to return a raw non-PKCE authorization code on Android (`Type.CODE` without `PKCEInformation`) and iOS (`SPTSessionManager`) for architectures that exchange codes on a confidential backend using a `client_secret` (on Web, `getSwapToken` delegates to PKCE `authorize` and returns the access token).

## Consequences

- **Zero Backend Required**: Mobile, Web, and Desktop apps obtain refreshable OAuth 2.0 tokens directly against Spotify's `/api/token` endpoint with RFC 7636 PKCE (`S256`).
- **No Unwanted Playback on iOS**: Calling `SpotifySdk.authorize` or `SpotifySdk.getAccessToken` on iOS never launches Spotify or starts audio playback ([#86](https://github.com/brim-borium/spotify_sdk/issues/86)).
- **Android Native SSO Preserved**: Android keeps one-tap Spotify app SSO when Spotify is installed (note: very old Spotify Android APKs below `versionCode` `132384743` may not recognize PKCE intent extras on `Type.CODE` requests; users should keep Spotify up to date).
- **Android Manifest Requirement**: `android-auth:5.0.0` enforces a matching `com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity` `<intent-filter>` at runtime even when the Spotify app is installed; apps must configure `scheme`, `host`, optional `path`/`pathPrefix`, and `android:autoVerify="true"` (for HTTPS App Links only).
- **Behavioral Change for iOS `getAccessToken` Callers**: Apps that previously relied on `getAccessToken` implicitly connecting `SPTAppRemote` on iOS must call `connectToSpotifyRemote(...)` explicitly when local App Remote playback control is needed.
