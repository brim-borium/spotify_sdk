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
