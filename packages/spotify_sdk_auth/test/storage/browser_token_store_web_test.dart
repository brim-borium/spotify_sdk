@TestOn('browser')
library;

import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

void main() {
  group('BrowserSpotifyTokenStore (web localStorage)', () {
    const customKey = 'spotify_sdk_auth_test_token';
    const sampleToken = SpotifyToken(
      clientId: 'web_client_id',
      accessToken: 'web_access_token',
      refreshToken: 'web_refresh_token',
      expiry: 1900000000,
      scope: 'streaming user-read-email',
    );

    tearDown(() {
      web.window.localStorage.removeItem(
        BrowserSpotifyTokenStore.defaultStorageKey,
      );
      web.window.localStorage.removeItem(customKey);
    });

    test('saves, loads, and clears token with default storageKey', () {
      const store = BrowserSpotifyTokenStore();
      expect(store.load(), isNull);

      store.save(sampleToken);
      expect(store.load(), equals(sampleToken));

      store.clear();
      expect(store.load(), isNull);
    });

    test('supports custom storageKey independently of default key', () {
      const defaultStore = BrowserSpotifyTokenStore();
      const customStore = BrowserSpotifyTokenStore(storageKey: customKey);

      customStore.save(sampleToken);
      expect(customStore.load(), equals(sampleToken));
      expect(defaultStore.load(), isNull);

      customStore.clear();
      expect(customStore.load(), isNull);
    });

    test('returns null cleanly when localStorage contains corrupt JSON', () {
      const store = BrowserSpotifyTokenStore(storageKey: customKey);

      web.window.localStorage.setItem(customKey, '{not valid json');
      expect(store.load(), isNull);

      web.window.localStorage.setItem(customKey, '["not", "a", "map"]');
      expect(store.load(), isNull);

      web.window.localStorage.setItem(customKey, '');
      expect(store.load(), isNull);
    });
  });

  group('LoopbackOAuthAdapter (web stub)', () {
    test('throws UnsupportedError when invoked on web', () async {
      final adapter = LoopbackOAuthAdapter(launchUrl: (_) {});

      await expectLater(
        () => adapter.authorize(
          SpotifyAuthorizationRequest(
            clientId: 'cid',
            redirectUri: Uri.parse('http://127.0.0.1/callback'),
            pkce: const SpotifyPkcePair(
              codeVerifier: 'verifier_web_stub_012345678901234567890123456789',
              codeChallenge: 'challenge_web_stub',
            ),
            state: 'state_web_stub',
            buildAuthorizationUri: (uri) => uri,
          ),
        ),
        throwsUnsupportedError,
      );
    });
  });
}
