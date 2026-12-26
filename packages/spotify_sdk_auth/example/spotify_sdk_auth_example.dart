// Example CLI script prints configuration summary to stdout.
// ignore_for_file: avoid_print

import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';

/// Demonstrates configuring [SpotifyAuthClient] with pluggable storage and
/// loopback OAuth handling for pure-Dart, Flutter, or WASM environments.
Future<void> main() async {
  // Validate redirect URIs up front (rejects banned `http://localhost`).
  final redirectUri = RedirectUriValidator.validate(
    'http://127.0.0.1/callback',
    requireLoopback: true,
  );
  print('Validated loopback redirect URI: $redirectUri');

  // Plug in any sync or async storage backend (e.g. flutter_secure_storage).
  SpotifyToken? persisted;
  final tokenStore = CallbackSpotifyTokenStore(
    onLoad: () => persisted,
    onSave: (token) {
      persisted = token;
    },
    onClear: () {
      persisted = null;
    },
  );

  final authClient = SpotifyAuthClient(
    tokenStore: tokenStore,
    oauthAdapter: LoopbackOAuthAdapter(
      launchUrl: (authorizationUri) {
        print('Open in browser: $authorizationUri');
      },
    ),
  );

  try {
    // Use `authClient` as a `SpotifyAccessTokenProvider` in HTTP clients.
    final SpotifyAccessTokenProvider tokenProvider = authClient;
    print('Configured token provider: $tokenProvider');
  } finally {
    authClient.close();
  }
}
