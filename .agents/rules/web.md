# Web Platform Rules for `spotify_sdk`

Adhere to these rules when working in [packages/spotify_sdk_web/lib/spotify_sdk_web.dart](packages/spotify_sdk_web/lib/spotify_sdk_web.dart).

---

## 1. Context & Architecture

- Web support implements a Dart Web bridge integrating with the official [Spotify Web Playback SDK](https://developer.spotify.com/personal/documentation/web-playback-sdk) via JS interop.
- Directly overrides `SpotifySdkPlatform` methods to interface with JavaScript endpoints and Spotify REST Web API endpoints.

---

## 2. Web Specific Constraints

### A. Spotify Premium Requirement
- The Spotify Web Playback SDK requires a Spotify Premium account for playback control.

### B. Session and Token Management
- Manage browser OAuth PKCE via `SpotifyAuthClient` (`spotify_sdk_auth`) and `BrowserWindowAdapter` (`BrowserSpotifyTokenStore` default storage).
- Expose PKCE authorization and token refresh through `authorize()`, `getAccessToken()`, `getValidAccessToken()`, and `connectToSpotifyRemote()` per ADR-0004.

---

## 3. Implementation Patterns

### JS Interop
- Declare JS library bindings using `@JS()` interop annotations and `dart:js_interop`.
- Load the Spotify Player script lazily on connection via `BrowserWebPlaybackSdkAdapter` (behind `WebPlaybackSdkAdapter`).

### Event Dispatching & Typed Models
- `WebPlaybackSession` owns the Web Playback SDK lifecycle, capabilities/user-status state, and local-vs-remote routing behind `WebPlaybackSdkAdapter`.
- `BrowserWebPlaybackSdkAdapter` maps JS player events directly to Dart domain models (`PlayerState`, `PlayerContext`, `ConnectionStatus`) and `WebPlaybackSession` emits them into typed `StreamController<T>` instances without JSON string serialization roundtrips.
- Device ID resolution in `WebPlaybackSession` uses an event-driven `Completer<String?>` triggered on player `ready` events with automatic listener/player cleanup on timeout or error.

### Error and Event Handling
- Map imperative JS and HTTP failures to typed `SpotifyException` domain instances, logging via the centralized `Logger` before rethrowing.
- Handle asynchronous JS player callbacks (`initialization_error`, `authentication_error`, `account_error`, `not_ready`, `playback_error`) by logging via the centralized `Logger` and emitting typed `ConnectionStatus`, `Capabilities`, and `UserStatus` stream updates (tearing down the player on fatal errors).
