# Domain Context: Spotify Client Integration

This document defines the shared domain vocabulary, boundaries, and architectural patterns used across the `spotify_sdk` workspace.

## Bounded Context

The entire repository operates under a single bounded context: **Spotify Client Integration**. This context maps native platform capabilities to a unified Flutter interface, supporting two primary capabilities:

1. **App Remote Connection**: Managing local IPC connection to the Spotify player app on mobile, or instantiating/controlling the Web Playback SDK on Web.
2. **Serverless PKCE Auth & Token Swap Flow**: The OAuth credential retrieval path, supporting serverless OAuth 2.0 PKCE with refreshable `SpotifyToken` bundles across Android (`AuthorizationResponse.Type.CODE` + `PKCEInformation.sha256`), iOS (silent `ASWebAuthenticationSession`), and Web (`SpotifySdk.authorize`, `SpotifySdk.getAccessToken`, `SpotifySdk.getValidAccessToken`, `SpotifySdk.configureAuth`), separate backend Token Swap codes (`getSwapToken`), and native installation checks (`isSpotifyInstalled`).

## Glossary

To avoid ambiguity, the codebase aligns on the following terminology:

*   **App Remote Connection State** (represented in code by `ConnectionStatus`): Indicates whether the client app's connection to the local Spotify player service is active (`connected: true`) or not, along with optional native error codes.
*   **User Session Status** (represented in code by `UserStatus`): Indicates the authentication state of the Spotify app on the device. Distinguishes logged-in state (`code: 0`, `isLoggedIn() == true`) from unauthenticated state (`code: 1`).
*   **User Playback Capabilities** (represented in code by `Capabilities`): Refers to the product level/tier of the user (e.g. Free vs. Premium), specifically whether they can play tracks on demand (`canPlayOnDemand`).
*   **Player State**: The dynamic, instantaneous playback status of the active player session. It tracks play/pause state, speed, time position, active track metadata, shuffle/repeat configurations (Player Options), and operation limitations (Player Restrictions).
*   **Player Context** (represented in code by `PlayerContext`): The catalog container source holding the active item. Specifies display titles, container Spotify URI, and container type (`album`, `playlist`, `artist`, `show`).
*   **Playable Item** (represented in code by `Track`): The active playable audio entity, encompassing both Music Tracks (`isEpisode: false`) and Podcast Episodes (`isEpisode: true`). May include a `linkedFromUri` when canonical track relinking occurs across geographic regions.
*   **Crossfade Configuration**: The user setting determining if playback transitions between subsequent tracks overlap smoothly, defined by an enablement flag and transition duration.
*   **Library State**: The status indicating whether a given Spotify resource is currently saved to the user's personal collection/library (`isSaved`) and whether the user's account tier allows saving this type of item (`canSave`).
*   **Spotify URI**: A unique, resource-specific identifier string (e.g., `spotify:track:<id>`, `spotify:album:<id>`, `spotify:playlist:<id>`) used across all platform implementations to target playback, queueing, or library actions.
*   **Podcast Playback Speed** (represented in code by `PodcastPlaybackSpeed`): Discrete playback rate multipliers applied exclusively during podcast episode playback.
*   **Repeat Mode** (represented in code by `SpotifyRepeatMode`): The loop behavior of the current playback queue (`off`, `track`, `context`).
*   **Player Options**: Toggleable flags governing player behavior, including shuffle state (`isShuffling`) and repeat mode (`repeatMode`).
*   **Player Restrictions**: Operation permissions dictated by user subscription tier or resource licensing (e.g., `canSkipNext`, `canSeek`, `canToggleShuffle`).
*   **Artwork Image**: Refers to raw cover art assets. Represented by a persistent identifier (`ImageUri.raw`) and requested at specific resolution constraints (`ImageDimension`: `large`, `medium`, `small`, `thumbnail`).
*   **Domain Exceptions** (represented in code by `SpotifyException`): Strongly-typed domain errors categorized by failure context (`SpotifyAuthenticationException`, `SpotifyUserCancelledException`, `SpotifyNotInstalledException`, `SpotifyPremiumRequiredException`, `SpotifyRateLimitException`, `SpotifyQuotaExceededException`, `SpotifyConnectionException`, `SpotifyPlaybackException`, `SpotifyLibraryException`, `SpotifyImageException`, `SpotifyUnimplementedException`, `SpotifyGeneralException`) with underlying `cause` preservation and HTTP `Retry-After` support for rate limits and rolling quota exhaustion.

## Deep Modules & Package Boundaries

For coding standards, channel synchronization, serialization, and exception rules, see [CODING_STANDARDS.md](CODING_STANDARDS.md).

1.  **Federated Monorepo Structure**: 
    *   [spotify_sdk](packages/spotify_sdk): The public user-facing API package.
    *   [spotify_sdk_auth](packages/spotify_sdk_auth): Pure-Dart, WASM-compatible OAuth 2.0 PKCE authentication, single-flight token refresh (`SpotifyAuthClient`, `SpotifyAccessTokenProvider`), pluggable `SpotifyTokenStore`, desktop `LoopbackOAuthAdapter`, redirect URI validation, and pure-Dart `SpotifyException` hierarchy.
    *   [spotify_sdk_platform_interface](packages/spotify_sdk_platform_interface): The common contracts, model definitions, channels, and Flutter `SpotifyPlatformExceptionMapper` (re-exporting `spotify_sdk_auth`).
    *   [spotify_sdk_android](packages/spotify_sdk_android), [spotify_sdk_ios](packages/spotify_sdk_ios), [spotify_sdk_web](packages/spotify_sdk_web): The platform-specific native implementations.
2.  **Pigeon Platform Bridge (`PigeonSpotifySdk`, `SpotifyHostApi`)**:
    *   Type-safe code-generated bridge defined in `spotify_sdk_platform_interface/pigeons/spotify_sdk_api.dart` (`SpotifyHostApi`, `@asyncCallback` methods and `Stream<T>` event streams) with generated Dart, Kotlin (`SpotifySdkApi.g.kt`), and Swift (`SpotifySdkApi.g.swift`) bindings. `PigeonSpotifySdk` maps internal `*Dto` wire types to public domain models, wraps Pigeon streams in shared ref-counted broadcast streams, and translates errors via `SpotifyPlatformExceptionMapper`.
3.  **Shared Auth Client & Mobile/Web PKCE Integration (`SpotifyAuthClient`, `SpotifyAuthSession`, `PigeonSpotifySdk`)**:
    *   `SpotifyAuthClient` in `spotify_sdk_auth` owns RFC 7636 PKCE verifier/challenge math, redirect URI validation (rejecting `http://localhost`), CSRF state verification, pluggable `SpotifyTokenStore`, desktop loopback OAuth handling, `invalid_grant` stale-token clearing, and single-flight reentrant refresh locks. `PigeonSpotifySdk` integrates `SpotifyAuthClient` with native mobile auth (`SpotifyHostApi.authorizePkce`: Android `Type.CODE` + `PKCEInformation.sha256` and iOS silent `ASWebAuthenticationSession`), while `SpotifyAuthSession` in `spotify_sdk_web` adapts browser popup OAuth (`OAuthWindowAdapter`) and `localStorage` onto `SpotifyAuthClient`.
4.  **Web Player Dispatcher (`WebPlayerDispatcher`), Web SDK Loader (`WebSdkLoader`), and Player Manager (`WebPlayerManager`)**:
    *   Isolated deep modules in `spotify_sdk_web`: `WebSdkLoader` encapsulates DOM script injection and SDK ready callback detection; `WebPlayerManager` manages device ID resolution via event-driven `Completer<String>` (eliminating polling loops); `WebPlayerDispatcher` directly emits typed Dart domain models (`PlayerState`, `PlayerContext`, `ConnectionStatus`) into broadcast stream controllers without intermediate JSON string encoding/decoding.
5.  **Web API Client (`SpotifyWebApiClient`)**:
    *   Dedicated deep module in `spotify_sdk_web` encapsulating Spotify REST Web API requests (library state, queueing, playback seeking, artwork HTTP fetching, device switching) with automatic bearer token authorization via `SpotifyAuthSession` and error translation.
6.  **Native Remote Managers (`RemoteManager`)**:
    *   Stateful native coordinators (`RemoteManager.kt` on Android, `RemoteManager.swift` on iOS) managing `SpotifyAppRemote` / `SPTAppRemote` connection lifecycles, stream handler API attachment, session parameters, and clean teardown.
7.  **Native Domain Handlers (`AuthHandler`, `PlayerHandler`, `LibraryHandler`, `ImageHandler`, `CapabilitiesHandler`, `UserStatusHandler`)**:
    *   Deep modular handlers on both Android and iOS that isolate method execution by domain boundaries, delegating to `RemoteManager` and mapping errors via `SpotifyErrorMapper`.
