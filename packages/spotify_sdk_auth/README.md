# spotify_sdk_auth

Pure-Dart, WASM-compatible Spotify OAuth 2.0 PKCE authentication, automatic token refresh, pluggable token storage, and loopback callback handling.

`spotify_sdk_auth` is the official authentication engine behind [`spotify_sdk`](https://pub.dev/packages/spotify_sdk) ([GitHub monorepo](https://github.com/brim-borium/spotify_sdk)). You can use it either through `spotify_sdk` in Flutter apps or standalone in pure-Dart, CLI, desktop, and custom HTTP/Web API projects.

## When to use `spotify_sdk` vs. `spotify_sdk_auth`

| Use case | Recommended package | Why |
|---|---|---|
| Flutter app on Android, iOS, or Web that controls Spotify playback or wants native SSO / `ASWebAuthenticationSession` / Web Playback SDK | [`spotify_sdk`](https://pub.dev/packages/spotify_sdk) | Re-exports all `spotify_sdk_auth` types (`SpotifyToken`, `SpotifyTokenStore`, `CallbackSpotifyTokenStore`, `SpotifyAuthClient`, `SpotifyException`) and wires native Android SSO, iOS silent PKCE, and Web popup auth automatically. |
| Pure-Dart CLI, Flutter Desktop (macOS, Linux, Windows), WASM web app, server worker, or custom `http` / `dio` / `package:spotify` Web API client | `spotify_sdk_auth` (standalone) | Zero Flutter dependency, full WASM support, built-in `LoopbackOAuthAdapter` (`127.0.0.1` / `[::1]`), and `SpotifyAccessTokenProvider` for bearer-token interceptors. |

## What it handles

- Client-side OAuth 2.0 PKCE (RFC 7636 `S256`) code verifiers, challenges, and CSRF `state` validation with no backend token-swap server.
- Reentrant single-flight token refresh through `SpotifyAccessTokenProvider` with a 60-second expiry leeway, so concurrent HTTP calls never race on an expired token.
- Automatic token cleanup on `invalid_grant` (including Spotify's 180-day PKCE refresh-token cap and user revocations) before throwing `SpotifyAuthenticationException`.
- Pluggable persistence via `SpotifyTokenStore`: `InMemorySpotifyTokenStore`, `BrowserSpotifyTokenStore` (`localStorage`), and `CallbackSpotifyTokenStore` for `flutter_secure_storage`, Hive, or SQLite.
- Redirect URI validation via `RedirectUriValidator` (rejects banned `http://localhost` URIs with `code: 'invalid_redirect_uri'`) and ephemeral `127.0.0.1` / `[::1]` loopback capture via `LoopbackOAuthAdapter`.
- Typed `SpotifyException` mapping for HTTP `429` (`Retry-After`, `QUOTA_EXCEEDED`), `403` (`PREMIUM_REQUIRED`), `401`, and OAuth cancellations.

## Using with `spotify_sdk` (Flutter)

If your app already depends on [`spotify_sdk`](https://pub.dev/packages/spotify_sdk), you do not need to add `spotify_sdk_auth` separately. Plug in a persistent `CallbackSpotifyTokenStore` once at startup:

```dart
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:spotify_sdk/spotify_sdk.dart';

const storage = FlutterSecureStorage();

void configureSpotifyAuth() {
  SpotifySdk.configureAuth(
    tokenStore: CallbackSpotifyTokenStore(
      onLoad: () async {
        final raw = await storage.read(key: 'spotify_token');
        if (raw == null) return null;
        return SpotifyToken.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      },
      onSave: (token) => storage.write(
        key: 'spotify_token',
        value: jsonEncode(token.toJson()),
      ),
      onClear: () => storage.delete(key: 'spotify_token'),
    ),
  );
}

Future<void> signInAndCallApi() async {
  // Note: SpotifySdk.authorize uses singular `scope:`; SpotifyAuthClient uses `scopes:`.
  await SpotifySdk.authorize(
    clientId: 'YOUR_CLIENT_ID',
    redirectUrl: 'spotify-sdk://auth',
    scope: 'app-remote-control user-read-playback-state user-modify-playback-state',
  );

  final accessToken = await SpotifySdk.getValidAccessToken();
  // Use `accessToken` or any SpotifySdk Connect / Playback method.
}
```

## Standalone quick start (pure Dart, desktop, CLI, `http`/`dio`)

```dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';

Future<void> main() async {
  String? serializedToken;
  final store = CallbackSpotifyTokenStore(
    onLoad: () => serializedToken == null
        ? null
        : SpotifyToken.fromJson(
            jsonDecode(serializedToken!) as Map<String, dynamic>,
          ),
    onSave: (token) => serializedToken = jsonEncode(token.toJson()),
    onClear: () => serializedToken = null,
  );

  final authClient = SpotifyAuthClient(
    tokenStore: store,
    oauthAdapter: LoopbackOAuthAdapter(
      launchUrl: (uri) async {
        // Open `uri` in the system browser (e.g. via url_launcher).
      },
    ),
  );

  try {
    // Spotify rejects http://localhost; use explicit 127.0.0.1 or [::1].
    await authClient.authorize(
      clientId: 'YOUR_CLIENT_ID',
      redirectUrl: 'http://127.0.0.1/callback',
      scopes: 'user-read-playback-state user-modify-playback-state',
    );

    // Pass `authClient` wherever a SpotifyAccessTokenProvider is accepted:
    final SpotifyAccessTokenProvider provider = authClient;
    final bearer = await provider.getValidAccessToken();

    final response = await http.get(
      Uri.https('api.spotify.com', '/v1/me/player/devices'),
      headers: {'Authorization': 'Bearer $bearer'},
    );
    print('Devices response (${response.statusCode}): ${response.body}');
  } finally {
    // Always close an owned SpotifyAuthClient when done.
    authClient.close();
  }
}
```

See the runnable example at [spotify_sdk_auth_example.dart](https://github.com/brim-borium/spotify_sdk/blob/main/packages/spotify_sdk_auth/example/spotify_sdk_auth_example.dart).
