import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:spotify_sdk_web_api/player.dart';
import 'package:test/test.dart';

class _FakeTokenProvider implements SpotifyAccessTokenProvider {
  new(this._handler);

  final Future<String> Function({required bool forceRefresh}) _handler;
  final List<bool> forceRefreshCalls = <bool>[];

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) {
    forceRefreshCalls.add(forceRefresh);
    return _handler(forceRefresh: forceRefresh);
  }
}

class _TrackingClient extends http.BaseClient {
  new(this._delegate);

  final http.Client _delegate;
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _delegate.send(request);

  @override
  void close() {
    closed = true;
    _delegate.close();
    super.close();
  }
}

void main() {
  group('SpotifyWebApiHttpClient', () {
    test('validates constructor retry configuration', () {
      final provider = _FakeTokenProvider(({required forceRefresh}) async {
        return 'tok';
      });

      expect(
        () => SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: const SpotifyWebApiClientOptions(maxRateLimitRetries: -1),
        ),
        throwsRangeError,
      );
      expect(
        () => SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: const SpotifyWebApiClientOptions(
            maxRetryWait: Duration(seconds: -1),
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: const SpotifyWebApiClientOptions(
            defaultRateLimitDelay: Duration(milliseconds: -1),
          ),
        ),
        throwsArgumentError,
      );
    });

    test('exposes unified SpotifyWebApiClientOptions properties', () {
      final provider = _FakeTokenProvider(({required forceRefresh}) async {
        return 'tok';
      });
      SpotifyErrorDomain customResolver(Uri uri) => SpotifyErrorDomain.library;
      final options = SpotifyWebApiClientOptions(
        maxRateLimitRetries: 5,
        maxRetryWait: const Duration(seconds: 12),
        defaultRateLimitDelay: const Duration(milliseconds: 500),
        defaultErrorDomain: SpotifyErrorDomain.playback,
        errorDomainResolver: customResolver,
        throwOnError: false,
      );

      final client = SpotifyWebApiHttpClient(
        tokenProvider: provider,
        options: options,
      );

      expect(client.options, same(options));
      expect(client.maxRateLimitRetries, 5);
      expect(client.maxRetryWait, const Duration(seconds: 12));
      expect(client.defaultRateLimitDelay, const Duration(milliseconds: 500));
      expect(client.defaultErrorDomain, SpotifyErrorDomain.playback);
      expect(client.errorDomainResolver, same(customResolver));
      expect(client.throwOnError, isFalse);

      client.close();
    });

    test(
      'injects Authorization header and preserves method, headers, and body',
      () async {
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          return 'initial_token';
        });

        late http.Request captured;
        final mockClient = MockClient((request) async {
          captured = request;
          return http.Response('{"ok":true}', 200);
        });

        final client = SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(inner: mockClient),
        );

        final response = await client.put(
          Uri.https('api.spotify.com', '/v1/me/player'),
          headers: const <String, String>{
            'Content-Type': 'application/json',
            'authorization': 'Bearer stale_header',
            'X-Custom': 'value',
          },
          body: jsonEncode(const <String, dynamic>{
            'device_ids': <String>['dev_1'],
            'play': true,
          }),
        );

        expect(response.statusCode, 200);
        expect(provider.forceRefreshCalls, <bool>[false]);
        expect(captured.method, 'PUT');
        expect(captured.headers['Authorization'], 'Bearer initial_token');
        expect(
          captured.headers.keys.where(
            (k) => k.toLowerCase() == 'authorization',
          ),
          const <String>['Authorization'],
        );
        expect(captured.headers['X-Custom'], 'value');
        expect(jsonDecode(captured.body), const <String, dynamic>{
          'device_ids': <String>['dev_1'],
          'play': true,
        });
      },
    );

    test('handles 204 No Content without error', () async {
      final provider = _FakeTokenProvider(({required forceRefresh}) async {
        return 'tok';
      });
      final client = SpotifyWebApiHttpClient(
        tokenProvider: provider,
        options: SpotifyWebApiClientOptions(
          inner: MockClient((_) async => http.Response('', 204)),
        ),
      );

      final response = await client.put(
        Uri.https('api.spotify.com', '/v1/me/player/pause'),
      );
      expect(response.statusCode, 204);
      expect(response.body, isEmpty);
    });

    group('HTTP 401 refresh retry', () {
      test(
        'refreshes token once and retries request with intact body',
        () async {
          var currentToken = 'expired_token';
          final provider = _FakeTokenProvider(({required forceRefresh}) async {
            if (forceRefresh) {
              currentToken = 'fresh_token';
            }
            return currentToken;
          });

          final seenTokens = <String?>[];
          final seenBodies = <String>[];
          final mockClient = MockClient((request) async {
            seenTokens.add(request.headers['Authorization']);
            seenBodies.add(request.body);
            if (seenTokens.length == 1) {
              return http.Response(
                '{"error":{"status":401,"message":"The access token expired"}}',
                401,
              );
            }
            return http.Response('{"status":"ok"}', 200);
          });

          final client = SpotifyWebApiHttpClient(
            tokenProvider: provider,
            options: SpotifyWebApiClientOptions(inner: mockClient),
          );

          final response = await client.post(
            Uri.https('api.spotify.com', '/v1/me/player/queue'),
            headers: const <String, String>{'Content-Type': 'application/json'},
            body: '{"uri":"spotify:track:123"}',
          );

          expect(response.statusCode, 200);
          expect(provider.forceRefreshCalls, <bool>[false, true]);
          expect(seenTokens, <String>[
            'Bearer expired_token',
            'Bearer fresh_token',
          ]);
          expect(seenBodies, <String>[
            '{"uri":"spotify:track:123"}',
            '{"uri":"spotify:track:123"}',
          ]);
        },
      );

      test('guards against infinite retry loop on repeated 401', () async {
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          return forceRefresh ? 'still_bad_token' : 'bad_token';
        });

        var attempts = 0;
        final mockClient = MockClient((request) async {
          attempts++;
          return http.Response(
            '{"error":{"status":401,"message":"Invalid access token"}}',
            401,
          );
        });

        final client = SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(inner: mockClient),
        );

        await expectLater(
          client.get(Uri.https('api.spotify.com', '/v1/me')),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.message,
              'message',
              'Invalid access token',
            ),
          ),
        );

        expect(attempts, 2);
        expect(provider.forceRefreshCalls, <bool>[false, true]);
      });

      test(
        'surfaces SpotifyAuthenticationException when forceRefresh fails for '
        'non-refreshable external token',
        () async {
          final provider = _FakeTokenProvider(({required forceRefresh}) async {
            if (forceRefresh) {
              throw StateError('External token cannot be refreshed');
            }
            return 'external_token';
          });

          var attempts = 0;
          final mockClient = MockClient((request) async {
            attempts++;
            return http.Response(
              '{"error":{"status":401,"message":"Token expired"}}',
              401,
            );
          });

          final client = SpotifyWebApiHttpClient(
            tokenProvider: provider,
            options: SpotifyWebApiClientOptions(inner: mockClient),
          );

          await expectLater(
            client.get(Uri.https('api.spotify.com', '/v1/me')),
            throwsA(
              isA<SpotifyAuthenticationException>()
                  .having((e) => e.code, 'code', 'token_refresh_failed')
                  .having((e) => e.cause, 'cause', isA<StateError>()),
            ),
          );

          expect(attempts, 1);
          expect(provider.forceRefreshCalls, <bool>[false, true]);
        },
      );

      test('rethrows SpotifyAuthenticationException (e.g. invalid_grant) from '
          'tokenProvider untouched', () async {
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          if (forceRefresh) {
            throw const SpotifyAuthenticationException(
              'Refresh token revoked',
              code: 'invalid_grant',
            );
          }
          return 'expired_token';
        });

        final client = SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(
            inner: MockClient((_) async => http.Response('Unauthorized', 401)),
          ),
        );

        await expectLater(
          client.get(Uri.https('api.spotify.com', '/v1/me')),
          throwsA(
            isA<SpotifyAuthenticationException>()
                .having((e) => e.code, 'code', 'invalid_grant')
                .having((e) => e.message, 'message', 'Refresh token revoked'),
          ),
        );
      });

      test(
        'throws SpotifyAuthenticationException on empty access token',
        () async {
          final provider = _FakeTokenProvider(({required forceRefresh}) async {
            return '   ';
          });

          final client = SpotifyWebApiHttpClient(
            tokenProvider: provider,
            options: SpotifyWebApiClientOptions(
              inner: MockClient((_) async => http.Response('{}', 200)),
            ),
          );

          await expectLater(
            client.get(Uri.https('api.spotify.com', '/v1/me')),
            throwsA(
              isA<SpotifyAuthenticationException>().having(
                (e) => e.code,
                'code',
                'authenticationError',
              ),
            ),
          );
        },
      );

      test(
        'performs single-flight refresh with real SpotifyAuthClient',
        () async {
          final nowSeconds =
              DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
          final store = InMemorySpotifyTokenStore()
            ..save(
              SpotifyToken(
                clientId: 'client_123',
                accessToken: 'stale_token',
                refreshToken: 'refresh_123',
                expiry: nowSeconds + 3600,
              ),
            );

          var tokenRefreshCalls = 0;
          final authHttpClient = MockClient((request) async {
            tokenRefreshCalls++;
            await Future<void>.delayed(const Duration(milliseconds: 10));
            return http.Response(
              jsonEncode(<String, dynamic>{
                'access_token': 'refreshed_token',
                'token_type': 'Bearer',
                'expires_in': 3600,
                'refresh_token': 'refresh_456',
              }),
              200,
            );
          });

          final authClient = SpotifyAuthClient(
            tokenStore: store,
            httpClient: authHttpClient,
          );

          final apiHttpClient = MockClient((request) async {
            if (request.headers['Authorization'] == 'Bearer stale_token') {
              return http.Response(
                '{"error":{"status":401,"message":"The access token expired"}}',
                401,
              );
            }
            return http.Response(
              jsonEncode(<String, String>{'path': request.url.path}),
              200,
            );
          });

          final client = SpotifyWebApiHttpClient(
            tokenProvider: authClient,
            options: SpotifyWebApiClientOptions(inner: apiHttpClient),
          );

          final responses = await Future.wait<http.Response>(
            <Future<http.Response>>[
              client.get(Uri.https('api.spotify.com', '/v1/me')),
              client.get(Uri.https('api.spotify.com', '/v1/me/player/devices')),
            ],
          );

          expect(responses[0].statusCode, 200);
          expect(responses[1].statusCode, 200);
          expect(tokenRefreshCalls, 1);
        },
      );

      test('coalesces concurrent 401 refreshes client-side even for custom '
          'providers without internal locks', () async {
        var currentToken = 'stale_token';
        var refreshCalls = 0;
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          if (forceRefresh) {
            refreshCalls++;
            await Future<void>.delayed(const Duration(milliseconds: 15));
            currentToken = 'fresh_token';
          }
          return currentToken;
        });

        final client = SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(
            inner: MockClient((request) async {
              if (request.headers['Authorization'] == 'Bearer stale_token') {
                return http.Response(
                  '{"error":{"status":401,"message":"Token expired"}}',
                  401,
                );
              }
              return http.Response('{"ok":true}', 200);
            }),
          ),
        );

        final responses = await Future.wait<http.Response>(
          <Future<http.Response>>[
            client.get(Uri.https('api.spotify.com', '/v1/me')),
            client.get(Uri.https('api.spotify.com', '/v1/me/player')),
            client.get(Uri.https('api.spotify.com', '/v1/me/tracks')),
          ],
        );

        expect(responses.every((r) => r.statusCode == 200), isTrue);
        expect(refreshCalls, 1);
      });

      test('reuses newly refreshed token for staggered 401s without a second '
          'refresh', () async {
        var currentToken = 'stale_token';
        var refreshCalls = 0;
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          if (forceRefresh) {
            refreshCalls++;
            currentToken = 'fresh_token';
          }
          return currentToken;
        });

        final slow401Gate = Completer<void>();
        final fastRefreshedGate = Completer<void>();

        final client = SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(
            inner: MockClient((request) async {
              final auth = request.headers['Authorization'];
              if (request.url.path == '/v1/slow' &&
                  auth == 'Bearer stale_token') {
                // Hold Request B's 401 until Request A has already refreshed
                // and succeeded with fresh_token.
                await slow401Gate.future;
                return http.Response(
                  '{"error":{"status":401,"message":"Token expired"}}',
                  401,
                );
              }
              if (auth == 'Bearer stale_token') {
                return http.Response(
                  '{"error":{"status":401,"message":"Token expired"}}',
                  401,
                );
              }
              if (request.url.path == '/v1/fast' &&
                  !fastRefreshedGate.isCompleted) {
                fastRefreshedGate.complete();
              }
              return http.Response('{"ok":true}', 200);
            }),
          ),
        );

        final slowFuture = client.get(Uri.https('api.spotify.com', '/v1/slow'));
        final fastFuture = client.get(Uri.https('api.spotify.com', '/v1/fast'));

        await fastRefreshedGate.future;
        slow401Gate.complete();

        final responses = await Future.wait<http.Response>(
          <Future<http.Response>>[fastFuture, slowFuture],
        );

        expect(responses[0].statusCode, 200);
        expect(responses[1].statusCode, 200);
        expect(refreshCalls, 1);
      });

      test(
        'throws SpotifyAuthenticationException immediately without duplicate '
        'request when forceRefresh returns the same rejected token',
        () async {
          final provider = _FakeTokenProvider(({required forceRefresh}) async {
            return 'static_external_token';
          });

          var attempts = 0;
          final client = SpotifyWebApiHttpClient(
            tokenProvider: provider,
            options: SpotifyWebApiClientOptions(
              throwOnError: false,
              inner: MockClient((_) async {
                attempts++;
                return http.Response(
                  '{"error":{"status":401,'
                  '"message":"The access token expired"}}',
                  401,
                );
              }),
            ),
          );

          await expectLater(
            client.get(Uri.https('api.spotify.com', '/v1/me')),
            throwsA(
              isA<SpotifyAuthenticationException>().having(
                (e) => e.message,
                'message',
                'The access token expired',
              ),
            ),
          );

          expect(attempts, 1);
          expect(provider.forceRefreshCalls, const <bool>[false, true]);
        },
      );

      test('coalesces concurrent 401 refreshes when forceRefresh returns the '
          'same rejected token', () async {
        var refreshCalls = 0;
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          if (forceRefresh) {
            refreshCalls++;
            await Future<void>.delayed(const Duration(milliseconds: 15));
          }
          return 'static_external_token';
        });

        var attempts = 0;
        final client = SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(
            inner: MockClient((_) async {
              attempts++;
              return http.Response(
                '{"error":{"status":401,"message":"The access token expired"}}',
                401,
              );
            }),
          ),
        );

        final results = await Future.wait<Object>(<Future<Object>>[
          for (final path in const <String>[
            '/v1/me',
            '/v1/me/player',
            '/v1/me/tracks',
          ])
            client
                .get(Uri.https('api.spotify.com', path))
                .then<Object>((r) => r)
                .catchError((Object error) => error),
        ]);

        for (final result in results) {
          expect(result, isA<SpotifyAuthenticationException>());
        }
        expect(attempts, 3);
        expect(refreshCalls, 1);
      });
    });

    group('HTTP 429 rate limit & quota handling', () {
      test('respects Retry-After and succeeds after short-term 429', () async {
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          return 'tok';
        });
        final delays = <Duration>[];
        var attempts = 0;

        final client = SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(
            inner: MockClient((request) async {
              attempts++;
              if (attempts <= 2) {
                return http.Response(
                  '{"error":{"status":429,"message":"Rate limited"}}',
                  429,
                  headers: <String, String>{'Retry-After': '$attempts'},
                );
              }
              return http.Response('{"ok":true}', 200);
            }),
            delay: (duration) async {
              delays.add(duration);
            },
          ),
        );

        final response = await client.get(
          Uri.https('api.spotify.com', '/v1/me/tracks'),
        );

        expect(response.statusCode, 200);
        expect(attempts, 3);
        expect(delays, const <Duration>[
          Duration(seconds: 1),
          Duration(seconds: 2),
        ]);
      });

      test(
        'uses defaultRateLimitDelay when Retry-After header is absent',
        () async {
          final provider = _FakeTokenProvider(({required forceRefresh}) async {
            return 'tok';
          });
          final delays = <Duration>[];
          var attempts = 0;

          final client = SpotifyWebApiHttpClient(
            tokenProvider: provider,
            options: SpotifyWebApiClientOptions(
              defaultRateLimitDelay: const Duration(milliseconds: 250),
              inner: MockClient((_) async {
                attempts++;
                if (attempts == 1) {
                  return http.Response('Too Many Requests', 429);
                }
                return http.Response('{"ok":true}', 200);
              }),
              delay: (duration) async {
                delays.add(duration);
              },
            ),
          );

          final response = await client.get(
            Uri.https('api.spotify.com', '/v1/me'),
          );
          expect(response.statusCode, 200);
          expect(delays, const <Duration>[Duration(milliseconds: 250)]);
        },
      );

      test(
        'throws SpotifyRateLimitException when maxRateLimitRetries exceeded',
        () async {
          final provider = _FakeTokenProvider(({required forceRefresh}) async {
            return 'tok';
          });
          final delays = <Duration>[];
          var attempts = 0;

          final client = SpotifyWebApiHttpClient(
            tokenProvider: provider,
            options: SpotifyWebApiClientOptions(
              maxRateLimitRetries: 2,
              inner: MockClient((_) async {
                attempts++;
                return http.Response(
                  '{"error":{"status":429,"message":"Slow down"}}',
                  429,
                  headers: const <String, String>{'retry-after': '1'},
                );
              }),
              delay: (duration) async {
                delays.add(duration);
              },
            ),
          );

          await expectLater(
            client.get(Uri.https('api.spotify.com', '/v1/me')),
            throwsA(
              isA<SpotifyRateLimitException>()
                  .having((e) => e.message, 'message', 'Slow down')
                  .having(
                    (e) => e.retryAfter,
                    'retryAfter',
                    const Duration(seconds: 1),
                  ),
            ),
          );

          expect(attempts, 3);
          expect(delays, const <Duration>[
            Duration(seconds: 1),
            Duration(seconds: 1),
          ]);
        },
      );

      test('throws SpotifyRateLimitException immediately without waiting when '
          'Retry-After exceeds maxRetryWait', () async {
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          return 'tok';
        });
        final delays = <Duration>[];

        final client = SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(
            maxRetryWait: const Duration(seconds: 5),
            inner: MockClient(
              (_) async => http.Response(
                '{"error":{"status":429,"message":"Too many requests"}}',
                429,
                headers: const <String, String>{'Retry-After': '60'},
              ),
            ),
            delay: (duration) async {
              delays.add(duration);
            },
          ),
        );

        await expectLater(
          client.get(Uri.https('api.spotify.com', '/v1/me')),
          throwsA(
            isA<SpotifyRateLimitException>().having(
              (e) => e.retryAfter,
              'retryAfter',
              const Duration(seconds: 60),
            ),
          ),
        );

        expect(delays, isEmpty);
      });

      test('throws SpotifyQuotaExceededException immediately on QUOTA_EXCEEDED '
          'without waiting or retrying', () async {
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          return 'tok';
        });
        final delays = <Duration>[];
        var attempts = 0;

        final client = SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(
            inner: MockClient((_) async {
              attempts++;
              return http.Response(
                jsonEncode(const <String, dynamic>{
                  'error': <String, dynamic>{
                    'status': 429,
                    'message': 'Rolling quota exhausted',
                    'reason': 'QUOTA_EXCEEDED',
                  },
                }),
                429,
                headers: const <String, String>{'Retry-After': '1'},
              );
            }),
            delay: (duration) async {
              delays.add(duration);
            },
          ),
        );

        await expectLater(
          client.get(Uri.https('api.spotify.com', '/v1/me')),
          throwsA(
            isA<SpotifyQuotaExceededException>()
                .having((e) => e.code, 'code', 'QUOTA_EXCEEDED')
                .having(
                  (e) => e.retryAfter,
                  'retryAfter',
                  const Duration(seconds: 1),
                ),
          ),
        );

        expect(attempts, 1);
        expect(delays, isEmpty);
      });

      test('handles 429 retry followed by 401 refresh retry cleanly', () async {
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          return forceRefresh ? 'refreshed_tok' : 'initial_tok';
        });
        final delays = <Duration>[];
        var attempts = 0;

        final client = SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(
            inner: MockClient((request) async {
              attempts++;
              if (attempts == 1) {
                return http.Response(
                  '{"error":{"status":429,"message":"Burst limit"}}',
                  429,
                  headers: const <String, String>{'Retry-After': '2'},
                );
              }
              if (attempts == 2) {
                return http.Response(
                  '{"error":{"status":401,"message":"Expired during wait"}}',
                  401,
                );
              }
              expect(request.headers['Authorization'], 'Bearer refreshed_tok');
              return http.Response('{"recovered":true}', 200);
            }),
            delay: (duration) async {
              delays.add(duration);
            },
          ),
        );

        final response = await client.get(
          Uri.https('api.spotify.com', '/v1/me'),
        );
        expect(response.statusCode, 200);
        expect(attempts, 3);
        expect(delays, const <Duration>[Duration(seconds: 2)]);
        expect(provider.forceRefreshCalls, <bool>[false, true]);
      });
    });

    group('HTTP error mapping & ownership', () {
      test(
        'infers connection, playback, library, and general domains by default',
        () async {
          final provider = _FakeTokenProvider(({required forceRefresh}) async {
            return 'tok';
          });

          final client = SpotifyWebApiHttpClient(
            tokenProvider: provider,
            options: SpotifyWebApiClientOptions(
              inner: MockClient((request) async {
                return http.Response(
                  '{"error":{"status":404,"message":"Not found"}}',
                  404,
                );
              }),
            ),
          );

          await expectLater(
            client.get(Uri.https('api.spotify.com', '/v1/me/player')),
            throwsA(isA<SpotifyConnectionException>()),
          );
          await expectLater(
            client.get(Uri.https('api.spotify.com', '/v1/me/player/devices')),
            throwsA(isA<SpotifyConnectionException>()),
          );
          await expectLater(
            client.put(Uri.https('api.spotify.com', '/v1/me/player/volume')),
            throwsA(isA<SpotifyPlaybackException>()),
          );
          await expectLater(
            client.get(Uri.https('api.spotify.com', '/v1/me/player/queue')),
            throwsA(isA<SpotifyPlaybackException>()),
          );
          await expectLater(
            client.put(Uri.https('api.spotify.com', '/v1/me/library')),
            throwsA(isA<SpotifyLibraryException>()),
          );
          await expectLater(
            client.get(Uri.https('api.spotify.com', '/v1/me/library/contains')),
            throwsA(isA<SpotifyLibraryException>()),
          );
          await expectLater(
            client.get(Uri.https('api.spotify.com', '/v1/me')),
            throwsA(isA<SpotifyGeneralException>()),
          );
        },
      );

      test('respects defaultErrorDomain for unmatched paths while keeping '
          'path-based inference for player and library routes', () async {
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          return 'tok';
        });

        final client = SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(
            defaultErrorDomain: SpotifyErrorDomain.image,
            inner: MockClient(
              (_) async => http.Response(
                '{"error":{"status":404,"message":"Missing"}}',
                404,
              ),
            ),
          ),
        );

        await expectLater(
          client.get(Uri.https('api.spotify.com', '/v1/tracks/missing')),
          throwsA(isA<SpotifyImageException>()),
        );
        await expectLater(
          client.get(Uri.https('api.spotify.com', '/v1/me/player/devices')),
          throwsA(isA<SpotifyConnectionException>()),
        );
        await expectLater(
          client.get(Uri.https('api.spotify.com', '/v1/me/library/contains')),
          throwsA(isA<SpotifyLibraryException>()),
        );
      });

      test('reuses SpotifyException.fromHttpResponse for 403 and custom '
          'errorDomainResolver overrides', () async {
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          return 'tok';
        });

        final client = SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(
            errorDomainResolver: (uri) => uri.path.contains('/library')
                ? SpotifyErrorDomain.library
                : SpotifyErrorDomain.playback,
            inner: MockClient((request) async {
              if (request.url.path == '/v1/me/player/play') {
                return http.Response(
                  jsonEncode(const <String, dynamic>{
                    'error': <String, dynamic>{
                      'status': 403,
                      'message': 'Premium required',
                      'reason': 'PREMIUM_REQUIRED',
                    },
                  }),
                  403,
                );
              }
              if (request.url.path == '/v1/me/player/volume') {
                return http.Response(
                  jsonEncode(const <String, dynamic>{
                    'error': <String, dynamic>{
                      'status': 403,
                      'message': 'Cannot control volume',
                      'reason': 'VOLUME_CONTROL_DISALLOW',
                    },
                  }),
                  403,
                );
              }
              if (request.url.path == '/v1/me/library') {
                return http.Response(
                  '{"error":{"status":400,"message":"Invalid URI"}}',
                  400,
                );
              }
              return http.Response(
                '{"error":{"status":404,"message":"Device not found"}}',
                404,
              );
            }),
          ),
        );

        await expectLater(
          client.put(Uri.https('api.spotify.com', '/v1/me/player/play')),
          throwsA(isA<SpotifyPremiumRequiredException>()),
        );
        await expectLater(
          client.put(Uri.https('api.spotify.com', '/v1/me/player/volume')),
          throwsA(
            isA<SpotifyPlaybackException>().having(
              (e) => e.code,
              'code',
              'VOLUME_CONTROL_DISALLOW',
            ),
          ),
        );
        await expectLater(
          client.put(Uri.https('api.spotify.com', '/v1/me/library')),
          throwsA(isA<SpotifyLibraryException>()),
        );
        await expectLater(
          client.get(Uri.https('api.spotify.com', '/v1/me/player/devices')),
          throwsA(isA<SpotifyPlaybackException>()),
        );
      });

      test(
        'returns raw non-429 error response when throwOnError is false',
        () async {
          final provider = _FakeTokenProvider(({required forceRefresh}) async {
            return 'tok';
          });

          final client = SpotifyWebApiHttpClient(
            tokenProvider: provider,
            options: SpotifyWebApiClientOptions(
              throwOnError: false,
              inner: MockClient((_) async => http.Response('Not found', 404)),
            ),
          );

          final response = await client.get(
            Uri.https('api.spotify.com', '/v1/tracks/missing'),
          );
          expect(response.statusCode, 404);
          expect(response.body, 'Not found');
        },
      );

      test('does not close injected inner client on close()', () {
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          return 'tok';
        });
        final tracking = _TrackingClient(
          MockClient((_) async => http.Response('{}', 200)),
        );

        SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(inner: tracking),
        ).close();

        expect(tracking.closed, isFalse);
      });

      test('closes internally created client cleanly on close()', () {
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          return 'tok';
        });

        final client = SpotifyWebApiHttpClient(tokenProvider: provider);
        expect(client.close, returnsNormally);
      });
    });

    group('AbortableRequest cancellation', () {
      test('preserves AbortableRequest and abortTrigger on initial send, 401 '
          'refresh retry, and 429 backoff retry', () async {
        final abortCompleter = Completer<void>();
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          return forceRefresh ? 'fresh_tok' : 'stale_tok';
        });

        final seenRequests = <http.BaseRequest>[];
        final delays = <Duration>[];
        var attempts = 0;

        final inner = MockClient.streaming((request, bodyStream) async {
          seenRequests.add(request);
          await bodyStream.drain<void>();
          attempts++;
          if (attempts == 1) {
            return http.StreamedResponse(
              http.ByteStream.fromBytes(
                utf8.encode('{"error":{"status":401,"message":"Expired"}}'),
              ),
              401,
            );
          }
          if (attempts == 2) {
            return http.StreamedResponse(
              http.ByteStream.fromBytes(
                utf8.encode('{"error":{"status":429,"message":"Limited"}}'),
              ),
              429,
              headers: const <String, String>{'Retry-After': '1'},
            );
          }
          return http.StreamedResponse(
            http.ByteStream.fromBytes(utf8.encode('{"ok":true}')),
            200,
          );
        });

        final client = SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(
            inner: inner,
            delay: (duration) async => delays.add(duration),
          ),
        );

        final request = http.AbortableRequest(
          'GET',
          Uri.https('api.spotify.com', '/v1/me'),
          abortTrigger: abortCompleter.future,
        );
        final response = await client.send(request);
        expect(response.statusCode, 200);
        await response.stream.drain<void>();

        expect(seenRequests, hasLength(3));
        for (final seen in seenRequests) {
          expect(seen, isA<http.AbortableRequest>());
          expect(
            (seen as http.AbortableRequest).abortTrigger,
            same(abortCompleter.future),
          );
        }
        expect(delays, const <Duration>[Duration(seconds: 1)]);
      });

      test(
        'throws RequestAbortedException without calling tokenProvider or inner '
        'when abortTrigger is already completed',
        () async {
          final abortCompleter = Completer<void>()..complete();
          final provider = _FakeTokenProvider(({required forceRefresh}) async {
            return 'tok';
          });
          var innerCalls = 0;

          final client = SpotifyWebApiHttpClient(
            tokenProvider: provider,
            options: SpotifyWebApiClientOptions(
              inner: MockClient((_) async {
                innerCalls++;
                return http.Response('{}', 200);
              }),
            ),
          );

          final uri = Uri.https('api.spotify.com', '/v1/me');
          await expectLater(
            client.send(
              http.AbortableRequest(
                'GET',
                uri,
                abortTrigger: abortCompleter.future,
              ),
            ),
            throwsA(
              isA<http.RequestAbortedException>().having(
                (e) => e.uri,
                'uri',
                uri,
              ),
            ),
          );

          expect(provider.forceRefreshCalls, isEmpty);
          expect(innerCalls, 0);
        },
      );

      test(
        'aborts immediately during 429 backoff without waiting or retrying',
        () async {
          final abortCompleter = Completer<void>();
          final backoffStarted = Completer<void>();
          final neverEndingBackoff = Completer<void>();
          final provider = _FakeTokenProvider(({required forceRefresh}) async {
            return 'tok';
          });

          var attempts = 0;
          final client = SpotifyWebApiHttpClient(
            tokenProvider: provider,
            options: SpotifyWebApiClientOptions(
              inner: MockClient((_) async {
                attempts++;
                return http.Response(
                  '{"error":{"status":429,"message":"Rate limited"}}',
                  429,
                  headers: const <String, String>{'Retry-After': '10'},
                );
              }),
              delay: (_) {
                backoffStarted.complete();
                return neverEndingBackoff.future;
              },
            ),
          );

          final uri = Uri.https('api.spotify.com', '/v1/me/player/devices');
          final sendFuture = client.send(
            http.AbortableRequest(
              'GET',
              uri,
              abortTrigger: abortCompleter.future,
            ),
          );

          await backoffStarted.future;
          abortCompleter.complete();

          await expectLater(
            sendFuture,
            throwsA(
              isA<http.RequestAbortedException>().having(
                (e) => e.uri,
                'uri',
                uri,
              ),
            ),
          );
          expect(attempts, 1);
        },
      );

      test(
        'aborts immediately during 401 refresh without cancelling a concurrent '
        'coalesced request',
        () async {
          final abortCompleter = Completer<void>();
          final refreshStarted = Completer<void>();
          final releaseRefresh = Completer<String>();
          var refreshCalls = 0;

          final provider = _FakeTokenProvider(({required forceRefresh}) {
            if (forceRefresh) {
              refreshCalls++;
              refreshStarted.complete();
              return releaseRefresh.future;
            }
            return Future<String>.syncValue('stale_tok');
          });

          var attemptsForAborted = 0;
          final client = SpotifyWebApiHttpClient(
            tokenProvider: provider,
            options: SpotifyWebApiClientOptions(
              inner: MockClient((request) async {
                if (request.url.path == '/v1/aborted') {
                  attemptsForAborted++;
                }
                if (request.headers['Authorization'] == 'Bearer stale_tok') {
                  return http.Response(
                    '{"error":{"status":401,"message":"Expired"}}',
                    401,
                  );
                }
                return http.Response('{"ok":true}', 200);
              }),
            ),
          );

          final abortedUri = Uri.https('api.spotify.com', '/v1/aborted');
          final abortedFuture = client.send(
            http.AbortableRequest(
              'GET',
              abortedUri,
              abortTrigger: abortCompleter.future,
            ),
          );
          final siblingFuture = client.get(
            Uri.https('api.spotify.com', '/v1/sibling'),
          );

          await refreshStarted.future;
          abortCompleter.complete();

          await expectLater(
            abortedFuture,
            throwsA(
              isA<http.RequestAbortedException>().having(
                (e) => e.uri,
                'uri',
                abortedUri,
              ),
            ),
          );

          releaseRefresh.complete('fresh_tok');
          final siblingResponse = await siblingFuture;
          expect(siblingResponse.statusCode, 200);
          expect(refreshCalls, 1);
          expect(attemptsForAborted, 1);
        },
      );

      test('forwards abortTrigger from generated PlayerApi calls', () async {
        final abortCompleter = Completer<void>();
        final provider = _FakeTokenProvider(({required forceRefresh}) async {
          return 'tok';
        });

        http.BaseRequest? seenRequest;
        final inner = MockClient.streaming((request, bodyStream) async {
          seenRequest = request;
          await bodyStream.drain<void>();
          return http.StreamedResponse(
            http.ByteStream.fromBytes(utf8.encode('{"devices":[]}')),
            200,
          );
        });

        final client = SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(inner: inner),
        );
        final player = PlayerApi(client);

        final response = await player.getAUsersAvailableDevices(
          abortTrigger: abortCompleter.future,
        );
        expect(response?.devices, isEmpty);
        expect(seenRequest, isA<http.AbortableRequest>());
        expect(
          (seenRequest! as http.AbortableRequest).abortTrigger,
          same(abortCompleter.future),
        );
      });

      test('throws SpotifyAuthenticationException on empty refreshed token and '
          'propagates async errors on AbortableRequest', () async {
        final abortCompleter = Completer<void>();
        final provider = _FakeTokenProvider(
          ({required forceRefresh}) async => forceRefresh ? '   ' : 'stale_tok',
        );

        final client = SpotifyWebApiHttpClient(
          tokenProvider: provider,
          options: SpotifyWebApiClientOptions(
            inner: MockClient((_) async => http.Response('Unauthorized', 401)),
          ),
        );

        await expectLater(
          client.send(
            http.AbortableRequest(
              'GET',
              Uri.https('api.spotify.com', '/v1/me'),
              abortTrigger: abortCompleter.future,
            ),
          ),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'token_refresh_failed',
            ),
          ),
        );
      });

      test('treats an abortTrigger that completes with an error as an abort '
          'during pending token fetch', () async {
        final abortCompleter = Completer<void>();
        final tokenCompleter = Completer<String>();
        final client = SpotifyWebApiHttpClient(
          tokenProvider: _FakeTokenProvider(
            ({required forceRefresh}) => tokenCompleter.future,
          ),
          options: SpotifyWebApiClientOptions(
            inner: MockClient((_) async => http.Response('{}', 200)),
          ),
        );

        final sendFuture = client.send(
          http.AbortableRequest(
            'GET',
            Uri.https('api.spotify.com', '/v1/me'),
            abortTrigger: abortCompleter.future,
          ),
        );
        abortCompleter.completeError(StateError('aborted with error'));

        await expectLater(
          sendFuture,
          throwsA(isA<http.RequestAbortedException>()),
        );
      });

      test(
        'aborts cleanly when abortTrigger completes while draining 401 or 429 '
        'response bodies',
        () async {
          for (final statusCode in const <int>[401, 429]) {
            final abortCompleter = Completer<void>();
            var innerAttempts = 0;
            final client = SpotifyWebApiHttpClient(
              tokenProvider: _FakeTokenProvider(
                ({required forceRefresh}) async => 'tok',
              ),
              options: SpotifyWebApiClientOptions(
                inner: MockClient.streaming((request, bodyStream) async {
                  innerAttempts++;
                  await bodyStream.drain<void>();
                  final controller = StreamController<List<int>>();
                  // Complete abortTrigger while the response body streams in.
                  scheduleMicrotask(() {
                    abortCompleter.complete();
                    controller.add(
                      utf8.encode('{"error":{"status":$statusCode}}'),
                    );
                    unawaited(controller.close());
                  });
                  return http.StreamedResponse(controller.stream, statusCode);
                }),
              ),
            );

            await expectLater(
              client.send(
                http.AbortableRequest(
                  'GET',
                  Uri.https('api.spotify.com', '/v1/me'),
                  abortTrigger: abortCompleter.future,
                ),
              ),
              throwsA(isA<http.RequestAbortedException>()),
            );
            expect(innerAttempts, 1);
          }
        },
      );

      test('aborts before sending when abortTrigger fires right after token '
          'fetch completes', () async {
        final abortCompleter = Completer<void>();
        var innerAttempts = 0;
        final client = SpotifyWebApiHttpClient(
          tokenProvider: _FakeTokenProvider(({required forceRefresh}) async {
            abortCompleter.complete();
            await Future<void>.delayed(Duration.zero);
            return 'tok';
          }),
          options: SpotifyWebApiClientOptions(
            inner: MockClient((_) async {
              innerAttempts++;
              return http.Response('{}', 200);
            }),
          ),
        );

        await expectLater(
          client.send(
            http.AbortableRequest(
              'GET',
              Uri.https('api.spotify.com', '/v1/me'),
              abortTrigger: abortCompleter.future,
            ),
          ),
          throwsA(isA<http.RequestAbortedException>()),
        );
        expect(innerAttempts, 0);
      });
    });
  });
}
