# spotify_sdk_auth

Pure-Dart, WASM-compatible Spotify OAuth 2.0 PKCE authentication, automatic
token refresh, pluggable token storage, and desktop loopback callback handling.

## Features

- **Serverless PKCE (RFC 7636)**: Generates cryptographic SHA-256 code
  verifiers, challenges, and CSRF `state` parameters client-side—no token swap
  backend required.
- **Single-flight auto-refresh**: Implements `SpotifyAccessTokenProvider` with a
  reentrant refresh lock so concurrent API calls never race on expired tokens.
- **Pluggable storage (`SpotifyTokenStore`)**: Ships with
  `InMemorySpotifyTokenStore`, `BrowserSpotifyTokenStore` (web `localStorage`),
  and `CallbackSpotifyTokenStore` for `flutter_secure_storage`, Hive, or custom
  persistence in a few lines.
- **Compliant loopback adapter (`LoopbackOAuthAdapter`)**: Binds an ephemeral
  `127.0.0.1` / `[::1]` port on desktop/CLI and validates redirect URIs against
  Spotify's ban on `http://localhost`.
- **Typed exceptions (`SpotifyException`)**: Maps HTTP `429` (`Retry-After`,
  `QUOTA_EXCEEDED`), `403` (`PREMIUM_REQUIRED`), `401`, and OAuth cancellation
  into strongly-typed domain exceptions.

## Quick Start

```dart
import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';

Future<void> main() async {
  final store = CallbackSpotifyTokenStore(
    onLoad: () async => null, // Read serialized token JSON from secure storage
    onSave: (token) async {}, // Write token.toJson() to secure storage
    onClear: () async {}, // Delete stored token
  );

  final authClient = SpotifyAuthClient(
    tokenStore: store,
    oauthAdapter: LoopbackOAuthAdapter(
      launchUrl: (uri) async {
        // Open `uri` in the system browser (e.g. via url_launcher).
      },
    ),
  );

  final token = await authClient.authorize(
    clientId: 'your-spotify-client-id',
    redirectUrl: 'http://127.0.0.1/callback',
    scopes: 'user-read-playback-state user-modify-playback-state',
  );

  // Pass `authClient` anywhere a `SpotifyAccessTokenProvider` is expected:
  final validAccessToken = await authClient.getValidAccessToken();
  print('Authenticated (${token.tokenType}): ${validAccessToken.isNotEmpty}');
}
```
