# `spotify_sdk_web_api` Example

See [`spotify_sdk_web_api_example.dart`](spotify_sdk_web_api_example.dart) for a
pure-Dart, WASM-compatible example showing `SpotifyPersonalWebApi` with
`SpotifyWebApiClientOptions`, typed `api.paginate(...)` traversal, and optional
live Spotify Web API calls.

## Run offline (default)

Runs against an in-memory `PagingPlaylistObject` fixture with no credentials:

```bash
dart run example/spotify_sdk_web_api_example.dart
```

## Run live with PKCE loopback login (recommended)

Pass your Spotify Developer Dashboard `CLIENT_ID` and a registered loopback
redirect URI (`http://127.0.0.1:<port>/...`; Spotify forbids `localhost`). The
script binds a temporary local callback server, prints the authorize URL to open
in your browser, exchanges the PKCE code for a token, and calls live Personal
endpoints (`/v1/me`, `/v1/me/player/devices`, `/v1/me/playlists`):

```bash
dart run \
  -DSPOTIFY_CLIENT_ID=<your_client_id> \
  -DSPOTIFY_REDIRECT_URL=http://127.0.0.1:8080/callback.html \
  example/spotify_sdk_web_api_example.dart
```

## Run live with an existing access token

If you already have an access token (for example, from the Flutter example app's
**Get Access Token** button or Spotify's OAuth flow), pass it directly:

```bash
dart run \
  -DSPOTIFY_ACCESS_TOKEN=<your_access_token> \
  example/spotify_sdk_web_api_example.dart
```

## Verify WASM compilation

```bash
dart compile wasm example/spotify_sdk_web_api_example.dart -o /tmp/example.wasm
```
