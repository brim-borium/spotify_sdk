# 7. Dart-Side App Remote Auto-Reconnect and Fail-Fast Classification

- **Status**: Accepted
- **Date**: 2026-12-26

Mobile App Remote sessions drop after background suspension or ~10 minutes of inactivity, yet blindly reconnecting on every drop can unexpectedly launch the Spotify app in the background or spin forever on terminal socket failures. We implemented `AppRemoteLifecycleManager` in Dart (`spotify_sdk_platform_interface`) as an opt-in coordinator (`ReconnectPolicy.disabled` by default) that observes `WidgetsBindingObserver` foreground resume, schedules exponential backoff retries, refreshes managed PKCE access tokens before reconnecting, and exposes deterministic 4-phase `SpotifyConnectionState` transitions (`connecting`, `connected`, `reconnecting`, `disconnected`).

## Consequences

- **Fail-fast on terminal socket/app errors:** Errors matching terminated Spotify app or broken IPC socket signatures (such as iOS `Socket SO_ERROR`, `ECONNREFUSED`, `EPIPE`, or `spotifyConnectionTerminated`) stop timed backoff retries immediately and emit both a `disconnected` status and a `SpotifyConnectionException` stream error, while still allowing foreground app-resume or manual reconnection.
- **Single cross-platform state machine:** Hosting the lifecycle state machine in Dart rather than duplicating it in Kotlin and Swift keeps Android and iOS transition semantics identical, integrates directly with `SpotifyAuthClient`, and makes the entire backoff/resume logic unit-testable in pure Dart.
