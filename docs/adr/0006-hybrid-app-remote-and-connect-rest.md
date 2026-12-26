# 6. Hybrid Native App Remote and Shared Connect REST Transport

- **Status**: Accepted
- **Date**: 2026-12-26

Native Spotify App Remote SDKs do not expose Spotify Connect device listing, playback transfer, remote volume, or playback queue inspection, while the Spotify Web API does not expose the native mobile `ContentApi` browse catalog. We therefore split v5.0.0 controls across two planes: `getAvailableDevices`, `transferPlayback`, `getVolume`, `setVolume`, and `getQueue` execute through a shared Dart `SpotifyConnectApiClient` in `spotify_sdk_platform_interface` backed by the active PKCE `SpotifyAccessTokenProvider` (with Web preferring local `Spotify.Player` JS interop for local volume and `setName`), whereas `getRecommendedContentItems`, `getChildrenOfContentItem`, and `playContentItem` bridge to native Android `ContentApi` and iOS `SPTAppRemoteContentAPI` via Pigeon (and throw `SpotifyUnimplementedException` on Web).

## Consequences

- **Three-platform parity for Connect controls:** Android, iOS, and Web share one Connect REST client and HTTP error mapper (`SpotifyException.fromHttpResponse`), at the cost of requiring a PKCE session (`SpotifySdk.authorize`) on mobile before invoking Connect methods.
- **Native iOS ContentApi pagination:** Because `SPTAppRemoteContentAPI` does not support server-side `limit`/`offset` slicing and requires original native `SPTAppRemoteContentItem` references, `ContentHandler.swift` maintains a bounded in-memory item cache (cleared on detach) and applies `limit`/`offset` client-side.
