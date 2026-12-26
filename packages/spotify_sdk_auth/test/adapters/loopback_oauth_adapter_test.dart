@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:test/test.dart';

SpotifyAuthorizationRequest _makeRequest(
  String redirectUrl, {
  Uri Function(Uri effectiveRedirectUri)? buildAuthorizationUri,
}) {
  final redirectUri = Uri.parse(redirectUrl);
  return SpotifyAuthorizationRequest(
    clientId: 'cid',
    redirectUri: redirectUri,
    pkce: const SpotifyPkcePair(
      codeVerifier: 'verifier_value_for_loopback_test_01234567890123456789',
      codeChallenge: 'challenge_value',
    ),
    state: 'state_abc',
    buildAuthorizationUri:
        buildAuthorizationUri ??
        (effectiveRedirectUri) =>
            Uri.https('accounts.spotify.com', '/authorize', {
              'redirect_uri': effectiveRedirectUri.toString(),
              'state': 'state_abc',
            }),
  );
}

void main() {
  group('LoopbackOAuthAdapter', () {
    test(
      'binds ephemeral 127.0.0.1 port, ignores 404/non-GET/prefetch requests, '
      'and returns callback',
      () async {
        Uri? launchedUri;
        final httpClient = http.Client();
        addTearDown(httpClient.close);

        final adapter = LoopbackOAuthAdapter(
          launchUrl: (uri) {
            launchedUri = uri;
            final redirectUri = Uri.parse(uri.queryParameters['redirect_uri']!);
            final state = uri.queryParameters['state']!;

            unawaited(() async {
              // Unrelated path should return 404 without completing flow.
              final faviconResp = await httpClient.get(
                redirectUri.replace(path: '/favicon.ico'),
              );
              expect(faviconResp.statusCode, equals(404));

              // Non-GET request on callback path should return 405 and wait.
              final headResp = await httpClient.head(redirectUri);
              expect(headResp.statusCode, equals(405));

              // Parameterless prefetch/reload on callback path should return
              // 400 without completing the OAuth flow prematurely.
              final prefetchResp = await httpClient.get(redirectUri);
              expect(prefetchResp.statusCode, equals(400));

              // Real OAuth callback should return 200 HTML.
              final callbackResp = await httpClient.get(
                redirectUri.replace(
                  queryParameters: {'code': 'ephemeral_code', 'state': state},
                ),
              );
              expect(callbackResp.statusCode, equals(200));
              expect(callbackResp.body, contains('Authorization complete'));
            }());
          },
        );

        final result = await adapter.authorize(
          _makeRequest('http://127.0.0.1/callback'),
        );

        expect(launchedUri, isNotNull);
        expect(result.effectiveRedirectUri.host, equals('127.0.0.1'));
        expect(result.effectiveRedirectUri.port, greaterThan(0));
        expect(result.effectiveRedirectUri.path, equals('/callback'));
        expect(
          result.callbackUri!.queryParameters['code'],
          equals('ephemeral_code'),
        );
        expect(
          result.callbackUri!.queryParameters['state'],
          equals('state_abc'),
        );
      },
    );

    test('responds with 400 and custom errorHtml on error callback', () async {
      final httpClient = http.Client();
      addTearDown(httpClient.close);

      final adapter = LoopbackOAuthAdapter(
        errorHtml: '<h1>Custom Error</h1>',
        launchUrl: (uri) {
          final redirectUri = Uri.parse(uri.queryParameters['redirect_uri']!);
          unawaited(() async {
            final resp = await httpClient.get(
              redirectUri.replace(
                queryParameters: {'error': 'access_denied', 'state': 'st_err'},
              ),
            );
            expect(resp.statusCode, equals(400));
            expect(resp.body, equals('<h1>Custom Error</h1>'));
          }());
        },
      );

      final result = await adapter.authorize(
        _makeRequest(
          'http://127.0.0.1',
          buildAuthorizationUri: (effectiveRedirectUri) => Uri.https(
            'accounts.spotify.com',
            '/authorize',
            {'redirect_uri': effectiveRedirectUri.toString()},
          ),
        ),
      );

      expect(result.effectiveRedirectUri.path, equals('/'));
      expect(
        result.callbackUri!.queryParameters['error'],
        equals('access_denied'),
      );
    });

    test('supports fixed port when useEphemeralPort is false', () async {
      // Reserve and release an available port for deterministic binding.
      final probe = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final freePort = probe.port;
      await probe.close(force: true);

      final httpClient = http.Client();
      addTearDown(httpClient.close);

      final adapter = LoopbackOAuthAdapter(
        useEphemeralPort: false,
        launchUrl: (uri) {
          final redirectUri = Uri.parse(uri.queryParameters['redirect_uri']!);
          unawaited(
            httpClient.get(
              redirectUri.replace(queryParameters: {'code': 'fixed_port_code'}),
            ),
          );
        },
      );

      final result = await adapter.authorize(
        _makeRequest(
          'http://127.0.0.1:$freePort/cb',
          buildAuthorizationUri: (effectiveRedirectUri) => Uri.https(
            'accounts.spotify.com',
            '/authorize',
            {'redirect_uri': effectiveRedirectUri.toString()},
          ),
        ),
      );

      expect(result.effectiveRedirectUri.port, equals(freePort));
      expect(
        result.callbackUri!.queryParameters['code'],
        equals('fixed_port_code'),
      );
    });

    test('rejects http://localhost before binding a server', () async {
      var launched = false;
      final adapter = LoopbackOAuthAdapter(
        launchUrl: (_) {
          launched = true;
        },
      );

      await expectLater(
        () => adapter.authorize(
          _makeRequest(
            'http://localhost:8080/callback',
            buildAuthorizationUri: (u) => u,
          ),
        ),
        throwsA(
          isA<SpotifyAuthenticationException>()
              .having((e) => e.code, 'code', 'invalid_redirect_uri')
              .having((e) => e.message, 'message', contains('127.0.0.1')),
        ),
      );
      expect(launched, isFalse);
    });

    test(
      'times out cleanly and throws SpotifyAuthenticationException',
      () async {
        final adapter = LoopbackOAuthAdapter(
          timeout: const Duration(milliseconds: 50),
          launchUrl: (_) {},
        );

        await expectLater(
          () => adapter.authorize(
            _makeRequest(
              'http://127.0.0.1/callback',
              buildAuthorizationUri: (u) => u,
            ),
          ),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'authentication_timeout',
            ),
          ),
        );
      },
    );

    test(
      'wraps launchUrl Exception into SpotifyAuthenticationException',
      () async {
        final adapter = LoopbackOAuthAdapter(
          launchUrl: (_) => throw Exception('browser unavailable'),
        );

        await expectLater(
          () => adapter.authorize(
            _makeRequest(
              'http://127.0.0.1/callback',
              buildAuthorizationUri: (u) => u,
            ),
          ),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'launch_failed',
            ),
          ),
        );
      },
    );

    test(
      'maps port bind collision to SpotifyAuthenticationException',
      () async {
        final busyServer = await HttpServer.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        addTearDown(() => busyServer.close(force: true));

        final adapter = LoopbackOAuthAdapter(
          useEphemeralPort: false,
          launchUrl: (_) {},
        );

        await expectLater(
          () => adapter.authorize(
            _makeRequest(
              'http://127.0.0.1:${busyServer.port}/callback',
              buildAuthorizationUri: (u) => u,
            ),
          ),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'loopback_bind_error',
            ),
          ),
        );
      },
    );
  });
}
