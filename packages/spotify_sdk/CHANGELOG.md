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

 - **REFACTOR**(android): consolidate App Remote session teardown, collapse stream subclasses, and drop JitPack kotlin-events (#343) (#351).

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

 - Bump version to keep all packages in the workspace in lockstep.

## 5.0.0-dev.0

 - Bump version to keep all packages in the workspace in lockstep.

## 4.5.0

 - **FEAT**: v4.5.0 compliance & parity patch (typed exceptions, Web /v1/me/library, iOS SPTSessionManager & podcast speed, 160/160 pana gate, CI hardening) (#325).

## 4.4.1

 - **FIX**(ios): distinguish authorizeAndPlayURI launch failures from missing Spotify app (#300).

## 4.4.0

 - **FEAT**(deps): upgrade Flutter to 3.50.0 and update Dart and Gradle dependencies (#291).

## 4.3.4

 - Bump version to keep all packages in the workspace in lockstep.

## 4.3.3

 - **FIX**(spotify_sdk): fix capitalization of Spotify Remote in class docstring.

## 4.0.2

 - **FIX**: upgrade flutter to 3.47.6, update dependencies to very_good_analysis 11.0.0, and establish coding standards (#274).

## 4.0.1

 - **FIX**: upgrade flutter to 3.47.6, update dependencies to very_good_analysis 11.0.0, and establish coding standards (#274).

## 4.0.0

A major release bringing federated monorepo architecture, zero-configuration Android setup, Spotify Android Auth SDK 5.0.0, native iOS playback feature parity, typed domain exception hierarchy, Web Playback SDK with modern `package:web` / WASM support, and compatibility with Flutter 3.47.1 & Dart 3.13.

### ⚠️ Breaking Changes & Migration Guide

#### 1. Android Zero-Configuration SDK Auto-Download
* **What changed**: The plugin now automatically resolves and downloads the native Spotify App Remote SDK binary during Gradle compilation.
* **Migration**:
  * Remove `dart run spotify_sdk:android_setup` from any setup scripts (deprecated & removed).
  * Remove `include ':spotify-app-remote'` from `android/settings.gradle` / `android/settings.gradle.kts`.
  * Delete the legacy `android/spotify-app-remote` folder if present from previous installations.

#### 2. Android Auth SDK v5.0.0 Migration
* **What changed**: Upgraded from Spotify Android Auth 2.x to `com.spotify.android:auth:5.0.0`. Manifest placeholders (`redirectSchemeName`, `redirectHostName`) are no longer used.
* **Migration**:
  * In `android/app/src/main/AndroidManifest.xml`, register `RedirectUriReceiverActivity` directly inside `<application>`:
    ```xml
    <activity
        android:name="com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity"
        android:exported="true">
        <intent-filter>
            <action android:name="android.intent.action.VIEW" />
            <category android:name="android.intent.category.DEFAULT" />
            <category android:name="android.intent.category.BROWSABLE" />
            <data
                android:scheme="your-redirect-scheme"
                android:host="your-redirect-host" />
        </intent-filter>
    </activity>
    ```

#### 3. Structured Domain Exceptions (`SpotifyException`)
* **What changed**: Replaced generic, untyped `PlatformException`s with a structured domain exception hierarchy inheriting from `SpotifyException` (`SpotifyAuthenticationException`, `SpotifyConnectionException`, `SpotifyPlaybackException`, `SpotifyUnsupportedException`, `SpotifyRateLimitException`, `SpotifyUnknownException`).
* **Migration**:
  * Catch typed `SpotifyException` subclasses instead of relying on `PlatformException.code` string matching:
    ```dart
    try {
      await SpotifySdk.connectToSpotifyRemote(...);
    } on SpotifyAuthenticationException catch (e) {
      // Authentication failure
    } on SpotifyConnectionException catch (e) {
      // Connection failure
    } on SpotifyException catch (e) {
      // General domain exception
    }
    ```

#### 4. Web Migration to `package:web` (WASM Ready)
* **What changed**: Migrated from legacy `dart:html` to `package:web` and `dart:js_interop`.
* **Migration**: No consumer code changes needed. Fully compatible with WebAssembly (`--wasm`) builds in Flutter 3.47+.

#### 5. Platform Minimums
* **Flutter**: `>=3.47.1` | **Dart**: `>=3.13.0 <4.0.0`
* **Android**: minSdk `24`, Gradle `9.7+`, Kotlin `2.4.10+`
* **iOS**: Minimum deployment target iOS `15.0+`

---

### ✨ Features & Improvements

* **Centralized Bridge Pattern**: Introduced `PlatformChannelGateway` and centralized constants across Dart, Android (`SpotifySdkConstants.kt`), iOS (`SpotifySdkConstants.swift`), and Web.
* **Synchronized Event Streams**: Full support for all 5 standard event channels across all platforms (`player_state`, `player_context`, `connection_status`, `capabilities`, `user_status`).
* **iOS Playback Parity**: Added `getCrossFadeState`, `switchToLocalDevice`, universal links restoration handler, and enhanced repeat/shuffle control.
* **Web PKCE OAuth**: Complete PKCE authorization flow with token refresh and Spotify Web Playback SDK streaming.
* **Code Quality**: 100% test coverage for platform delegation & web clients; `very_good_analysis` strict linting throughout.

## 4.0.0-dev.8

 - **FEAT**: upgrade to Flutter 3.47.1 and update dependencies (#268).

## 4.0.0-dev.7

 - **FEAT**(exceptions): introduce structured domain exceptions for Spotify SDK (#265).

## 4.0.0-dev.6

 - **FEAT**: update to gradle 9 (#261).
 - **FEAT**: add test coverage report step summary, sticky PR comment, and ign… (#258).

## 4.0.0-dev.5

 - **FEAT**: release version 4.0.0 with native iOS playback features and improved pub.dev Pana compliance across all packages.

## 4.0.0-dev.4

 - **DOCS**: align README API tables with true platform support matrices and Dart API method names (`getCrossFadeState`, `switchToLocalDevice`).
 - **FEAT**: update pubspec description for pub.dev Pana compliance and target sub-packages `^4.0.0`.
 - **REFACTOR**: web plugin deepening (#257).

## 4.0.0-dev.3

> Note: This release has breaking changes.

 - **REFACTOR**: introduce PlatformChannelGateway to centralize method chann… (#256).
 - **FIX**: resolve Web/WASM, SwiftPM and Kotlin scoring warnings on pub.dev (#254).
 - **BREAKING** **FEAT**: update all to latest (#251).

## 4.0.0-dev.2

> Note: This release has breaking changes.

 - **FIX**: resolve Web/WASM, SwiftPM and Kotlin scoring warnings on pub.dev (#254).
 - **BREAKING** **FEAT**: update all to latest (#251).

## 4.0.0-dev.1
* **BREAKING: Android Zero-Configuration SDK Auto-Download**:
  * The plugin now automatically downloads the Spotify App Remote SDK AAR binary during compilation, storing it in a local Maven repository (`m2repository`) within the plugin folder.
  * The manual `dart run spotify_sdk:android_setup` command is deprecated and has been removed.
  * Users no longer need to add `include ':spotify-app-remote'` to their `settings.gradle` file. Existing users should delete the `android/spotify-app-remote` folder and remove it from `settings.gradle`.
* **BREAKING: Spotify Android Auth SDK v5.0.0 Migration**:
  * Upgraded to `com.spotify.android:auth:5.0.0`.
  * Removed support for `manifestPlaceholders` in `build.gradle`.
  * Existing and new users must explicitly register `com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity` (note the `.browser.` in the package path) in their `AndroidManifest.xml` file.
* **Modernization & Code Cleanups**:
  * Cleaned up core dependencies by removing legacy setup scripts and their packages (`logger` and `http`).
  * Updated to latest Dart and Flutter conventions and best practices:
    * **Dart SDK**: Updated to `^3.10.0` (was `^3.8.0`) - enables modern language features (pattern matching, records, sealed classes).
    * **Web Platform**: Migrated from `dart:html` to `package:web` for modern type-safe browser APIs.
    * **Linting**: Replaced manual lint configuration with `very_good_analysis` package.
    * **Conventions**: Constants now use lowerCamelCase (not UPPER_CASE) per modern Dart conventions.


## 3.0.2
* chore: update deprications (#224)

## 3.0.1
* **BREAKING**: `isSpotifyAppActive` is removed from iOS and Android (#222) and therefore removed from the sdk
* chore: Bump native iOS SDK to 3.0.0 (#222)

## 3.0.0
* All changes from dev builds
* chore: Bump native iOS SDK to 1.2.4 (#208)
* chore: Update Spotify iOS SDK to v2.1.7 (#216)
* chore: Update android versions (#219)

## 3.0.0-dev.3
* Fix: prevent multiple iOS initializations (#203)
* Chore: Update libraries (#202)
* Feat: Automatic setup of the android integration of the spotify_sdk (#204)

## 3.0.0-dev.2
* Feat: add set podcastPlaybackSpeed and switchToLocalDevice for android (#160)

## 3.0.0-dev.1
* **BREAKING**:feat: update spotify.android:auth from 1.2.6 to 2.1.0 and spotify.app.remote from 0.7.2 to 0.8.0
  In the app/build.gradle add the following to the default config for auth to work as described [here](https://github.com/spotify/android-auth#integrating-the-library-into-your-project)
  ```groovy
  defaultConfig {
          manifestPlaceholders = [redirectSchemeName: "spotify-sdk", redirectHostName: "auth"]
          ...
      }
  ```
* Update android target sdk to 34

## 2.3.1
* Fix: null album when getting advertisement on android (#179)
* Fix: queue endpoint for web (#167)
* Update license to apache-2.0

## 2.3.0
* iOS, Android and Web
  * getAuthenticationToken is deprecated in favor of getAccessToken
* Android:
  * `spotify-auth` SDK is now retrieved via Maven Central instead of being sourced from an AAR file
    * Steps to remove the `spotify-auth` SDK:
      * android/settings.gradle -> remove `':spotify-auth'` 
      * android/spotify-auth/build.gradle -> remove file
      * android/spotify-auth/spotify-auth-release-x.x.x.aar -> remove file

## 2.2.0
* iOS and Android
  * adds SkipToIndex and getCapabilities 
  * adds isSpotifyAppActive 
  * adds getLibraryState on iOS
  * Switch to native Spotify iOS XCFramework
  * fixes android json mapping error on release builds  
  * fixes skipPrevious on iOS
* web
  * adds use accessToken which implies reusing _spotifyToken from getAuthenticationToken
  * adds optional tokenSwapURL and tokenRefreshURL for Authorization Code (without PKCE)
  * adds support for track relinking
  * fixes browser autoplay error  
* updates libraries
* updates documentation

## 2.1.0
* BREAKING: setShuffle now does not expect a named argument
* fixes accessToken being ignored in connectToSpotify()
* exposes spotifyURI on connectToSpotify() method
* fixes the web implementation not using the authentication scopes supplied by the user
* fix a crash when calling subscribeToConnectionStatus
* fix a bug where the webplayer would not dispose
* add null safety to example app

## 2.0.0
* BREAKING: opt into null safety
* upgrade Dart SDK constraints to >=2.12.0-0 <3.0.0

## 1.0.2
* fixes image dimension exception on getImage

## 1.0.1
* improves error reporting on iOS
* supports adding additional scopes for iOS
* offers option to start radio while connecting to Spotify
* updates packages

## 1.0.0
* __adds support for iOS__ 🎉 (thanks [fotiDim](https://github.com/fotiDim))
* adapts to breaking changes in the spotify android sdk (thanks [itsMatoosh](https://github.com/itsMatoosh))
* implements PKCE auth flow for the web implementation (thanks [itsMatoosh](https://github.com/itsMatoosh))
* adds the `setShuffle()` and `setRepeatMode()` APIs for Android (thanks [Joran-Dob](https://github.com/Joran-Dob))
* renames logout to disconnect
* adds `accessToken` as an optional parameter to `connectToSpotifyRemote()` (only supported on iOS)
* some minor bug fixing

## 0.5.0
* adds support for web (thanks [itsMatoosh](https://github.com/itsMatoosh))
* adds custom scopes for the web api (thanks [arnav-sh](https://github.com/arnav-sh))
* adds logout functionality for android
* moved from [pedantic](https://pub.dev/packages/pedantic) to [lint](https://pub.dev/packages/lint) for static analyses
* some minor bug fixing

## 0.3.4

* adds handling of unexpected disconnects from Spotify via subscribeConnectionStatus()-Stream(thanks [itsMatoosh](https://github.com/itsMatoosh))
* adds usage of .env file for the example project
* fixes some minor error message issues

## 0.3.3

* adds getImage to get an Image from any spotifyURI (thanks [eddwhite](https://github.com/eddwhite))
* fixes some minor issues
* raised dart-sdk version to 2.7.0

## 0.3.2

* fixes compatibility with spotify-auth dependency above version 1.2.0 (thanks [itsMatoosh](https://github.com/itsMatoosh))
  * spotify introduced some breaking changes: Rename classes from Authentication<code>ClassName</code> to Authorization<code>ClassName</code>

## 0.3.1

* fixes wrong links and incorrect docs

## 0.3.0

* android user api implementation finished
  * remove from library
  * subscribe to user status
  * subscribe to capabilities
  * get librarystate
* updated package references

## 0.2.0

* android player api implementation subscriptions finished
  * subscribe to playerContext and playerState now possible
* added more instructions for android
* code refactoring
* extended the example
* extended the documentation

## 0.1.0

* android player api implementation finished
* error handling finished
* setup instructions for android finished
* naming for modules finished

## 0.0.4

* added instructions for android
* fixed naming for modules

## 0.0.3

* added the following implementations for android:
  * getCrossfadeState
  * getPlayerState
* general refactoring of the native android implementation
* adds documentation to all methods
* adds json_annotation: ^3.0.0, build_runner: ^1.0.0, json_serializable: ^3.2.0 to make use of some json serializing functionality for the crossfadeState and PlayerState

## 0.0.2

* added the following implementations for android:
  * resume
  * skip next
  * skip previous
  * seek to
  * seek to relative
* splitted remote authorization and token retrieval in two seperate functions
* implemented the example project
* added logger package for prettier logs

## 0.0.1

* Added latests spotify-app-remote (v7.0.0) and spotify-auth (v1.1.0)  from <https://github.com/spotify/android-sdk/releases>
* finished android native implementation for
  * authorization with token response
  * play
  * pause
  * queue
  * toggleShuffle
  * toggleRepeat
  * addToLibrary
