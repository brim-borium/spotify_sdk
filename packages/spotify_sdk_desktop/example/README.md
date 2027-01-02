# `spotify_sdk_desktop` Example

Minimal example showing how to configure and use `spotify_sdk_desktop` on macOS,
Windows, and Linux with loopback PKCE (`127.0.0.1`) and Spotify Connect REST.

See [spotify_sdk_desktop_example.dart](spotify_sdk_desktop_example.dart) for a
runnable desktop entrypoint demonstrating:

- Registering `SpotifySdkDesktop` (or switching drivers via
  `SpotifySdkDesktop.useConnect(...)` / `SpotifySdkDesktop.useDriver(...)`).
- Subscribing to all 5 eager broadcast streams before connecting.
- Authenticating via loopback PKCE (`http://127.0.0.1:8080/callback`) and
  connecting with `ReconnectPolicy`.
- Inspecting available Spotify Connect devices and disconnecting without wiping
  persisted PKCE tokens.
