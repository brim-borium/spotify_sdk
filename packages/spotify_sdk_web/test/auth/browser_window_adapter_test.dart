import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_web/spotify_sdk_web.dart';
import 'package:web/web.dart' as web;

SpotifyAuthorizationRequest _makeRequest({
  String redirectUrl = 'https://app.example.com/callback',
  String state = 'popup_state',
}) {
  final redirectUri = Uri.parse(redirectUrl);
  return SpotifyAuthorizationRequest(
    clientId: 'client_web',
    redirectUri: redirectUri,
    pkce: const SpotifyPkcePair(
      codeVerifier: 'verifier_value_for_browser_test_01234567890123456789',
      codeChallenge: 'browser_challenge',
    ),
    state: state,
    buildAuthorizationUri: (effectiveRedirectUri) =>
        Uri.https('accounts.spotify.com', '/authorize', {
          'client_id': 'client_web',
          'redirect_uri': effectiveRedirectUri.toString(),
          'response_type': 'code',
          'state': state,
          'code_challenge': 'browser_challenge',
          'code_challenge_method': 'S256',
        }),
  );
}

void main() {
  group('BrowserWindowAdapter', () {
    tearDown(() {
      web.window.localStorage.removeItem(
        BrowserSpotifyTokenStore.defaultStorageKey,
      );
    });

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
      expect(
        BrowserWindowAdapter.expectedCallbackOrigin(
          Uri.https('accounts.spotify.com', '/authorize', {
            'redirect_uri': 'spotify-sdk://auth',
          }),
          fallbackOrigin: 'https://fallback.example.com',
        ),
        equals('https://fallback.example.com'),
      );
    });

    test('parseCallbackUri anchors query strings and parses full URIs', () {
      final redirectUri = Uri.parse('https://app.example.com/callback');

      final fromQuery = BrowserWindowAdapter.parseCallbackUri(
        rawMessage: '?code=abc&state=st1',
        redirectUri: redirectUri,
      );
      expect(fromQuery.origin, equals('https://app.example.com'));
      expect(fromQuery.path, equals('/callback'));
      expect(
        fromQuery.queryParameters,
        equals({'code': 'abc', 'state': 'st1'}),
      );

      final fromBareQuery = BrowserWindowAdapter.parseCallbackUri(
        rawMessage: 'code=bare_code&state=st_bare',
        redirectUri: redirectUri,
      );
      expect(fromBareQuery.queryParameters['code'], equals('bare_code'));
      expect(fromBareQuery.queryParameters['state'], equals('st_bare'));

      final fromFullUri = BrowserWindowAdapter.parseCallbackUri(
        rawMessage: 'https://app.example.com/callback?code=xyz&state=st2',
        redirectUri: redirectUri,
      );
      expect(fromFullUri.queryParameters['code'], equals('xyz'));
      expect(fromFullUri.queryParameters['state'], equals('st2'));

      expect(
        () => BrowserWindowAdapter.parseCallbackUri(
          rawMessage: 'http://[::1',
          redirectUri: redirectUri,
        ),
        throwsA(
          isA<SpotifyAuthenticationException>().having(
            (e) => e.code,
            'code',
            'authenticationError',
          ),
        ),
      );
    });

    test('authorize receives same-origin postMessage callback, closes popup, '
        'and returns raw callback URI', () async {
      var closed = false;
      String? openedUrl;
      final redirectUrl = '${web.window.location.origin}/callback';

      final adapter = BrowserWindowAdapter(
        pollInterval: const Duration(milliseconds: 10),
        openWindow: (url, name) {
          openedUrl = url;
          unawaited(
            Future<void>.delayed(const Duration(milliseconds: 20), () {
              web.window.postMessage(
                '?code=popup_code_42&state=popup_state'.toJS,
                web.window.location.origin.toJS,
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

      final result = await adapter.authorize(
        _makeRequest(redirectUrl: redirectUrl),
      );

      expect(openedUrl, contains('accounts.spotify.com/authorize'));
      expect(result.effectiveRedirectUri.toString(), equals(redirectUrl));
      expect(
        result.callbackUri.queryParameters['code'],
        equals('popup_code_42'),
      );
      expect(
        result.callbackUri.queryParameters['state'],
        equals('popup_state'),
      );
      expect(closed, isTrue);
    });

    test('authorize ignores messages from unexpected origins', () async {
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
        () => adapter.authorize(
          _makeRequest(redirectUrl: 'https://other-origin.example.com/cb'),
        ),
        throwsA(isA<SpotifyUserCancelledException>()),
      );
    });

    test('authorize throws SpotifyUserCancelledException when popup closes '
        'without callback', () async {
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
        () => adapter.authorize(
          _makeRequest(redirectUrl: '${web.window.location.origin}/callback'),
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

    test('authorize rejects non-HTTP(S) custom redirect schemes before '
        'opening a popup', () async {
      var opened = false;
      final adapter = BrowserWindowAdapter(
        pollInterval: const Duration(milliseconds: 10),
        openWindow: (url, name) {
          opened = true;
          return null;
        },
      );

      await expectLater(
        () =>
            adapter.authorize(_makeRequest(redirectUrl: 'spotify-sdk://auth')),
        throwsA(
          isA<SpotifyAuthenticationException>().having(
            (e) => e.code,
            'code',
            'invalid_redirect_uri',
          ),
        ),
      );
      expect(opened, isFalse);
    });

    test('authorize throws SpotifyAuthenticationException when popup is '
        'blocked', () async {
      final adapter = BrowserWindowAdapter(
        pollInterval: const Duration(milliseconds: 10),
        openWindow: (url, name) => null,
      );

      await expectLater(
        () => adapter.authorize(
          _makeRequest(redirectUrl: '${web.window.location.origin}/callback'),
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

    test(
      'integrates directly with SpotifyAuthClient so callback validation '
      'runs once for code, cancellation, state mismatch, and errors',
      () async {
        const redirectOrigin = 'https://app.example.com';
        const redirectUrl = '$redirectOrigin/callback';

        BrowserWindowAdapter adapterPosting(
          String Function(String state) messageForState,
        ) {
          return BrowserWindowAdapter(
            pollInterval: const Duration(milliseconds: 10),
            openWindow: (url, name) {
              final state = Uri.parse(url).queryParameters['state']!;
              var closed = false;
              unawaited(
                Future<void>.delayed(const Duration(milliseconds: 15), () {
                  web.window.dispatchEvent(
                    web.MessageEvent(
                      'message',
                      web.MessageEventInit(
                        data: messageForState(state).toJS,
                        origin: redirectOrigin,
                      ),
                    ),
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
        }

        const tokenStore = BrowserSpotifyTokenStore();
        final client = SpotifyAuthClient(
          tokenStore: tokenStore,
          oauthAdapter: adapterPosting(
            (state) => '?code=web_code_1&state=$state',
          ),
          httpClient: MockClient((request) async {
            expect(request.bodyFields['code'], equals('web_code_1'));
            expect(request.bodyFields['code_verifier'], isNotEmpty);
            return http.Response(
              jsonEncode({
                'access_token': 'browser_acc_1',
                'refresh_token': 'browser_ref_1',
                'expires_in': 3600,
                'scope': 'streaming',
              }),
              200,
            );
          }),
        );
        addTearDown(client.close);

        final token = await client.authorize(
          clientId: 'client_web',
          redirectUrl: redirectUrl,
          scopes: 'streaming',
        );
        expect(token.accessToken, equals('browser_acc_1'));
        expect(tokenStore.load()?.accessToken, equals('browser_acc_1'));

        // access_denied -> SpotifyUserCancelledException
        await expectLater(
          () => client.authorize(
            clientId: 'client_web',
            redirectUrl: redirectUrl,
            adapter: adapterPosting(
              (state) => '?error=access_denied&state=$state',
            ),
          ),
          throwsA(isA<SpotifyUserCancelledException>()),
        );

        // Mismatched state -> invalid_state
        await expectLater(
          () => client.authorize(
            clientId: 'client_web',
            redirectUrl: redirectUrl,
            adapter: adapterPosting((_) => '?code=web_code_2&state=tampered'),
          ),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'invalid_state',
            ),
          ),
        );

        // OAuth error -> preserved error code
        await expectLater(
          () => client.authorize(
            clientId: 'client_web',
            redirectUrl: redirectUrl,
            adapter: adapterPosting(
              (state) => '?error=invalid_scope&state=$state',
            ),
          ),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'invalid_scope',
            ),
          ),
        );
      },
    );
  });
}
