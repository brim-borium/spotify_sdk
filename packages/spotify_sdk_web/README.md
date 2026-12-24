# spotify_sdk_web

Web platform implementation of the `spotify_sdk` plugin, powered by `spotify_sdk_auth` for serverless OAuth 2.0 PKCE authentication and automatic token refresh.

## Redirect URI Security Notice

Per Spotify's redirect URI security rules, `http://localhost` redirect URIs are rejected with a `SpotifyAuthenticationException` (`code: 'invalid_redirect_uri'`). Use `https://` in production or an explicit loopback IP (`http://127.0.0.1:<port>/callback` or `http://[::1]:<port>/callback`) for local development.
