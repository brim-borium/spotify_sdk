import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:spotify_sdk_web/src/auth/auth_session_storage.dart';
import 'package:spotify_sdk_web/src/auth/oauth_window_adapter.dart';
import 'package:spotify_sdk_web/src/auth/spotify_auth_session.dart';
import 'package:web/web.dart' as web;

class _CountingAuthStorage extends InMemoryAuthStorage {
  int clearCount = 0;

  @override
  void clearToken() {
    clearCount++;
    super.clearToken();
  }
}

class _DirectOAuthAdapter implements SpotifyOAuthAdapter {
  new(this.code);

  final String code;

  @override
  Future<SpotifyAuthorizationResult> authorize(
    SpotifyAuthorizationRequest request,
  ) async {
    return SpotifyAuthorizationResult(
      callbackUri: request.redirectUri.replace(
        queryParameters: {'code': code, 'state': request.state},
      ),
      effectiveRedirectUri: request.redirectUri,
    );
  }
}

void main() {
  group('SpotifyAuthSession (backed by spotify_sdk_auth)', () {
    late _CountingAuthStorage storage;
    late FakeWindowAdapter windowAdapter;
    late SpotifyAuthSession session;

    setUp(() {
      SpotifyAuthSession.tokenSwapURL = null;
      SpotifyAuthSession.tokenRefreshURL = null;
      storage = _CountingAuthStorage();
      windowAdapter = FakeWindowAdapter(authCodeToReturn: 'fake_code_123');
      session = SpotifyAuthSession(
        storage: storage,
        windowAdapter: windowAdapter,
      );
    });

    tearDown(() {
      session.close();
      SpotifyAuthSession.tokenSwapURL = null;
      SpotifyAuthSession.tokenRefreshURL = null;
      web.window.localStorage.removeItem(
        BrowserSpotifyTokenStore.defaultStorageKey,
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

    test(
      'getValidAccessToken and deprecated getValidToken return active token',
      () async {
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

        expect(await session.getValidAccessToken(), equals('valid_token_abc'));
        // Verify deprecated getValidToken alias continues to work until v6.0.0.
        // ignore: deprecated_member_use_from_same_package
        expect(await session.getValidToken(), equals('valid_token_abc'));
        expect(session.currentToken?.accessToken, equals('valid_token_abc'));
      },
    );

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
              'scope': 'streaming',
            }),
            200,
          );
        }),
      );
      addTearDown(authSession.close);

      final token = await authSession.authorize(
        clientId: 'client_web',
        redirectUrl: 'https://example.com/callback',
      );

      expect(token.accessToken, equals('web_acc_1'));
      expect(token.refreshToken, equals('web_ref_1'));
      expect(storage.loadToken()?.accessToken, equals('web_acc_1'));
      expect(windowAdapter.lastAuthorizationUri, isNotNull);
      expect(windowAdapter.lastExpectedState, isNotEmpty);
    });

    test('authorize supports direct oauthAdapter injection', () async {
      final authSession = SpotifyAuthSession(
        storage: storage,
        oauthAdapter: _DirectOAuthAdapter('direct_code_99'),
        httpClient: MockClient((request) async {
          expect(request.bodyFields['code'], equals('direct_code_99'));
          return http.Response(
            jsonEncode({
              'access_token': 'direct_acc',
              'refresh_token': 'direct_ref',
              'expires_in': 3600,
            }),
            200,
          );
        }),
      );
      addTearDown(authSession.close);

      final token = await authSession.authorize(
        clientId: 'client_direct',
        redirectUrl: 'https://example.com/callback',
        scopes: 'streaming',
      );
      expect(token.accessToken, equals('direct_acc'));
      expect(token.refreshToken, equals('direct_ref'));
    });

    test(
      'authorize rejects http://localhost redirect URIs with actionable error',
      () async {
        await expectLater(
          () => session.authorize(
            clientId: 'client_web',
            redirectUrl: 'http://localhost:8080/callback',
          ),
          throwsA(
            isA<SpotifyAuthenticationException>()
                .having((e) => e.code, 'code', 'invalid_redirect_uri')
                .having((e) => e.message, 'message', contains('127.0.0.1')),
          ),
        );
      },
    );

    test(
      'getValidAccessToken auto-refreshes expired and within-leeway tokens',
      () async {
        final now = DateTime.utc(2026, 12, 24, 12);
        // Expires in 30s -> within default 60s expiryLeeway
        storage.saveToken(
          SpotifyToken(
            clientId: 'client_123',
            accessToken: 'soon_expiring_token',
            refreshToken: 'refresh_xyz',
            expiry: now.millisecondsSinceEpoch ~/ 1000 + 30,
          ),
        );

        final refreshSession = SpotifyAuthSession(
          storage: storage,
          windowAdapter: windowAdapter,
          clock: () => now,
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
        addTearDown(refreshSession.close);

        final token = await refreshSession.getValidAccessToken();
        expect(token, equals('refreshed_web_token'));
        expect(storage.loadToken()?.refreshToken, equals('rotated_refresh'));
      },
    );

    test('getValidAccessToken throws SpotifyAuthenticationException when '
        'logged out', () async {
      await expectLater(
        () => session.getValidAccessToken(),
        throwsA(isA<SpotifyAuthenticationException>()),
      );
    });

    test(
      'exchangeAuthCode and refreshSpotifyToken return legacy maps and honor '
      'dynamic tokenSwapURL / tokenRefreshURL without recreating lock',
      () async {
        final now = DateTime.utc(2026, 12, 24, 12);
        final seenUrls = <Uri>[];
        var refreshHits = 0;

        final dynamicSession = SpotifyAuthSession(
          storage: storage,
          windowAdapter: windowAdapter,
          clock: () => now,
          httpClient: MockClient((request) async {
            seenUrls.add(request.url);
            if (request.url.path.contains('refresh')) {
              refreshHits++;
              await Future<void>.delayed(const Duration(milliseconds: 20));
            }
            return http.Response(
              jsonEncode({
                'access_token': 'legacy_acc_$refreshHits',
                'refresh_token': 'legacy_ref',
                'expires_in': 3600,
                'token_type': 'Bearer',
                'scope': 'streaming',
              }),
              200,
            );
          }),
        );
        addTearDown(dynamicSession.close);

        // Start with legacy swap & refresh URLs
        SpotifyAuthSession.tokenSwapURL = 'https://backend.example.com/swap';
        SpotifyAuthSession.tokenRefreshURL =
            'https://backend.example.com/refresh';

        final exchanged = await dynamicSession.exchangeAuthCode(
          clientId: 'c1',
          redirectUrl: 'https://app.example.com/cb',
          authCode: 'code_1',
          codeVerifier: 'verifier_1',
        );
        expect(exchanged['access_token'], equals('legacy_acc_0'));
        expect(exchanged['refresh_token'], equals('legacy_ref'));
        expect(exchanged['expires_in'], equals(3600));
        expect(exchanged['token_type'], equals('Bearer'));
        expect(exchanged['scope'], equals('streaming'));
        expect(
          seenUrls.last.toString(),
          equals('https://backend.example.com/swap'),
        );

        final refreshed = await dynamicSession.refreshSpotifyToken(
          'c1',
          'legacy_ref',
        );
        expect(refreshed['access_token'], equals('legacy_acc_1'));
        expect(
          seenUrls.last.toString(),
          equals('https://backend.example.com/refresh'),
        );

        // Switch URL dynamically and confirm single-flight refresh lock still
        // coalesces concurrent calls into a single request
        SpotifyAuthSession.tokenRefreshURL =
            'https://backend2.example.com/refresh';
        storage.saveToken(
          SpotifyToken(
            clientId: 'c1',
            accessToken: 'expired',
            refreshToken: 'legacy_ref',
            expiry: now.millisecondsSinceEpoch ~/ 1000 - 10,
          ),
        );

        refreshHits = 0;
        final concurrent = await Future.wait(
          List.generate(4, (_) => dynamicSession.getValidAccessToken()),
        );
        expect(refreshHits, equals(1));
        expect(concurrent, everyElement(equals('legacy_acc_1')));
        expect(
          seenUrls.last.toString(),
          equals('https://backend2.example.com/refresh'),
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
        addTearDown(rateLimitSession.close);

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
        addTearDown(errSession.close);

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

    test(
      'clearToken removes token from sync storage once and invalidates cache',
      () async {
        storage.saveToken(
          const SpotifyToken(
            clientId: 'client_123',
            accessToken: 'valid_token_abc',
            refreshToken: 'refresh_xyz',
            expiry: 9999999999,
          ),
        );
        expect(await session.getValidAccessToken(), equals('valid_token_abc'));

        session.clearToken();
        expect(storage.loadToken(), isNull);
        expect(storage.clearCount, equals(1));
        expect(session.currentToken, isNull);
        await expectLater(
          () => session.getValidAccessToken(),
          throwsA(isA<SpotifyAuthenticationException>()),
        );
      },
    );

    test(
      'supports async CallbackSpotifyTokenStore and clears it exactly once',
      () async {
        SpotifyToken? stored = const SpotifyToken(
          clientId: 'async_client',
          accessToken: 'async_valid_token',
          refreshToken: 'async_refresh',
          expiry: 9999999999,
        );
        var clearCalls = 0;

        final asyncStore = CallbackSpotifyTokenStore(
          onLoad: () async => stored,
          onSave: (token) async {
            stored = token;
          },
          onClear: () async {
            clearCalls++;
            stored = null;
          },
        );

        final asyncSession = SpotifyAuthSession(
          tokenStore: asyncStore,
          windowAdapter: windowAdapter,
        );
        addTearDown(asyncSession.close);

        // Async store cannot be loaded synchronously before first async read
        expect(asyncSession.currentToken, isNull);

        expect(
          await asyncSession.getValidAccessToken(),
          equals('async_valid_token'),
        );
        expect(
          asyncSession.currentToken?.accessToken,
          equals('async_valid_token'),
        );

        asyncSession.clearToken();
        expect(asyncSession.currentToken, isNull);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(clearCalls, equals(1));
        expect(stored, isNull);
      },
    );

    test('supports synchronous tokenStore for currentToken lookup', () {
      final syncStore = InMemorySpotifyTokenStore(
        initialToken: const SpotifyToken(
          clientId: 'sync_client',
          accessToken: 'sync_acc',
          refreshToken: 'sync_ref',
          expiry: 9999999999,
        ),
      );
      final syncSession = SpotifyAuthSession(
        tokenStore: syncStore,
        windowAdapter: windowAdapter,
      );
      addTearDown(syncSession.close);

      expect(syncSession.currentToken?.accessToken, equals('sync_acc'));
    });

    test('OAuthWindowAdapterBridge bridges OAuthWindowAdapter to '
        'SpotifyOAuthAdapter', () async {
      final fake = FakeWindowAdapter(authCodeToReturn: 'bridged_code');
      final bridge = OAuthWindowAdapterBridge(fake);
      final redirect = Uri.parse('https://app.example.com/callback');

      final result = await bridge.authorize(
        SpotifyAuthorizationRequest(
          clientId: 'cid',
          redirectUri: redirect,
          pkce: const SpotifyPkcePair(
            codeVerifier:
                'verifier_value_for_bridge_test_012345678901234567890',
            codeChallenge: 'bridge_challenge',
          ),
          state: 'bridge_state',
          buildAuthorizationUri: (effective) => Uri.https(
            'accounts.spotify.com',
            '/authorize',
            {'redirect_uri': effective.toString(), 'state': 'bridge_state'},
          ),
        ),
      );

      expect(fake.lastExpectedState, equals('bridge_state'));
      expect(result.effectiveRedirectUri, equals(redirect));
      expect(
        result.callbackUri!.queryParameters['code'],
        equals('bridged_code'),
      );
      expect(
        result.callbackUri!.queryParameters['state'],
        equals('bridge_state'),
      );
    });

    group('BrowserWindowAdapter', () {
      test('handlePopupCallback is a safe no-op without window.opener', () {
        expect(BrowserWindowAdapter.handlePopupCallback, returnsNormally);
      });

      test('expectedCallbackOrigin derives origin from redirect_uri or '
          'falls back cleanly', () {
        expect(
          BrowserWindowAdapter.expectedCallbackOrigin(
            Uri.https('accounts.spotify.com', '/authorize', {
              'redirect_uri': 'http://127.0.0.1:8080/callback.html',
            }),
            fallbackOrigin: 'https://fallback.example.com',
          ),
          equals('http://127.0.0.1:8080'),
        );
        expect(
          BrowserWindowAdapter.expectedCallbackOrigin(
            Uri.https('accounts.spotify.com', '/authorize'),
            fallbackOrigin: 'https://fallback.example.com',
          ),
          equals('https://fallback.example.com'),
        );
      });

      test(
        'requestAuthCode ignores messages from unexpected origins',
        () async {
          var closed = false;
          final adapter = BrowserWindowAdapter(
            pollInterval: const Duration(milliseconds: 10),
            openWindow: (url, name) {
              unawaited(
                Future<void>.delayed(const Duration(milliseconds: 15), () {
                  web.window.postMessage(
                    '?code=untrusted_code&state=popup_state'.toJS,
                    web.window.location.origin.toJS,
                  );
                }),
              );
              unawaited(
                Future<void>.delayed(const Duration(milliseconds: 40), () {
                  closed = true;
                }),
              );
              return (
                isClosed: () => closed,
                close: () {
                  closed = true;
                },
              );
            },
          );

          await expectLater(
            () => adapter.requestAuthCode(
              authorizationUri: Uri.https(
                'accounts.spotify.com',
                '/authorize',
                {'redirect_uri': 'https://other-origin.example.com/callback'},
              ),
              expectedState: 'popup_state',
            ),
            throwsA(isA<SpotifyUserCancelledException>()),
          );
        },
      );

      test('parseCallbackMessage handles query, full URI, and errors', () {
        expect(
          BrowserWindowAdapter.parseCallbackMessage(
            rawMessage: '?code=abc&state=st1',
            expectedState: 'st1',
          ),
          equals('abc'),
        );
        expect(
          BrowserWindowAdapter.parseCallbackMessage(
            rawMessage: 'code=bare_code&state=st_bare',
            expectedState: 'st_bare',
          ),
          equals('bare_code'),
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
        expect(
          () => BrowserWindowAdapter.parseCallbackMessage(
            rawMessage: '?code=abc&state=wrong',
            expectedState: 'expected',
          ),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'invalid_state',
            ),
          ),
        );
        expect(
          () => BrowserWindowAdapter.parseCallbackMessage(
            rawMessage: '?error=invalid_scope&state=st4',
            expectedState: 'st4',
          ),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'invalid_scope',
            ),
          ),
        );
        expect(
          () => BrowserWindowAdapter.parseCallbackMessage(
            rawMessage: '?state=st5',
            expectedState: 'st5',
          ),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'missing_code',
            ),
          ),
        );
      });

      test(
        'requestAuthCode receives postMessage callback and closes popup',
        () async {
          var closed = false;
          final adapter = BrowserWindowAdapter(
            pollInterval: const Duration(milliseconds: 10),
            openWindow: (url, name) {
              unawaited(
                Future<void>.delayed(const Duration(milliseconds: 20), () {
                  web.window.postMessage(
                    '?code=popup_code_42&state=popup_state'.toJS,
                    '*'.toJS,
                  );
                }),
              );
              return (
                isClosed: () => closed,
                close: () {
                  closed = true;
                },
              );
            },
          );

          final code = await adapter.requestAuthCode(
            authorizationUri: Uri.https('accounts.spotify.com', '/authorize'),
            expectedState: 'popup_state',
          );

          expect(code, equals('popup_code_42'));
          expect(closed, isTrue);
        },
      );

      test('requestAuthCode throws SpotifyUserCancelledException when popup '
          'closes without callback', () async {
        var closed = false;
        final adapter = BrowserWindowAdapter(
          pollInterval: const Duration(milliseconds: 10),
          openWindow: (url, name) {
            unawaited(
              Future<void>.delayed(const Duration(milliseconds: 20), () {
                closed = true;
              }),
            );
            return (
              isClosed: () => closed,
              close: () {
                closed = true;
              },
            );
          },
        );

        await expectLater(
          () => adapter.requestAuthCode(
            authorizationUri: Uri.https('accounts.spotify.com', '/authorize'),
            expectedState: 'popup_state',
          ),
          throwsA(
            isA<SpotifyUserCancelledException>().having(
              (e) => e.code,
              'code',
              'userCancelled',
            ),
          ),
        );
      });

      test('requestAuthCode throws SpotifyAuthenticationException when popup '
          'is blocked', () async {
        final adapter = BrowserWindowAdapter(
          pollInterval: const Duration(milliseconds: 10),
          openWindow: (url, name) => null,
        );

        await expectLater(
          () => adapter.requestAuthCode(
            authorizationUri: Uri.https('accounts.spotify.com', '/authorize'),
            expectedState: 'popup_state',
          ),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'popup_blocked',
            ),
          ),
        );
      });
    });

    test(
      'BrowserAuthStorage and InMemoryAuthStorage persist and clear tokens',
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
        expect(browserStorage.loadToken(), equals(token));

        await browserStorage.clear();
        expect(await browserStorage.load(), isNull);

        final memStorage = InMemoryAuthStorage();
        await memStorage.save(token);
        expect(await memStorage.load(), equals(token));
        await memStorage.clear();
        expect(await memStorage.load(), isNull);
      },
    );
  });
}
