import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:test/test.dart';

class _FakeOAuthAdapter implements SpotifyOAuthAdapter {
  new({
    this.authCode = 'fake_code_123',
    this.overrideState,
    this.overrideRedirectPort,
  });

  final String authCode;
  final String? overrideState;
  final int? overrideRedirectPort;
  Uri? lastAuthorizationUri;
  Uri? lastEffectiveRedirectUri;

  @override
  Future<SpotifyAuthorizationResult> authorize({
    required Uri redirectUri,
    required Uri Function(Uri effectiveRedirectUri) buildAuthorizationUri,
  }) async {
    final effectiveRedirect = overrideRedirectPort != null
        ? redirectUri.replace(port: overrideRedirectPort)
        : redirectUri;
    final authUri = buildAuthorizationUri(effectiveRedirect);
    lastAuthorizationUri = authUri;
    lastEffectiveRedirectUri = effectiveRedirect;

    final state = overrideState ?? authUri.queryParameters['state']!;
    return SpotifyAuthorizationResult(
      callbackUri: effectiveRedirect.replace(
        queryParameters: {'code': authCode, 'state': state},
      ),
      effectiveRedirectUri: effectiveRedirect,
    );
  }
}

void main() {
  group('SpotifyAuthClient', () {
    late DateTime now;
    late InMemorySpotifyTokenStore tokenStore;

    setUp(() {
      now = DateTime.utc(2026, 12, 24, 12);
      tokenStore = InMemorySpotifyTokenStore();
    });

    test(
      'authorize completes full PKCE flow, persists token, and returns it',
      () async {
        Map<String, String>? capturedTokenBody;
        Uri? capturedTokenEndpoint;

        final adapter = _FakeOAuthAdapter(
          authCode: 'pkce_code_777',
          overrideRedirectPort: 45123,
        );
        final client = SpotifyAuthClient(
          tokenStore: tokenStore,
          oauthAdapter: adapter,
          clock: () => now,
          random: math.Random(1),
          httpClient: MockClient((request) async {
            capturedTokenEndpoint = request.url;
            capturedTokenBody = request.bodyFields;
            return http.Response(
              jsonEncode({
                'access_token': 'acc_new',
                'refresh_token': 'ref_new',
                'expires_in': 3600,
                'token_type': 'Bearer',
                'scope': 'user-read-playback-state',
              }),
              200,
            );
          }),
        );
        addTearDown(client.close);

        final token = await client.authorize(
          clientId: 'client_abc',
          redirectUrl: 'http://127.0.0.1/callback',
          scopes: 'user-read-playback-state',
          showDialog: true,
        );

        expect(token.clientId, equals('client_abc'));
        expect(token.accessToken, equals('acc_new'));
        expect(token.refreshToken, equals('ref_new'));
        expect(token.scope, equals('user-read-playback-state'));
        expect(token.expiry, equals(now.millisecondsSinceEpoch ~/ 1000 + 3600));
        expect(tokenStore.load(), equals(token));
        expect(client.cachedToken, equals(token));

        // Verify /authorize params
        final authParams = adapter.lastAuthorizationUri!.queryParameters;
        expect(authParams['client_id'], equals('client_abc'));
        expect(authParams['response_type'], equals('code'));
        expect(authParams['code_challenge_method'], equals('S256'));
        expect(authParams['show_dialog'], equals('true'));
        expect(
          authParams['redirect_uri'],
          equals('http://127.0.0.1:45123/callback'),
        );

        // Verify /api/token request uses exact same effectiveRedirectUri
        expect(
          capturedTokenEndpoint,
          equals(SpotifyAuthClient.defaultTokenEndpoint),
        );
        expect(capturedTokenBody!['grant_type'], equals('authorization_code'));
        expect(capturedTokenBody!['code'], equals('pkce_code_777'));
        expect(
          capturedTokenBody!['redirect_uri'],
          equals('http://127.0.0.1:45123/callback'),
        );
        expect(
          SpotifyPkce.createCodeChallenge(capturedTokenBody!['code_verifier']!),
          equals(authParams['code_challenge']),
        );
      },
    );

    test(
      'authorize supports legacy tokenSwapUrl without PKCE params',
      () async {
        Uri? capturedEndpoint;
        Map<String, String>? capturedBody;

        final adapter = _FakeOAuthAdapter(authCode: 'swap_code');
        final client = SpotifyAuthClient(
          tokenStore: tokenStore,
          oauthAdapter: adapter,
          tokenSwapUrl: 'https://swap.example.com/api/swap',
          clock: () => now,
          httpClient: MockClient((request) async {
            capturedEndpoint = request.url;
            capturedBody = request.bodyFields;
            return http.Response(
              jsonEncode({
                'access_token': 'swap_acc',
                'refresh_token': 'swap_ref',
                'expires_in': 1800,
              }),
              200,
            );
          }),
        );

        final token = await client.authorize(
          clientId: 'client_swap',
          redirectUrl: 'https://app.example.com/callback',
        );

        expect(token.accessToken, equals('swap_acc'));
        expect(
          adapter.lastAuthorizationUri!.queryParameters.containsKey(
            'code_challenge',
          ),
          isFalse,
        );
        expect(
          capturedEndpoint.toString(),
          equals('https://swap.example.com/api/swap'),
        );
        expect(
          capturedBody,
          equals({
            'code': 'swap_code',
            'redirect_uri': 'https://app.example.com/callback',
          }),
        );
      },
    );

    test(
      'authorize validates clientId, redirectUrl, and adapter presence',
      () async {
        final clientWithoutAdapter = SpotifyAuthClient(tokenStore: tokenStore);
        addTearDown(clientWithoutAdapter.close);

        await expectLater(
          () => clientWithoutAdapter.authorize(
            clientId: '   ',
            redirectUrl: 'http://127.0.0.1/callback',
          ),
          throwsA(isA<SpotifyAuthenticationException>()),
        );

        await expectLater(
          () => clientWithoutAdapter.authorize(
            clientId: 'client_1',
            redirectUrl: 'http://localhost:8080/callback',
          ),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'invalid_redirect_uri',
            ),
          ),
        );

        await expectLater(
          () => clientWithoutAdapter.authorize(
            clientId: 'client_1',
            redirectUrl: 'http://127.0.0.1/callback',
          ),
          throwsA(isA<SpotifyAuthenticationException>()),
        );

        await expectLater(
          () => clientWithoutAdapter.authorize(
            clientId: 'client_1',
            redirectUrl: 'http://127.0.0.1/callback',
            adapter: _FakeOAuthAdapter(overrideState: 'tampered_state'),
          ),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'invalid_state',
            ),
          ),
        );
      },
    );

    test('getValidAccessToken returns valid token and refreshes with '
        'single-flight lock', () async {
      final expiredAt = now.millisecondsSinceEpoch ~/ 1000 - 10;
      tokenStore.save(
        SpotifyToken(
          clientId: 'client_1',
          accessToken: 'expired_acc',
          refreshToken: 'orig_refresh',
          expiry: expiredAt,
        ),
      );

      var refreshRequests = 0;
      final client = SpotifyAuthClient(
        tokenStore: tokenStore,
        clock: () => now,
        httpClient: MockClient((request) async {
          refreshRequests++;
          await Future<void>.delayed(const Duration(milliseconds: 30));
          expect(request.bodyFields['grant_type'], equals('refresh_token'));
          expect(request.bodyFields['refresh_token'], equals('orig_refresh'));
          return http.Response(
            jsonEncode({
              'access_token': 'fresh_acc_$refreshRequests',
              'expires_in': 3600,
            }),
            200,
          );
        }),
      );

      // Fire 5 concurrent calls against expired token -> exactly 1 refresh!
      final results = await Future.wait(
        List.generate(5, (_) => client.getValidAccessToken()),
      );

      expect(refreshRequests, equals(1));
      expect(results, everyElement(equals('fresh_acc_1')));
      // Original refresh token preserved when server omits a rotated one
      expect(tokenStore.load()!.refreshToken, equals('orig_refresh'));

      // Subsequent call returns cached valid token without HTTP hit
      final cached = await client.getValidAccessToken();
      expect(cached, equals('fresh_acc_1'));
      expect(refreshRequests, equals(1));

      // forceRefresh bypasses valid expiry check
      final forced = await client.getValidAccessToken(forceRefresh: true);
      expect(forced, equals('fresh_acc_2'));
      expect(refreshRequests, equals(2));

      // Concurrent forceRefresh calls coalesce into a single HTTP refresh
      final concurrentForced = await Future.wait(
        List.generate(5, (_) => client.getValidAccessToken(forceRefresh: true)),
      );
      expect(refreshRequests, equals(3));
      expect(concurrentForced, everyElement(equals('fresh_acc_3')));
    });

    test(
      'getValidAccessToken refreshes proactively within expiryLeeway',
      () async {
        final expiringSoon = now.millisecondsSinceEpoch ~/ 1000 + 30;
        tokenStore.save(
          SpotifyToken(
            clientId: 'client_1',
            accessToken: 'soon_expired',
            refreshToken: 'ref_1',
            expiry: expiringSoon,
          ),
        );

        final client = SpotifyAuthClient(
          tokenStore: tokenStore,
          clock: () => now,
          httpClient: MockClient((request) async {
            return http.Response(
              jsonEncode({
                'access_token': 'renewed_early',
                'refresh_token': 'ref_rotated',
                'expires_in': 3600,
              }),
              200,
            );
          }),
        );

        final accessToken = await client.getValidAccessToken();
        expect(accessToken, equals('renewed_early'));
        expect(tokenStore.load()!.refreshToken, equals('ref_rotated'));
      },
    );

    test(
      'getValidAccessToken throws when logged out or missing refresh token',
      () async {
        final client = SpotifyAuthClient(
          tokenStore: tokenStore,
          clock: () => now,
        );

        await expectLater(
          client.getValidAccessToken,
          throwsA(isA<SpotifyAuthenticationException>()),
        );

        await client.saveToken(
          SpotifyToken(
            clientId: 'client_1',
            accessToken: 'expired_only',
            refreshToken: '',
            expiry: now.millisecondsSinceEpoch ~/ 1000 - 1,
          ),
        );

        await expectLater(
          client.getValidAccessToken,
          throwsA(isA<SpotifyAuthenticationException>()),
        );
      },
    );

    test('refreshAccessToken supports tokenRefreshUrl', () async {
      Uri? capturedUri;
      Map<String, String>? capturedBody;

      final client = SpotifyAuthClient(
        tokenStore: tokenStore,
        tokenRefreshUrl: 'https://refresh.example.com/api/refresh',
        clock: () => now,
        httpClient: MockClient((request) async {
          capturedUri = request.url;
          capturedBody = request.bodyFields;
          return http.Response(
            jsonEncode({
              'access_token': 'refreshed_via_backend',
              'expires_in': 3600,
            }),
            200,
          );
        }),
      );

      final token = await client.refreshAccessToken(
        clientId: 'client_1',
        refreshToken: 'ref_backend',
      );
      expect(token.accessToken, equals('refreshed_via_backend'));
      expect(token.refreshToken, equals('ref_backend'));
      expect(
        capturedUri.toString(),
        equals('https://refresh.example.com/api/refresh'),
      );
      expect(capturedBody, equals({'refresh_token': 'ref_backend'}));
    });

    test(
      'maps HTTP 429, 400 OAuth, malformed JSON, and network errors',
      () async {
        final rateLimited = SpotifyAuthClient(
          httpClient: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'error': {'status': 429, 'message': 'Slow down'},
              }),
              429,
              headers: {'retry-after': '12'},
            ),
          ),
        );
        await expectLater(
          () => rateLimited.exchangeAuthCode(
            clientId: 'c',
            redirectUrl: 'http://127.0.0.1/cb',
            authCode: 'code',
            codeVerifier: 'ver',
          ),
          throwsA(
            isA<SpotifyRateLimitException>().having(
              (e) => e.retryAfter,
              'retryAfter',
              const Duration(seconds: 12),
            ),
          ),
        );

        final quotaExceeded = SpotifyAuthClient(
          httpClient: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'error': {
                  'status': 429,
                  'message': 'Daily quota exceeded',
                  'reason': 'QUOTA_EXCEEDED',
                },
              }),
              429,
              headers: {'Retry-After': '60'},
            ),
          ),
        );
        await expectLater(
          () => quotaExceeded.refreshAccessToken(
            clientId: 'c',
            refreshToken: 'r',
          ),
          throwsA(isA<SpotifyQuotaExceededException>()),
        );

        final invalidJson = SpotifyAuthClient(
          httpClient: MockClient(
            (_) async => http.Response('["not-a-map"]', 200),
          ),
        );
        await expectLater(
          () => invalidJson.exchangeAuthCode(
            clientId: 'c',
            redirectUrl: 'http://127.0.0.1/cb',
            authCode: 'code',
            codeVerifier: 'ver',
          ),
          throwsA(isA<SpotifyAuthenticationException>()),
        );

        final missingFields = SpotifyAuthClient(
          httpClient: MockClient(
            (_) async =>
                http.Response(jsonEncode({'token_type': 'Bearer'}), 200),
          ),
        );
        await expectLater(
          () => missingFields.refreshAccessToken(
            clientId: 'c',
            refreshToken: 'r',
          ),
          throwsA(isA<SpotifyAuthenticationException>()),
        );

        final networkFailure = SpotifyAuthClient(
          httpClient: MockClient(
            (_) async => throw http.ClientException('offline'),
          ),
        );
        await expectLater(
          () => networkFailure.exchangeAuthCode(
            clientId: 'c',
            redirectUrl: 'http://127.0.0.1/cb',
            authCode: 'code',
            codeVerifier: 'ver',
          ),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.cause,
              'cause',
              isA<http.ClientException>(),
            ),
          ),
        );
      },
    );

    test(
      'loadToken, saveToken, and clearToken synchronize store and cache',
      () async {
        final client = SpotifyAuthClient(tokenStore: tokenStore);
        const token = SpotifyToken(
          clientId: 'c',
          accessToken: 'a',
          refreshToken: 'r',
          expiry: 9999999999,
        );

        expect(await client.loadToken(), isNull);
        await client.saveToken(token);
        expect(await client.loadToken(), equals(token));
        expect(tokenStore.load(), equals(token));

        await client.clearToken();
        expect(client.cachedToken, isNull);
        expect(tokenStore.load(), isNull);

        await client.saveToken(token);
        expect(client.cachedToken, equals(token));
        client.invalidateCache();
        expect(client.cachedToken, isNull);
        expect(tokenStore.load(), equals(token));
      },
    );

    test(
      'buildAuthorizationUri normalizes comma scopes and omits empty scope',
      () {
        final client = SpotifyAuthClient(tokenStore: tokenStore);
        addTearDown(client.close);

        final withCommaScopes = client.buildAuthorizationUri(
          clientId: 'cid',
          redirectUri: Uri.parse('spotify-sdk://auth'),
          state: 'st_1',
          scopes: 'app-remote-control, user-read-email , playlist-read-private',
          codeChallenge: 'challenge_1',
        );
        expect(
          withCommaScopes.queryParameters['scope'],
          equals('app-remote-control user-read-email playlist-read-private'),
        );

        final withEmptyScopes = client.buildAuthorizationUri(
          clientId: 'cid',
          redirectUri: Uri.parse('spotify-sdk://auth'),
          state: 'st_1',
          scopes: '',
          codeChallenge: 'challenge_1',
        );
        expect(withEmptyScopes.queryParameters.containsKey('scope'), isFalse);

        final withDefaultScopes = client.buildAuthorizationUri(
          clientId: 'cid',
          redirectUri: Uri.parse('spotify-sdk://auth'),
          state: 'st_1',
          codeChallenge: 'challenge_1',
        );
        expect(
          withDefaultScopes.queryParameters['scope'],
          equals(SpotifyAuthClient.defaultScopes),
        );
      },
    );

    test(
      'getValidAccessToken clears stale token on invalid_grant refresh error',
      () async {
        final expiredToken = SpotifyToken(
          clientId: 'cid',
          accessToken: 'expired_acc',
          refreshToken: 'expired_ref_180d',
          expiry: now.millisecondsSinceEpoch ~/ 1000 - 10,
        );
        tokenStore.save(expiredToken);

        final client = SpotifyAuthClient(
          tokenStore: tokenStore,
          clock: () => now,
          httpClient: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'error': 'invalid_grant',
                'error_description': 'Refresh token revoked or expired',
              }),
              400,
            ),
          ),
        );
        addTearDown(client.close);

        await expectLater(
          client.getValidAccessToken,
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'invalid_grant',
            ),
          ),
        );

        expect(client.cachedToken, isNull);
        expect(tokenStore.load(), isNull);
      },
    );
  });
}
