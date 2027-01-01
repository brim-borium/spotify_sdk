# `spotify_sdk` example app

Interactive Flutter demo app for `spotify_sdk` and `spotify_sdk_web_api` across
Android, iOS, and Web.

## What is included

- Serverless PKCE auth with `configureAuth`, `CallbackSpotifyTokenStore`, `authorize`, `getValidAccessToken(forceRefresh: true)`, and `clearAuth`.
- App Remote connection with opt-in `ReconnectPolicy`, runtime toggling via `configureReconnectPolicy`, and live `SpotifyConnectionState` badges (`connecting`, `connected`, `reconnecting`, `disconnected`).
- Playback and library controls (play, pause, resume, queue, skip, seek, shuffle, repeat, podcast speed, and library save/remove).
- Spotify Connect controls (`getAvailableDevices`, `transferPlayback`, `getVolume`, `setVolume`, `getQueue`, and Web `setName`).
- **Web API Explorer (`SpotifyPersonalWebApi`)** sharing `SpotifySdk.accessTokenProvider` with zero duplicate OAuth prompts: current user profile, paginated playlists (`api.paginate(...)` + Load More), and track search with play/queue actions.
- Native mobile `ContentApi` browsing across all `SpotifyContentType` feeds with breadcrumb back navigation and item playback.
- Typed `SpotifyException` logging with an in-app error banner and live log console.

## Setup

1. Create `.env` from `.env.sample`:
   ```sh
   cp .env.sample .env
   ```
2. Register your app in the [Spotify Developer Dashboard](https://developer.spotify.com/dashboard) and fill in `CLIENT_ID` and `REDIRECT_URL`:
   - **Android & iOS**: `REDIRECT_URL=spotify-sdk://auth` (matches `AndroidManifest.xml`'s `RedirectUriReceiverActivity` and `ios/Runner/Info.plist`'s `CFBundleURLSchemes`). On Android, register the package name (`de.minimalme.spotify_sdk_example`) and your debug SHA-1 (`cd android && ./gradlew signingReport`).
   - **Web**: `REDIRECT_URL=http://127.0.0.1:8080/callback.html` (`http://localhost` is rejected by Spotify). Run with:
     ```sh
     flutter run -d chrome --web-hostname 127.0.0.1 --web-port 8080
     ```
   - **Testing both Mobile & Web**: You can optionally set `MOBILE_REDIRECT_URL=spotify-sdk://auth` and `WEB_REDIRECT_URL=http://127.0.0.1:8080/callback.html` in `.env` so each platform picks its matching redirect URI automatically.
3. Run the app:
   ```sh
   flutter pub get
   flutter run
   ```
