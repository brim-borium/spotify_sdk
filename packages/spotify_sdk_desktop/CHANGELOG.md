## 5.0.0-rc.0

Initial pure-Dart federated desktop implementation (`macos`, `windows`, `linux`) of `spotify_sdk`.

- Added `SpotifySdkDesktop` federated `SpotifySdkPlatform` implementation with `SpotifyDesktopDriver` pluggable driver seam (`useDriver`, `useConnect`, `replaceDriver`) and 5 eager ref-counted broadcast streams.
- Added default `ConnectDesktopDriver` backed by `spotify_sdk_auth` (`SpotifyAuthClient` + `LoopbackOAuthAdapter` on `127.0.0.1` / `[::1]` ephemeral ports) and `spotify_sdk_web_api` (`PlayerApi` + `LibraryApi`).
- Added zero-dependency `SystemDesktopBrowserLauncher` (`open` / `xdg-open` / `cmd /c start`) and `DefaultDesktopSpotifyAvailabilityChecker`.
- Added intelligent adaptive playback polling (`DesktopPollingConfig`) with paused/idle backoff, no-listener pause, rate-limit `Retry-After` handling, and `QUOTA_EXCEEDED` pause protection.
- Added deterministic 4-phase `SpotifyConnectionState` lifecycle (`connecting`, `connected`, `reconnecting`, `disconnected`) honoring `ReconnectPolicy` and mobile `disconnect()` vs `clearAuth()` token parity.
