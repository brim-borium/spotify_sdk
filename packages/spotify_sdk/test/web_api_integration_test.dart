import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
// Intentionally import both packages without prefixes or `hide` clauses to
// verify there are zero symbol collisions when combining `spotify_sdk` and
// `spotify_sdk_web_api` in an app.
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart'
    show SpotifyConnectApiClient;
import 'package:spotify_sdk_web_api/business.dart' as business;
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

class _AutoApproveOAuthAdapter implements SpotifyOAuthAdapter {
  int authorizeCalls = 0;

  @override
  Future<SpotifyAuthorizationResult> authorize(
    SpotifyAuthorizationRequest request,
  ) async {
    authorizeCalls++;
    return SpotifyAuthorizationResult.code(
      authorizationCode: 'pkce_code_123',
      effectiveRedirectUri: request.redirectUri,
      state: request.state,
    );
  }
}

class _SingleAuthSpotifySdkPlatform extends SpotifySdkPlatform
    with MockPlatformInterfaceMixin {
  new({
    required this._authClient,
    required this._oauthAdapter,
    required http.Client apiHttpClient,
    required Future<void> Function(Duration duration) retryDelay,
  }) {
    _connectApiClient = SpotifyConnectApiClient(
      tokenProvider: _authClient,
      httpClient: apiHttpClient,
      retryDelay: retryDelay,
    );
  }

  final SpotifyAuthClient _authClient;
  final SpotifyOAuthAdapter _oauthAdapter;
  late final SpotifyConnectApiClient _connectApiClient;

  @override
  Future<SpotifyToken> authorize({
    required String clientId,
    required String redirectUrl,
    String? scope,
    bool showDialog = false,
    bool prefersEphemeralSession = false,
  }) => _authClient.authorize(
    clientId: clientId,
    redirectUrl: redirectUrl,
    scopes: scope ?? SpotifyAuthClient.defaultScopes,
    showDialog: showDialog,
    prefersEphemeralSession: prefersEphemeralSession,
    adapter: _oauthAdapter,
  );

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) =>
      _authClient.getValidAccessToken(forceRefresh: forceRefresh);

  @override
  Future<void> clearAuth() => _authClient.clearToken();

  @override
  Future<List<SpotifyDevice>> getAvailableDevices() =>
      _connectApiClient.getAvailableDevices();

  @override
  Future<void> transferPlayback(String deviceId, {bool play = false}) =>
      _connectApiClient.transferPlayback(deviceId, play: play);

  @override
  Future<double?> getVolume() => _connectApiClient.getVolume();

  @override
  Future<void> setVolume(double volume, {String? deviceId}) =>
      _connectApiClient.setVolume(volume, deviceId: deviceId);

  @override
  Future<PlaybackQueue> getQueue() => _connectApiClient.getQueue();

  void close() {
    _connectApiClient.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Unified spotify_sdk + spotify_sdk_web_api DX', () {
    test(
      'single SpotifySdk.authorize() powers SpotifyPersonalWebApi and Connect '
      'with single-flight 401 refresh and zero duplicate OAuth prompts',
      () async {
        final oauthAdapter = _AutoApproveOAuthAdapter();
        var tokenEndpointExchanges = 0;
        var tokenEndpointRefreshes = 0;

        final authHttpClient = MockClient((request) async {
          expect(request.url.host, 'accounts.spotify.com');
          final form = request.bodyFields;
          if (form['grant_type'] == 'authorization_code') {
            tokenEndpointExchanges++;
            return http.Response(
              jsonEncode(<String, dynamic>{
                'access_token': 'initial_access_token',
                'token_type': 'Bearer',
                'expires_in': 3600,
                'refresh_token': 'refresh_token_1',
                'scope': SpotifyAuthClient.defaultScopes,
              }),
              200,
            );
          }
          if (form['grant_type'] == 'refresh_token') {
            tokenEndpointRefreshes++;
            await Future<void>.delayed(const Duration(milliseconds: 10));
            return http.Response(
              jsonEncode(<String, dynamic>{
                'access_token': 'refreshed_access_token',
                'token_type': 'Bearer',
                'expires_in': 3600,
                'refresh_token': 'refresh_token_2',
              }),
              200,
            );
          }
          return http.Response('unexpected grant', 400);
        });

        final authClient = SpotifyAuthClient(
          tokenStore: InMemorySpotifyTokenStore(),
          httpClient: authHttpClient,
        );
        addTearDown(authClient.close);

        final retryDelays = <Duration>[];
        var devicesCalls = 0;
        final apiMockClient = MockClient((request) async {
          final authHeader = request.headers['Authorization'];
          if (authHeader == 'Bearer initial_access_token') {
            return http.Response(
              '{"error":{"status":401,"message":"The access token expired"}}',
              401,
            );
          }
          expect(authHeader, 'Bearer refreshed_access_token');

          if (request.url.path == '/v1/me/player/devices') {
            devicesCalls++;
            if (devicesCalls == 1) {
              return http.Response(
                '{"error":{"status":429,"message":"Rate limited"}}',
                429,
                headers: const <String, String>{'Retry-After': '2'},
              );
            }
            return http.Response(
              jsonEncode(<String, dynamic>{
                'devices': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 'speaker_1',
                    'is_active': true,
                    'is_private_session': false,
                    'is_restricted': false,
                    'name': 'Studio Speaker',
                    'type': 'Speaker',
                    'volume_percent': 70,
                    'supports_volume': true,
                  },
                ],
              }),
              200,
            );
          }
          if (request.url.path == '/v1/me/library/contains') {
            return http.Response('[true]', 200);
          }
          if (request.url.path == '/v1/me/player' ||
              request.url.path == '/v1/me/player/volume') {
            return http.Response('', 204);
          }
          if (request.url.path == '/v1/me/player/queue') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'currently_playing': null,
                'queue': <dynamic>[],
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        });

        final platform = _SingleAuthSpotifySdkPlatform(
          authClient: authClient,
          oauthAdapter: oauthAdapter,
          apiHttpClient: apiMockClient,
          retryDelay: (d) async => retryDelays.add(d),
        );
        addTearDown(platform.close);
        SpotifySdkPlatform.instance = platform;

        // 1. Authenticate once via SpotifySdk.authorize().
        final token = await SpotifySdk.authorize(
          clientId: 'client_unified',
          redirectUrl: 'spotify-sdk://auth',
        );
        expect(token.accessToken, 'initial_access_token');
        expect(oauthAdapter.authorizeCalls, 1);
        expect(tokenEndpointExchanges, 1);

        // 2. Pass SpotifySdk.accessTokenProvider directly to
        // SpotifyPersonalWebApi with zero token-sync plumbing.
        final api = SpotifyPersonalWebApi(
          tokenProvider: SpotifySdk.accessTokenProvider,
          options: SpotifyWebApiClientOptions(
            inner: apiMockClient,
            delay: (d) async => retryDelays.add(d),
          ),
        );
        addTearDown(api.close);

        // 3. Fire concurrent Web API requests that both receive HTTP 401;
        // verify single-flight refresh runs once and 429 backs off cleanly.
        final results = await Future.wait<Object?>(<Future<Object?>>[
          api.player.getAUsersAvailableDevices(),
          api.library.checkLibraryContains(uris: 'spotify:track:123'),
        ]);
        final devicesResponse =
            results[0] as GetAUsersAvailableDevicesResponse200?;
        final savedFlags = results[1]! as List<bool>;

        expect(devicesResponse?.devices.single.id, 'speaker_1');
        expect(savedFlags, const <bool>[true]);
        expect(oauthAdapter.authorizeCalls, 1);
        expect(tokenEndpointRefreshes, 1);
        expect(retryDelays, const <Duration>[Duration(seconds: 2)]);

        // 4. Subsequent SpotifySdk Connect calls reuse the refreshed session
        // without re-authenticating or re-refreshing.
        final connectDevices = await SpotifySdk.getAvailableDevices();
        expect(connectDevices.single.name, 'Studio Speaker');
        await SpotifySdk.transferPlayback('speaker_1', play: true);
        expect(await SpotifySdk.getVolume(), closeTo(0.70, 0.001));
        await SpotifySdk.setVolume(0.5, deviceId: 'speaker_1');
        expect((await SpotifySdk.getQueue()).queue, isEmpty);
        expect(tokenEndpointRefreshes, 1);
      },
    );

    test('surfaces SpotifyQuotaExceededException immediately with actionable '
        'guidance and enforces Personal vs Business tier boundaries', () async {
      final delays = <Duration>[];
      final authClient = SpotifyAuthClient(
        tokenStore: InMemorySpotifyTokenStore()
          ..save(
            const SpotifyToken(
              clientId: 'client_tier',
              accessToken: 'valid_token',
              refreshToken: 'refresh_token',
              expiry: 4102444800,
            ),
          ),
      );
      addTearDown(authClient.close);

      final quotaMock = MockClient(
        (_) async => http.Response(
          jsonEncode(const <String, dynamic>{
            'error': <String, dynamic>{
              'status': 429,
              'message': 'Rolling quota exhausted',
              'reason': 'QUOTA_EXCEEDED',
            },
          }),
          429,
          headers: const <String, String>{'Retry-After': '120'},
        ),
      );

      final platform = _SingleAuthSpotifySdkPlatform(
        authClient: authClient,
        oauthAdapter: _AutoApproveOAuthAdapter(),
        apiHttpClient: quotaMock,
        retryDelay: (d) async => delays.add(d),
      );
      addTearDown(platform.close);
      SpotifySdkPlatform.instance = platform;

      final personalApi = SpotifyPersonalWebApi(
        tokenProvider: SpotifySdk.accessTokenProvider,
        options: SpotifyWebApiClientOptions(
          inner: quotaMock,
          delay: (d) async => delays.add(d),
        ),
      );
      addTearDown(personalApi.close);

      await expectLater(
        personalApi.player.getAUsersAvailableDevices(),
        throwsA(
          isA<SpotifyQuotaExceededException>()
              .having((e) => e.code, 'code', 'QUOTA_EXCEEDED')
              .having(
                (e) => e.retryAfter,
                'retryAfter',
                const Duration(seconds: 120),
              )
              .having((e) => e.message, 'message', 'Rolling quota exhausted')
              .having(
                (e) => e.guidance,
                'guidance',
                allOf(
                  contains('Wait 120s before retrying'),
                  contains('tight retry loops'),
                ),
              ),
        ),
      );
      expect(delays, isEmpty);

      // Business-only endpoints (e.g. markets/categories/genres) are only
      // accessible after explicitly importing `business.dart`.
      final businessApi = business.SpotifyBusinessWebApi(
        tokenProvider: SpotifySdk.accessTokenProvider,
        options: SpotifyWebApiClientOptions(
          inner: MockClient(
            (_) async => http.Response('{"markets":["US"]}', 200),
          ),
        ),
      );
      addTearDown(businessApi.close);

      expect(personalApi, isNot(isA<business.SpotifyBusinessWebApi>()));
      final markets = await businessApi.markets.getAvailableMarkets();
      expect(markets.markets, const <String>['US']);
    });
  });
}
