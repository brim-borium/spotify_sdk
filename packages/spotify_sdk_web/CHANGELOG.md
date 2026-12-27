## 5.0.0-rc.0

 - Release candidate `v5.0.0-rc.0` (API frozen ahead of stable `v5.0.0`).
 - Exports `WebPlaybackSdkAdapter`, `BrowserWebPlaybackSdkAdapter`, `WebPlaybackPlayerHandle`, and `WebPlaybackPlayerEvents` from `package:spotify_sdk_web/spotify_sdk_web.dart` so callers constructing `SpotifySdkPlugin(playbackSdkAdapter: ...)` do not need `src/` imports.
 - Bumps `spotify_sdk_auth` and `spotify_sdk_platform_interface` constraints to `^5.0.0-rc.0`.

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

> Note: This release has breaking changes.

 - **BREAKING** **REFACTOR**(platform_interface): unify Track JSON parsing and remove dead pre-Pigeon enum extensions (#345) (#353).

    * refactor(platform_interface)!: unify Track JSON parsing and remove dead pre-Pigeon enum extensions (#345)
    
    
    * fix(platform_interface): preserve explicit isPodcast flag and clean up Track parsing & tests (#345)
    
    - Respect explicit isPodcast/is_podcast boolean in Track.fromJson instead of unconditionally overriding with isEpisode
    - Extract _asMap/_asBool helpers and delegate album/artist deserialization to Album.fromJson/Artist.fromJson
    - Split PlaybackQueue, ImageDimension, and PodcastPlaybackSpeed tests out of track_test.dart into dedicated test files


## 5.0.0-dev.4

> Note: This release has breaking changes.

 - **BREAKING** **REFACTOR**(web): consolidate Web Playback Player lifecycle into WebPlaybackSession and fix Web REST httpClient leak (#340) (#348).

    * refactor(web)!: consolidate Web Playback Player lifecycle into WebPlaybackSession and fix Web REST httpClient leak
    
    - Consolidate WebSdkLoader, WebPlayerManager, WebPlayerDispatcher, and Web player lifecycle/capabilities/user-status/local-routing state into WebPlaybackSession backed by the single WebPlaybackSdkAdapter / BrowserWebPlaybackSdkAdapter JS-interop seam.
    - Remove circular callbacks, the dead connectionStatusEventController parameter, and @visibleForTesting lifecycle backdoors from SpotifySdkPlugin.
    - Load spotify-player.js lazily only when establishing a Web Playback Player connection (never on disconnect(), no-ops, or pure REST/library/artwork calls), with full listener/player cleanup on timeout or early error.
    - Forward shared httpClient from SpotifySdkPlugin into SpotifyWebApiClient, add explicit close() ownership lifecycle to SpotifyWebApiClient and SpotifySdkPlugin, and replace raw device_id string interpolation with safe Uri.https query encoding.
    - Replace anemic unit tests with focused behavioral tests through SpotifySdkPlugin and BrowserWebPlaybackSdkAdapter covering ready, not_ready, player_state_changed, account_error, authentication_error, timeout cleanup, lazy SDK loading, and local-vs-remote volume routing.
    
    
    
    * fix(web): address PR #348 review findings for WebPlaybackSession and close() ownership

 - **BREAKING** **REFACTOR**(web): collapse Web PKCE auth stack onto spotify_sdk_auth and remove exported test fakes (#337) (#347).

    * refactor(web)!: collapse Web PKCE auth stack onto spotify_sdk_auth and remove exported test fakes
    
    - Make BrowserWindowAdapter implement SpotifyOAuthAdapter directly, returning the raw callback Uri so SpotifyAuthClient parses and validates code/state/error once while keeping strict event.origin checks.
    - Remove OAuthWindowAdapter, OAuthWindowAdapterBridge, FakeWindowAdapter (from lib/), AuthSessionStorage, BrowserAuthStorage, InMemoryAuthStorage, and SpotifyAuthSession.
    - Wire SpotifyAuthClient and BrowserSpotifyTokenStore directly into SpotifySdkPlugin and SpotifyWebApiClient, keeping the small private _WebTokenProvider external-token override for connectToSpotifyRemote(accessToken: ...).
    - Replace layered pass-through tests with focused BrowserWindowAdapter and SpotifySdkPlugin behavioral tests.
    - Document spotify_sdk_web export removals in docs/migration-v5.md and update API matrix, ADR-0001, dartdocs, and Web rules.
    
    
    
    * chore(ci): make pana CI/release-only locally and scopeable via Melos
    
    - Mark melos run pana as CI/release-only in AGENTS.md and CONTRIBUTING.md so local development skips slow full-workspace pana runs.
    - Migrate pubspec.yaml pana script to Melos 8 exec with packageFilters (noPrivate: true), supporting --scope=<pkg> and --diff=<ref>.
    - Scope PR pana CI job in .github/workflows/pull_request.yml to changed publishable packages and their dependents (--diff + --include-dependents --post-filter=no-private), keeping full verification on push to main and release.yml.
    
    * refactor(web): address review findings for naming and managed-token test
    
    - Rename src/auth/oauth_window_adapter.dart to browser_window_adapter.dart.
    - Rename stale authSession/_authSession parameter and field to tokenProvider/_tokenProvider in SpotifyWebApiClient and WebPlayerManager (and update docs/migration-v5.md).
    - Convert mutating _activeAuthClient getter in SpotifySdkPlugin to explicit _syncAndGetAuthClient() method.
    - Update managed-token auto-refresh test in spotify_sdk_web_test.dart to use authClient.saveToken() instead of webPlugin.configureAuth() so _externalAccessToken regressions are caught.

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
 - **FEAT**(controls): expose Volume, Connect Devices/Transfer, Queue inspection, and native ContentApi (#331).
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

 - **FEAT**: v4.5.0 compliance & parity patch (typed exceptions, Web /v1/me/library, iOS SPTSessionManager & podcast speed, 160/160 pana gate, CI hardening) (#325).

## 4.4.1

 - Bump version to keep all packages in the workspace in lockstep.

## 4.4.0

 - **FEAT**(deps): upgrade Flutter to 3.50.0 and update Dart and Gradle dependencies (#291).

## 4.3.4

 - Bump version to keep all packages in the workspace in lockstep.

## 4.3.3

 - Bump version to keep all packages in the workspace in lockstep.

## 4.3.2

 - **FIX**: upgrade flutter to 3.47.6, update dependencies to very_good_analysis 11.0.0, and establish coding standards (#274).

## 4.3.1

 - **FIX**: upgrade flutter to 3.47.6, update dependencies to very_good_analysis 11.0.0, and establish coding standards (#274).

## 4.3.0

 - **FEAT**: upgrade to Flutter 3.47.1 and update dependencies (#268).

## 4.2.1

 - **REFACTOR**: harden monorepo pipeline, unify release gates & optimize web event dispatcher (#264).

## 4.2.0

 - **FEAT**: add test coverage report step summary, sticky PR comment, and ign… (#258).

## 4.1.0

 - **FEAT**: release version 4.0.0 with native iOS playback features and improved pub.dev Pana compliance across all packages.

## 4.0.0

 - **FEAT**: update version to 4.0.0 and update package description length for pub.dev Pana compliance.

## 4.0.0-dev.4

> Note: This release has breaking changes.

 - **REFACTOR**: web plugin deepening (#257).
 - **REFACTOR**: introduce PlatformChannelGateway to centralize method chann… (#256).
 - **BREAKING** **FEAT**: update all to latest (#251).

## 3.0.0

> Note: This release has breaking changes.

 - **REFACTOR**: introduce PlatformChannelGateway to centralize method chann… (#256).
 - **BREAKING** **FEAT**: update all to latest (#251).

## 2.0.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: update all to latest (#251).

## 1.0.0
* Initial release of Web platform implementation.
