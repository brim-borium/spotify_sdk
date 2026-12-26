---
name: example-runner
description: Run and test spotify_sdk integration using the companion example app.
---

# Example App Runner (`example-runner`)

Run and test the plugin using the companion application in [packages/spotify_sdk/example/](packages/spotify_sdk/example).

## Setup

Copy `.env.sample` to [packages/spotify_sdk/example/.env](packages/spotify_sdk/example/.env):
```ini
CLIENT_ID=your_spotify_client_id
REDIRECT_URL=spotify-sdk://auth
```

For Web, set `REDIRECT_URL=http://127.0.0.1:8080/callback.html` (`http://localhost` is rejected by Spotify).

## Running the App

### Mobile
```bash
cd packages/spotify_sdk/example && flutter run
```

### Web
Run on Chrome with loopback IP for Spotify Web SDK compatibility:
```bash
cd packages/spotify_sdk/example && flutter run -d chrome --web-hostname=127.0.0.1 --web-port=8080
```
