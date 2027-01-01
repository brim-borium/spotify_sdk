# `spotify_sdk` example app

Interactive Flutter demo app for `spotify_sdk` and `spotify_sdk_web_api` across
Android, iOS, and Web.

## What is included

The example is organized into three responsive workspaces (bottom navigation bar
on mobile, navigation rail on wide Web/Desktop viewports) with live session
status pills and a persistent mini-player bar:

1. **Playback**: live `NowPlaying` stage, transport controls, Spotify Connect
   (`getAvailableDevices`, `transferPlayback`, `getVolume`, `setVolume`,
   `getQueue`, and Web `setName`), custom URI playback, library checks, and
   native mobile `ContentApi` browsing.
2. **Web API (`SpotifyPersonalWebApi`)**: dedicated Personal-tier playground
   sharing `SpotifySdk.accessTokenProvider` with zero duplicate OAuth prompts:
   - **Search**: multi-type catalog search (`Tracks`, `Albums`, `Artists`,
     `Playlists`) with Play, Queue, and library heart toggles.
   - **Playlists**: offset-paginated `api.paginate(...)` playlists with
     drill-down into playlist items (`GET /v1/playlists/{id}/items`).
   - **Top & Recent**: `getUsersTopArtistsAndTracks` across time ranges and
     cursor-paginated `getRecentlyPlayed` (`api.paginateCursor(...)`).
   - **Saved Library**: offset-paginated `getUsersSavedTracks` and unified
     `/v1/me/library` save/remove toggles.
3. **Session**: clear separation of the local Playback session vs. PKCE OAuth
   session (`configureAuth`, `authorize`, `getValidAccessToken`, `clearAuth`,
   opt-in `ReconnectPolicy`), capabilities, crossfade, and live SDK log console.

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
