## 5.0.0-rc.0

First release candidate of `spotify_sdk_auth`, the pure-Dart, WASM-ready OAuth 2.0 PKCE auth package behind [`spotify_sdk`](https://pub.dev/packages/spotify_sdk). Works standalone in CLI, desktop, and custom `http`/`dio` apps.

- Client-side RFC 7636 PKCE (`S256`), CSRF `state` verification, and code exchange (`SpotifyAuthClient`, `SpotifyPkce`) over a pluggable `SpotifyOAuthAdapter` seam (`SpotifyAuthorizationRequest` and sealed `SpotifyAuthorizationResult`).
- Single-flight token refresh (`SpotifyAccessTokenProvider`) with a 60-second leeway and automatic cleanup on `invalid_grant` (180-day cap).
- Pluggable persistence (`SpotifyTokenStore`, `InMemorySpotifyTokenStore`, `BrowserSpotifyTokenStore`, `CallbackSpotifyTokenStore`).
- Redirect URI validation (`RedirectUriValidator`, rejecting `http://localhost`) and ephemeral `127.0.0.1` / `[::1]` callback capture (`LoopbackOAuthAdapter`).
- Pure-Dart `SpotifyException` hierarchy with HTTP `429` (`Retry-After`, `QUOTA_EXCEEDED`), `403` (`PREMIUM_REQUIRED` and player restriction codes like `VOLUME_CONTROL_DISALLOW` -> `SpotifyPlaybackException`), `invalid_redirect_uri`, and OAuth cancellation mapping.

## 5.0.0-dev.6

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**(auth): harden cross-platform PKCE auth, remove deprecated v4 APIs, and improve docs & example UX (#354).

    * fix(auth): add Android PKCE browser fallback, cross-platform redirect validation, and example UX fixes
    
    * docs(readme): clarify auth/control flows and improve example volume & auth UX
    
    * feat(auth)!: remove deprecated v4 compatibility APIs and add auth architecture docs
    
    Remove deprecated v4 compatibility shims ahead of stable v5.0.0 so authorize() is the single recommended serverless PKCE entry point, add visual architecture documentation (README ASCII diagram and docs/auth-and-architecture.md Mermaid guide), and update docs/migration-v5.md, docs/api-matrix.md, ADRs, and tests.
    
    BREAKING CHANGE:
    - Removed SpotifySdk.getAccessToken(...) and SpotifySdkPlatform.getAccessToken(...). Use SpotifySdk.authorize(...) + SpotifySdk.getValidAccessToken() + SpotifySdk.clearAuth() instead, and call SpotifySdk.connectToSpotifyRemote(...) explicitly for mobile App Remote IPC.
    - Removed the unused spotifyUri parameter from SpotifySdk.getCapabilities() and SpotifySdkPlatform.getCapabilities().
    - Removed SpotifyException.fromPlatformException(...). Use SpotifyPlatformExceptionMapper.fromPlatformException(...) on Flutter or SpotifyException.fromException(...) / SpotifyException.fromErrorCode(...) in pure Dart.
    
    * fix(auth): unify invalid_redirect_uri errors, extract browser fallback, and clean up review items


## 5.0.0-dev.5

 - **FIX**(native): guard iOS/Android App Remote command execution against nil-API hangs and enforce error-code parity (#344) (#352).

## 5.0.0-dev.4

> Note: This release has breaking changes.

 - **BREAKING** **REFACTOR**(auth): widen SpotifyOAuthAdapter seam and unify Mobile/Web PKCE in SpotifyAuthClient (#338) (#346).

    * refactor(auth)!: widen SpotifyOAuthAdapter seam and unify Mobile/Web PKCE in SpotifyAuthClient
    
    - Introduce SpotifyAuthorizationRequest and SpotifyAuthorizationResult.code in spotify_sdk_auth.
    - Route PigeonSpotifySdk.authorize through SpotifyAuthClient.authorize via a private _PigeonOAuthAdapter, deleting ~100 lines of duplicated PKCE orchestration.
    - Add SpotifyAuthClient.matchesStoredAccessToken for uniform storage-only managed-token detection across Mobile and Web.
    - Remove drifting Web _validateCredentials so empty redirectUrl throws invalid_redirect_uri consistently everywhere.
    
    
    
    * refactor(auth): seal SpotifyAuthorizationResult and clean up review findings
    
    - Model SpotifyAuthorizationResult as a sealed union (SpotifyCallbackAuthorizationResult / SpotifyCodeAuthorizationResult) and return covariant result subtypes from LoopbackOAuthAdapter and OAuthWindowAdapterBridge.
    - Remove the empty-string code sentinel in _PigeonOAuthAdapter by throwing missing_code directly when result.code is absent.
    - Extract SpotifyAuthClient.validateCredentials and deduplicate scope resolution in SpotifyAuthClient; call validateCredentials from Web connectToSpotifyRemote.
    - Return SpotifyCodeAuthorizationResult directly from OAuthWindowAdapterBridge instead of synthesizing a callback URI.
    - Drop unused prefersEphemeralSession plumbing from Web _authorizeInternal and SpotifyAuthSession.authorize.


## 5.0.0-dev.3

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**(ux): v5.0.0 onboarding, PKCE & migration guide audit, API ergonomics polish, and CI guardrails (#321) (#333).

    * feat(ux)!: v5.0.0 onboarding, PKCE & migration guide audit, API ergonomics polish, and CI guardrails (#321)
    
    BREAKING CHANGE:
    - Renamed ContentType to SpotifyContentType to avoid top-level name collisions with dart:io's ContentType.
    - Added SpotifySdk.clearAuth() / SpotifySdkPlatform.clearAuth() for clearing cached and persisted PKCE tokens across Android, iOS, and Web.
    - Omitting scope on mobile SpotifySdk.authorize() now defaults to PigeonSpotifySdk.defaultScopes (aligned with Web's defaultScopes); pass scope: '' to omit the OAuth scope parameter.
    - Deprecated unused spotifyUri parameter on getCapabilities (now optional, tracked for v6.0.0 removal in #328).
    
    Also includes:
    - Full README.md, spotify_sdk_auth/README.md, subpackage READMEs, and v4.x -> v5.0.0 migration guide overhaul.
    - Web external accessToken support across player and Connect REST while preserving PKCE auto-refresh, plus OAuth postMessage origin validation.
    - Android manifest cleanup (remove dead v1.x LoginActivity, add INTERNET permission) and iOS scope trimming (commas + whitespace) + Swift warning fix + offline-safe prepare-iOS-SDK.sh.
    - Example app v5.0.0 polish (PKCE configureAuth/refresh/clear, ReconnectPolicy + SpotifyConnectionState UI, ContentApi breadcrumbs, live LogConsoleSheet, cached artwork, widget tests).
    - GLOSSARY.md domain alignment and ADRs 0001-0007 refresh.
    - CI/Melos guardrails: melos run test:ios (43 XCTests), 6-package publish:dry-run validator, separate README/codegen drift checks, CHANGELOG PR guard, pana in release.yml, and Dependabot for spotify_sdk_auth.
    
    Part of #302
    
    * docs(readme): streamline README for pub.dev (Make a README) and extract migration & API docs


## 5.0.0-dev.2

> Note: This release has breaking changes.

 - **FEAT**(lifecycle): add opt-in mobile App Remote auto-reconnect and lifecycle resilience (#332).
 - **BREAKING** **FEAT**(auth): migrate Android to Type.CODE + PKCEInformation and add iOS silent ASWebAuthenticationSession PKCE (#330).

    Migration:
    - **iOS**: `SpotifySdk.getAccessToken()` and `SpotifySdk.authorize()` now run silently via `ASWebAuthenticationSession` without launching Spotify or starting audio playback. If your app previously relied on `getAccessToken()` to also establish an App Remote IPC connection, call `SpotifySdk.connectToSpotifyRemote()` explicitly when local playback control is needed. Custom URL schemes work on iOS 13.0+; HTTPS Universal Link callbacks require iOS 17.4+ and Associated Domains.
    - **Android**: `getAccessToken()` and `authorize()` now authenticate via `AuthorizationResponse.Type.CODE` with `PKCEInformation.sha256` (preserving native Spotify app SSO in `android-auth:5.0.0`) and exchange the code client-side. Ensure `com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity` is declared in `AndroidManifest.xml` with a matching `<intent-filter>` (omit `android:path*` for empty-path URIs such as `spotify-sdk://auth`; prefer `android:path` or `android:pathPrefix` when a path is present; set `android:autoVerify="true"` only for `https://` App Links).
    - **Refreshable tokens & 6-month expiry**: Call `SpotifySdk.authorize()` to receive the full `SpotifyToken` (`accessToken`, `refreshToken`, `expiry`), `SpotifySdk.getValidAccessToken()` for automatic single-flight refresh, and optional `SpotifySdk.configureAuth(tokenStore: ...)` for persistent secure storage. Handle `SpotifyAuthenticationException` with `code == 'invalid_grant'` by prompting `SpotifySdk.authorize()` again (Spotify caps PKCE refresh tokens at 180 days from original authorization; stale tokens are cleared automatically).
    - **Custom `SpotifySdkPlatform` mocks/subclasses**: Implement `authorize`, `getValidAccessToken`, and `configureAuth`.


## 5.0.0-dev.1

 - **FIX**(platform_interface): add missing meta dependency for Pigeon generated code.

## 5.0.0-dev.0

> Note: This release has breaking changes.

 - **FEAT**(auth): extract pure-Dart spotify_sdk_auth package with serverless PKCE, token store, and loopback adapter (#327).
 - **BREAKING** **REFACTOR**(bridge): migrate Android and iOS platform channels to Pigeon (#329).

    Migration:
    - Apps using the public `SpotifySdk` API, models, and streams require no code changes.
    - Custom subclasses or tests importing `MethodChannelSpotifySdk`, `PlatformChannelGateway`, or `platform_channels.dart` should target `SpotifySdkPlatform` / `PigeonSpotifySdk` instead.


## 4.5.0

 - Initial workspace extraction of pure-Dart `spotify_sdk_auth` package.
