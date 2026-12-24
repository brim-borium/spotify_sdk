import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_platform_interface/exceptions/spotify_exceptions.dart';
import 'package:spotify_sdk_web/src/auth/auth_session_storage.dart';
import 'package:spotify_sdk_web/src/auth/oauth_window_adapter.dart';
import 'package:spotify_sdk_web/src/auth/spotify_auth_session.dart';

void main() {
  group('SpotifyAuthSession (backed by spotify_sdk_auth)', () {
    late InMemoryAuthStorage storage;
    late FakeWindowAdapter windowAdapter;
    late SpotifyAuthSession session;

    setUp(() {
      SpotifyAuthSession.tokenSwapURL = null;
      SpotifyAuthSession.tokenRefreshURL = null;
      storage = InMemoryAuthStorage();
      windowAdapter = FakeWindowAdapter(authCodeToReturn: 'fake_code_123');
      session = SpotifyAuthSession(
        storage: storage,
        windowAdapter: windowAdapter,
      );
    });

    tearDown(() {
      SpotifyAuthSession.tokenSwapURL = null;
      SpotifyAuthSession.tokenRefreshURL = null;
    });

    test('PKCE code verifier and challenge helpers generate valid strings', () {
      final verifier = SpotifyAuthSession.createCodeVerifier();
      final challenge = SpotifyAuthSession.createCodeChallenge(verifier);
      final state = SpotifyAuthSession.createAuthState();

      expect(verifier, isNotEmpty);
      expect(challenge, isNotEmpty);
      expect(state, isNotEmpty);
    });

    test('getValidToken and getValidAccessToken return active token', () async {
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

      expect(await session.getValidToken(), equals('valid_token_abc'));
      expect(await session.getValidAccessToken(), equals('valid_token_abc'));
      expect(session.currentToken?.accessToken, equals('valid_token_abc'));
    });

    test('authorize completes PKCE flow and stores token', () async {
      final authSession = SpotifyAuthSession(
        storage: storage,
        windowAdapter: windowAdapter,
        httpClient: MockClient((request) async {
          expect(
            request.bodyFields['grant_type'],
            equals('authorization_code'),
          );
          expect(request.bodyFields['code'], equals('fake_code_123'));
          expect(request.bodyFields['code_verifier'], isNotEmpty);
          return http.Response(
            jsonEncode({
              'access_token': 'web_acc_1',
              'refresh_token': 'web_ref_1',
              'expires_in': 3600,
            }),
            200,
          );
        }),
      );

      final accessToken = await authSession.authorize(
        clientId: 'client_web',
        redirectUrl: 'https://example.com/callback',
        scopes: null,
      );

      expect(accessToken, equals('web_acc_1'));
      expect(storage.loadToken()?.accessToken, equals('web_acc_1'));
      expect(windowAdapter.lastAuthorizationUri, isNotNull);
      expect(windowAdapter.lastExpectedState, isNotEmpty);
    });

    test(
      'getValidToken auto-refreshes expired token via spotify_sdk_auth',
      () async {
        storage.saveToken(
          const SpotifyToken(
            clientId: 'client_123',
            accessToken: 'expired_token',
            refreshToken: 'refresh_xyz',
            expiry: 1000,
          ),
        );

        final refreshSession = SpotifyAuthSession(
          storage: storage,
          windowAdapter: windowAdapter,
          httpClient: MockClient((request) async {
            expect(request.bodyFields['grant_type'], equals('refresh_token'));
            return http.Response(
              jsonEncode({
                'access_token': 'refreshed_web_token',
                'refresh_token': 'rotated_refresh',
                'expires_in': 3600,
              }),
              200,
            );
          }),
        );

        final token = await refreshSession.getValidToken();
        expect(token, equals('refreshed_web_token'));
        expect(storage.loadToken()?.refreshToken, equals('rotated_refresh'));
      },
    );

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

    test('clearToken removes token from storage and memory', () {
      storage.saveToken(
        const SpotifyToken(
          clientId: 'client_123',
          accessToken: 'valid_token_abc',
          refreshToken: 'refresh_xyz',
          expiry: 9999999999,
        ),
      );

      session.clearToken();
      expect(storage.loadToken(), isNull);
      expect(session.currentToken, isNull);
    });

    test(
      'BrowserWindowAdapter.parseCallbackMessage handles query and full URI',
      () {
        expect(
          BrowserWindowAdapter.parseCallbackMessage(
            rawMessage: '?code=abc&state=st1',
            expectedState: 'st1',
          ),
          equals('abc'),
        );
        expect(
          BrowserWindowAdapter.parseCallbackMessage(
            rawMessage: 'https://app.example.com/callback?code=xyz&state=st2',
            expectedState: 'st2',
          ),
          equals('xyz'),
        );
        expect(
          () => BrowserWindowAdapter.parseCallbackMessage(
            rawMessage: '?error=access_denied&state=st3',
            expectedState: 'st3',
          ),
          throwsA(isA<SpotifyUserCancelledException>()),
        );
      },
    );

    test(
      'BrowserAuthStorage persists and clears via localStorage on web',
      () async {
        final browserStorage = BrowserAuthStorage();
        const token = SpotifyToken(
          clientId: 'web_client',
          accessToken: 'browser_acc',
          refreshToken: 'browser_ref',
          expiry: 9999999999,
        );

        await browserStorage.save(token);
        expect(await browserStorage.load(), equals(token));

        await browserStorage.clear();
        expect(await browserStorage.load(), isNull);
      },
    );
  });
}
