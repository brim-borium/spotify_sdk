import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_platform_interface/exceptions/spotify_exceptions.dart';
import 'package:spotify_sdk_web/src/auth/auth_session_storage.dart';
import 'package:spotify_sdk_web/src/auth/oauth_window_adapter.dart';
import 'package:spotify_sdk_web/src/auth/spotify_auth_session.dart';

void main() {
  group('SpotifyAuthSession', () {
    late InMemoryAuthStorage storage;
    late FakeWindowAdapter windowAdapter;
    late SpotifyAuthSession session;

    setUp(() {
      storage = InMemoryAuthStorage();
      windowAdapter = FakeWindowAdapter(authCodeToReturn: 'fake_code_123');
      session = SpotifyAuthSession(
        storage: storage,
        windowAdapter: windowAdapter,
      );
    });

    test('PKCE code verifier and challenge helpers generate valid strings', () {
      final verifier = SpotifyAuthSession.createCodeVerifier();
      final challenge = SpotifyAuthSession.createCodeChallenge(verifier);
      final state = SpotifyAuthSession.createAuthState();

      expect(verifier, isNotEmpty);
      expect(challenge, isNotEmpty);
      expect(state, isNotEmpty);
    });

    test('getValidToken returns active token if not expired', () async {
      final futureExpiry =
          (DateTime.now().millisecondsSinceEpoch / 1000).round() + 3600;
      storage.saveToken(
        SpotifyToken(
          clientId: 'client_123',
          accessToken: 'valid_token_abc',
          refreshToken: 'refresh_xyz',
          expiry: futureExpiry,
        ),
      );

      final token = await session.getValidToken();
      expect(token, 'valid_token_abc');
    });

    test(
      'getValidToken throws SpotifyAuthenticationException when logged out',
      () async {
        await expectLater(
          () => session.getValidToken(),
          throwsA(isA<SpotifyAuthenticationException>()),
        );
      },
    );

    test(
      'exchangeAuthCode maps HTTP 429 rate limit to SpotifyRateLimitException',
      () async {
        final rateLimitSession = SpotifyAuthSession(
          storage: storage,
          windowAdapter: windowAdapter,
          httpClient: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'error': {'status': 429, 'message': 'Too many requests'},
              }),
              429,
              headers: {'retry-after': '8'},
            ),
          ),
        );

        await expectLater(
          () => rateLimitSession.exchangeAuthCode(
            clientId: 'client_123',
            redirectUrl: 'http://127.0.0.1:8080/callback',
            authCode: 'code',
            codeVerifier: 'verifier',
          ),
          throwsA(
            isA<SpotifyRateLimitException>().having(
              (e) => e.retryAfter,
              'retryAfter',
              const Duration(seconds: 8),
            ),
          ),
        );
      },
    );

    test(
      'refreshSpotifyToken maps HTTP 400 OAuth error to auth exception',
      () async {
        final errSession = SpotifyAuthSession(
          storage: storage,
          windowAdapter: windowAdapter,
          httpClient: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'error': 'invalid_grant',
                'error_description': 'Refresh token revoked',
              }),
              400,
            ),
          ),
        );

        await expectLater(
          () => errSession.refreshSpotifyToken('client_123', 'bad_refresh'),
          throwsA(
            isA<SpotifyAuthenticationException>()
                .having((e) => e.code, 'code', 'invalid_grant')
                .having((e) => e.message, 'message', 'Refresh token revoked'),
          ),
        );
      },
    );

    test('clearToken removes token from storage', () {
      storage.saveToken(
        SpotifyToken(
          clientId: 'client_123',
          accessToken: 'valid_token_abc',
          refreshToken: 'refresh_xyz',
          expiry: 9999999999,
        ),
      );

      session.clearToken();
      expect(storage.loadToken(), isNull);
    });
  });
}
