import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_desktop/spotify_sdk_desktop.dart';
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

class _RecordingLogger extends Logger {
  final List<String> errors = <String>[];
  final List<String> infos = <String>[];

  @override
  void e(String message) => errors.add(message);

  @override
  void i(String message) => infos.add(message);
}

class _FakeTimer implements Timer {
  new(this.duration, this.callback);

  final Duration duration;
  final void Function() callback;
  bool _active = true;

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;

  @override
  void cancel() {
    _active = false;
  }

  void fire() {
    if (!_active) {
      return;
    }
    _active = false;
    callback();
  }
}

class _FakeBrowserLauncher implements DesktopBrowserLauncher {
  new(this.onLaunch);

  final Future<void> Function(Uri uri) onLaunch;
  final List<Uri> launchedUris = <Uri>[];

  @override
  Future<void> launch(Uri uri) async {
    launchedUris.add(uri);
    await onLaunch(uri);
  }
}

class _FakeAvailabilityChecker implements DesktopSpotifyAvailabilityChecker {
  new();

  bool installed = false;

  @override
  Future<bool> isSpotifyAppInstalled() async => installed;
}

class _FakeOAuthAdapter implements SpotifyOAuthAdapter {
  new();

  int calls = 0;
  SpotifyAuthorizationRequest? lastRequest;

  @override
  Future<SpotifyCallbackAuthorizationResult> authorize(
    SpotifyAuthorizationRequest request,
  ) async {
    calls++;
    lastRequest = request;
    return SpotifyCallbackAuthorizationResult(
      callbackUri: request.redirectUri.replace(
        queryParameters: <String, String>{
          'code': 'desktop_pkce_code',
          'state': request.state,
        },
      ),
      effectiveRedirectUri: request.redirectUri,
    );
  }
}

Map<String, Object?> _samplePlaybackPayload({
  bool isPlaying = true,
  int progressMs = 30000,
  bool shuffle = false,
  String repeatState = 'off',
  String trackUri = 'spotify:track:1',
  String trackName = 'Strobe',
  String contextType = 'album',
  String contextUri = 'spotify:album:alb1',
  String albumName = 'For Lack of a Better Name',
}) => <String, Object?>{
  'is_playing': isPlaying,
  'progress_ms': progressMs,
  'shuffle_state': shuffle,
  'repeat_state': repeatState,
  'context': <String, Object?>{'type': contextType, 'uri': contextUri},
  'actions': <String, Object?>{
    'disallows': <String, Object?>{'seeking': false},
  },
  'item': <String, Object?>{
    'type': 'track',
    'uri': trackUri,
    'name': trackName,
    'duration_ms': 637000,
    'album': <String, Object?>{
      'name': albumName,
      'uri': contextUri,
      'images': <Object?>[
        <String, Object?>{'url': 'https://i.scdn.co/image/strobe'},
      ],
    },
    'artists': <Object?>[
      <String, Object?>{'name': 'deadmau5', 'uri': 'spotify:artist:dm5'},
    ],
  },
};

void main() {
  group('ConnectDesktopDriver', () {
    test('completes real 127.0.0.1 ephemeral loopback PKCE flow via '
        'LoopbackOAuthAdapter and DesktopBrowserLauncher', () async {
      final tokenRequests = <http.Request>[];
      final mockHttp = MockClient((request) async {
        tokenRequests.add(request);
        if (request.url.path == '/api/token') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'access_token': 'loopback_access_token',
              'refresh_token': 'loopback_refresh_token',
              'expires_in': 3600,
              'scope': ConnectDesktopDriver.defaultScopes,
              'token_type': 'Bearer',
            }),
            200,
            headers: const <String, String>{'content-type': 'application/json'},
          );
        }
        return http.Response('{}', 404);
      });

      final browserLauncher = _FakeBrowserLauncher((authUri) async {
        // Verify PKCE S256 parameters and dynamic ephemeral loopback port.
        final redirectUri = Uri.parse(authUri.queryParameters['redirect_uri']!);
        expect(redirectUri.host, '127.0.0.1');
        expect(redirectUri.port, greaterThan(0));
        expect(redirectUri.path, '/callback');
        expect(authUri.queryParameters['code_challenge_method'], 'S256');
        expect(authUri.queryParameters['show_dialog'], 'true');

        final state = authUri.queryParameters['state']!;
        final callbackClient = HttpClient();
        try {
          final req = await callbackClient.getUrl(
            redirectUri.replace(
              queryParameters: <String, String>{
                'code': 'real_loopback_code',
                'state': state,
              },
            ),
          );
          final res = await req.close();
          expect(res.statusCode, HttpStatus.ok);
          await res.drain<void>();
        } finally {
          callbackClient.close();
        }
      });

      final driver = ConnectDesktopDriver(
        browserLauncher: browserLauncher,
        httpClient: mockHttp,
      );
      addTearDown(driver.dispose);

      final userStatuses = <UserStatus>[];
      driver.userStatusStream.listen(userStatuses.add);

      final token = await driver.authorize(
        clientId: 'client_desktop',
        redirectUrl: 'http://127.0.0.1:8080/callback',
        showDialog: true,
      );
      await Future<void>.delayed(Duration.zero);

      expect(token.accessToken, 'loopback_access_token');
      expect(token.refreshToken, 'loopback_refresh_token');
      expect(browserLauncher.launchedUris, hasLength(1));
      expect(tokenRequests, hasLength(1));
      expect(tokenRequests.single.bodyFields['code'], 'real_loopback_code');
      expect(
        tokenRequests.single.bodyFields['grant_type'],
        'authorization_code',
      );
      expect(await driver.getValidAccessToken(), 'loopback_access_token');
      expect(userStatuses.single.isLoggedIn(), isTrue);
    });

    test('rejects http://localhost redirect URI', () async {
      final driver = ConnectDesktopDriver(
        browserLauncher: _FakeBrowserLauncher((_) async {}),
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );
      addTearDown(driver.dispose);

      await expectLater(
        driver.authorize(
          clientId: 'client_desktop',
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
    });

    test('supports configureAuth, getSwapToken (PKCE & swap URL), and '
        'disconnect() vs clearAuth() mobile parity', () async {
      final store = InMemorySpotifyTokenStore();
      final oauthAdapter = _FakeOAuthAdapter();
      final swapHits = <Uri>[];
      final timers = <_FakeTimer>[];

      final mockHttp = MockClient((request) async {
        if (request.url.path == '/api/token') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'access_token': 'pkce_token_1',
              'refresh_token': 'pkce_refresh_1',
              'expires_in': 3600,
            }),
            200,
          );
        }
        if (request.url.toString() == 'https://swap.example.com/token') {
          swapHits.add(request.url);
          return http.Response(
            jsonEncode(<String, Object?>{
              'access_token': 'swap_token_1',
              'refresh_token': 'swap_refresh_1',
              'expires_in': 3600,
            }),
            200,
          );
        }
        if (request.url.path == '/v1/me') {
          return http.Response(
            jsonEncode(<String, Object?>{'id': 'user1', 'product': 'premium'}),
            200,
          );
        }
        if (request.url.path == '/v1/me/player') {
          return http.Response(jsonEncode(_samplePlaybackPayload()), 200);
        }
        return http.Response('{}', 204);
      });

      final driver = ConnectDesktopDriver(
        oauthAdapter: oauthAdapter,
        httpClient: mockHttp,
        timerFactory: (d, cb) {
          final t = _FakeTimer(d, cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(driver.dispose);

      driver.configureAuth(tokenStore: store);

      final statuses = <ConnectionStatus>[];
      final userStatuses = <UserStatus>[];
      driver.connectionStatusStream.listen(statuses.add);
      driver.userStatusStream.listen(userStatuses.add);
      final playerSub = driver.playerStateStream.listen((_) {});
      addTearDown(playerSub.cancel);

      // Authorize & connect
      final token = await driver.authorize(
        clientId: 'client_1',
        redirectUrl: 'http://127.0.0.1:8080/callback',
      );
      expect(token.accessToken, 'pkce_token_1');
      expect(store.load()?.accessToken, 'pkce_token_1');

      // Connect reuses stored PKCE session without re-running OAuth.
      final connected = await driver.connectToSpotifyRemote(
        clientId: 'client_1',
        redirectUrl: 'http://127.0.0.1:8080/callback',
      );
      expect(connected, isTrue);
      expect(oauthAdapter.calls, 1);
      expect(timers.last.isActive, isTrue);

      // disconnect() stops polling & emits disconnected WITHOUT wiping tokens.
      expect(await driver.disconnect(), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(timers.last.isActive, isFalse);
      expect(statuses.last.state, SpotifyConnectionState.disconnected);
      expect(await driver.getValidAccessToken(), 'pkce_token_1');
      expect(store.load()?.accessToken, 'pkce_token_1');

      // getSwapToken with explicit tokenSwapUrl hits the swap backend.
      final swapped = await driver.getSwapToken(
        clientId: 'client_1',
        redirectUrl: 'http://127.0.0.1:8080/callback',
        tokenSwapUrl: 'https://swap.example.com/token',
      );
      expect(swapped, 'swap_token_1');
      expect(swapHits, hasLength(1));

      // getSwapToken without tokenSwapUrl falls back to PKCE.
      final pkceSwapped = await driver.getSwapToken(
        clientId: 'client_1',
        redirectUrl: 'http://127.0.0.1:8080/callback',
      );
      expect(pkceSwapped, 'pkce_token_1');

      // clearAuth() clears cached & persisted tokens and emits logged-out.
      await driver.clearAuth();
      await Future<void>.delayed(Duration.zero);
      expect(store.load(), isNull);
      expect(userStatuses.last.isLoggedIn(), isFalse);
      await expectLater(
        driver.getValidAccessToken(),
        throwsA(isA<SpotifyAuthenticationException>()),
      );
    });

    test('delegates all playback, library, devices, volume, queue, artwork, '
        'availability, and unimplemented methods properly', () async {
      final requests = <http.Request>[];
      final artworkBytes = Uint8List.fromList(<int>[9, 8, 7]);
      var playbackState = _samplePlaybackPayload(progressMs: 10000);

      final mockHttp = MockClient((request) async {
        requests.add(request);
        final path = request.url.path;
        final method = request.method;

        if (request.url.host == 'i.scdn.co') {
          return http.Response.bytes(artworkBytes, 200);
        }
        if (path == '/v1/me') {
          return http.Response(
            jsonEncode(<String, Object?>{'id': 'u1', 'product': 'premium'}),
            200,
          );
        }
        if (method == 'GET' && path == '/v1/me/player') {
          return http.Response(jsonEncode(playbackState), 200);
        }
        if (method == 'GET' && path == '/v1/me/player/devices') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'devices': <Object?>[
                <String, Object?>{
                  'id': 'phone_1',
                  'is_active': false,
                  'name': 'iPhone',
                  'type': 'Smartphone',
                  'volume_percent': 40,
                  'supports_volume': true,
                },
                <String, Object?>{
                  'id': 'mac_1',
                  'is_active': true,
                  'name': 'My MacBook (studio-mac)',
                  'type': 'Computer',
                  'volume_percent': 75,
                  'supports_volume': true,
                },
              ],
            }),
            200,
          );
        }
        if (method == 'GET' && path == '/v1/me/player/queue') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'currently_playing': playbackState['item'],
              'queue': <Object?>[playbackState['item']],
            }),
            200,
          );
        }
        if (method == 'GET' && path == '/v1/me/library/contains') {
          return http.Response(jsonEncode(<bool>[true]), 200);
        }
        return http.Response('', 204);
      });

      final availability = _FakeAvailabilityChecker();
      final driver = ConnectDesktopDriver(
        oauthAdapter: _FakeOAuthAdapter(),
        availabilityChecker: availability,
        httpClient: mockHttp,
        localHostname: 'studio-mac',
      );
      addTearDown(driver.dispose);

      // Before connect & not locally installed -> false
      expect(await driver.isSpotifyInstalled(), isFalse);
      availability.installed = true;
      expect(await driver.isSpotifyInstalled(), isTrue);
      availability.installed = false;

      await driver.connectToSpotifyRemote(
        clientId: 'c1',
        redirectUrl: 'http://127.0.0.1:8080/callback',
        accessToken: 'ext_token',
      );

      // While connected -> true even when local app isn't installed
      expect(await driver.isSpotifyInstalled(), isTrue);
      expect(await driver.getCrossFadeState(), isNull);

      final state = await driver.getPlayerState();
      expect(state?.track?.name, 'Strobe');

      await driver.play(spotifyUri: 'spotify:track:t2');
      await driver.queue(spotifyUri: 'spotify:track:t3');
      await driver.pause();
      await driver.resume();
      await driver.skipNext();
      await driver.skipPrevious();
      await driver.skipToIndex(spotifyUri: 'spotify:album:a1', trackIndex: 2);
      await driver.seekTo(positionedMilliseconds: 25000);
      await driver.seekToRelativePosition(relativeMilliseconds: 5000);
      await driver.toggleShuffle();
      await driver.setShuffle(shuffle: false);
      await driver.toggleRepeat();
      playbackState = _samplePlaybackPayload(repeatState: 'context');
      await driver.getPlayerState();
      await driver.toggleRepeat();
      playbackState = _samplePlaybackPayload(repeatState: 'track');
      await driver.getPlayerState();
      await driver.toggleRepeat();
      await driver.setRepeatMode(repeatMode: SpotifyRepeatMode.context);

      // Switch to local device picks hostname-matching Computer device.
      await driver.switchToLocalDevice();
      final transferReq = requests.last;
      expect(transferReq.method, 'PUT');
      expect(transferReq.url.path, '/v1/me/player');
      expect(
        jsonDecode(transferReq.body) as Map<String, dynamic>,
        const <String, dynamic>{
          'device_ids': <String>['mac_1'],
          'play': false,
        },
      );

      // Connect devices, transfer, volume, queue
      final devices = await driver.getAvailableDevices();
      expect(devices, hasLength(2));
      await driver.transferPlayback('phone_1', play: true);
      expect(await driver.getVolume(), closeTo(0.75, 0.001));
      await driver.setVolume(0.5, deviceId: 'mac_1');
      final queue = await driver.getQueue();
      expect(queue.currentlyPlaying?.name, 'Strobe');
      expect(queue.queue, hasLength(1));

      // Unified /v1/me/library*
      await driver.addToLibrary(spotifyUri: 'spotify:track:1');
      await driver.removeFromLibrary(spotifyUri: 'spotify:track:1');
      final libState = await driver.getLibraryState(
        spotifyUri: 'spotify:track:1',
      );
      expect(libState?.isSaved, isTrue);
      expect(libState?.canSave, isTrue);

      await expectLater(
        driver.addToLibrary(spotifyUri: '   '),
        throwsA(isA<SpotifyLibraryException>()),
      );

      // Artwork bytes
      final img = await driver.getImage(
        imageUri: const ImageUri('spotify:image:strobe'),
      );
      expect(img, artworkBytes);

      // Unsupported mobile/web-only methods throw SpotifyUnimplementedException
      const sampleItem = ContentItem(
        id: 'c1',
        uri: 'spotify:playlist:1',
        imageUri: ImageUri(''),
        title: 'Mix',
        subtitle: '',
        playable: true,
        hasChildren: false,
      );
      await expectLater(
        driver.getRecommendedContentItems(),
        throwsA(isA<SpotifyUnimplementedException>()),
      );
      await expectLater(
        driver.getChildrenOfContentItem(sampleItem),
        throwsA(isA<SpotifyUnimplementedException>()),
      );
      await expectLater(
        driver.playContentItem(sampleItem),
        throwsA(isA<SpotifyUnimplementedException>()),
      );
      await expectLater(
        driver.setPodcastPlaybackSpeed(
          podcastPlaybackSpeed: PodcastPlaybackSpeed.playbackSpeed_150,
        ),
        throwsA(isA<SpotifyUnimplementedException>()),
      );
      await expectLater(
        driver.setName('Desktop'),
        throwsA(isA<SpotifyUnimplementedException>()),
      );

      // Verify specific REST payloads were emitted
      expect(
        requests.any(
          (r) =>
              r.method == 'PUT' &&
              r.url.path == '/v1/me/player/seek' &&
              r.url.queryParameters['position_ms'] == '15000',
        ),
        isTrue,
      );
      expect(
        requests.any(
          (r) =>
              r.method == 'PUT' &&
              r.url.path == '/v1/me/library' &&
              r.url.queryParameters['uris'] == 'spotify:track:1',
        ),
        isTrue,
      );
      expect(
        requests.any(
          (r) =>
              r.method == 'DELETE' &&
              r.url.path == '/v1/me/library' &&
              r.url.queryParameters['uris'] == 'spotify:track:1',
        ),
        isTrue,
      );
    });

    test('inherits automatic 401 refresh and 429 Retry-After backoff from '
        'spotify_sdk_web_api', () async {
      var pauseCalls = 0;
      var refreshCalls = 0;
      final recordedDelays = <Duration>[];

      final store = InMemorySpotifyTokenStore()
        ..save(
          const SpotifyToken(
            clientId: 'c1',
            accessToken: 'stale_token',
            refreshToken: 'valid_refresh',
            expiry: 4102444800,
          ),
        );

      final mockHttp = MockClient((request) async {
        if (request.url.path == '/api/token') {
          refreshCalls++;
          return http.Response(
            jsonEncode(<String, Object?>{
              'access_token': 'fresh_token',
              'refresh_token': 'valid_refresh',
              'expires_in': 3600,
            }),
            200,
          );
        }
        if (request.url.path == '/v1/me/player/pause') {
          pauseCalls++;
          if (pauseCalls == 1) {
            return http.Response('{"error":{"message":"expired"}}', 401);
          }
          if (pauseCalls == 2) {
            expect(request.headers['Authorization'], 'Bearer fresh_token');
            return http.Response(
              '{"error":{"message":"rate limited"}}',
              429,
              headers: const <String, String>{'retry-after': '2'},
            );
          }
          return http.Response('', 204);
        }
        return http.Response('', 204);
      });

      final driver = ConnectDesktopDriver(
        tokenStore: store,
        httpClient: mockHttp,
        retryDelay: (d) async => recordedDelays.add(d),
      );
      addTearDown(driver.dispose);

      await driver.pause();

      expect(refreshCalls, 1);
      expect(pauseCalls, 3);
      expect(recordedDelays, const <Duration>[Duration(seconds: 2)]);
    });

    test('drives all 5 eager broadcast streams with adaptive polling, '
        'QUOTA_EXCEEDED pause, capabilities, and ReconnectPolicy', () async {
      final timers = <_FakeTimer>[];
      final appLifecycle = StreamController<AppLifecycleState>.broadcast();
      addTearDown(appLifecycle.close);
      final logger = _RecordingLogger();

      var playerPollIndex = 0;
      final playerResponses = <http.Response>[
        // Initial connect probe: playing
        http.Response(
          jsonEncode(_samplePlaybackPayload(progressMs: 1000)),
          200,
        ),
        // Poll 1: paused (changed) -> 10s
        http.Response(
          jsonEncode(
            _samplePlaybackPayload(isPlaying: false, progressMs: 4000),
          ),
          200,
        ),
        // Poll 2: paused (unchanged -> deduplicated, backs off)
        http.Response(
          jsonEncode(
            _samplePlaybackPayload(isPlaying: false, progressMs: 4000),
          ),
          200,
        ),
        // Poll 3: 204 No Content (idle)
        http.Response('', 204),
        // Poll 4: 429 QUOTA_EXCEEDED -> pauses polling & emits error
        http.Response(
          jsonEncode(<String, Object?>{
            'error': <String, Object?>{
              'status': 429,
              'message': 'Quota exceeded',
              'reason': 'QUOTA_EXCEEDED',
            },
          }),
          429,
        ),
        // Poll 5 (after resume command): transient 503 -> triggers reconnect
        http.Response('{"error":{"message":"unavailable"}}', 503),
        // Reconnect probe 1 -> succeeds
        http.Response(
          jsonEncode(
            _samplePlaybackPayload(
              progressMs: 9000,
              trackUri: 'spotify:track:2',
              trackName: 'Ghosts n Stuff',
              contextUri: 'spotify:album:alb2',
              albumName: 'Album 2',
            ),
          ),
          200,
        ),
      ];

      final mockHttp = MockClient((request) async {
        if (request.url.path == '/v1/me') {
          // Personal tier omits `product`, so capabilities derive from /me/player
          return http.Response(jsonEncode(<String, Object?>{'id': 'u1'}), 200);
        }
        if (request.method == 'GET' && request.url.path == '/v1/me/player') {
          final index = playerPollIndex < playerResponses.length
              ? playerPollIndex++
              : playerResponses.length - 1;
          return playerResponses[index];
        }
        return http.Response('', 204);
      });

      final driver = ConnectDesktopDriver(
        httpClient: mockHttp,
        logger: logger,
        appLifecycleStream: appLifecycle.stream,
        pollingConfig: const DesktopPollingConfig(
          postCommandRefreshDelay: Duration(milliseconds: 200),
        ),
        timerFactory: (d, cb) {
          final t = _FakeTimer(d, cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(driver.dispose);

      // Subscribe eagerly BEFORE connectToSpotifyRemote()
      final states = <PlayerState>[];
      final contexts = <PlayerContext>[];
      final connections = <ConnectionStatus>[];
      final connectionErrors = <Object>[];
      final capabilities = <Capabilities>[];
      final users = <UserStatus>[];

      driver.playerStateStream.listen(states.add);
      driver.playerContextStream.listen(contexts.add);
      driver.connectionStatusStream.listen(
        connections.add,
        onError: connectionErrors.add,
      );
      driver.capabilitiesStream.listen(capabilities.add);
      driver.userStatusStream.listen(users.add);

      await driver.connectToSpotifyRemote(
        clientId: 'c1',
        redirectUrl: 'http://127.0.0.1:8080/callback',
        accessToken: 'ext_token',
        reconnectPolicy: const ReconnectPolicy(
          maxRetries: 2,
          initialDelay: Duration(seconds: 2),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        connections.map((c) => c.state).toList(),
        const <SpotifyConnectionState>[
          SpotifyConnectionState.connecting,
          SpotifyConnectionState.connected,
        ],
      );
      expect(capabilities.single.canPlayOnDemand, isTrue);
      expect(users.single.isLoggedIn(), isTrue);
      expect(states, hasLength(1));
      expect(contexts, hasLength(1));
      expect(timers.last.duration, const Duration(seconds: 3));

      // Poll 1: paused (changed) -> emits state #2, schedules 10s
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(states, hasLength(2));
      expect(states.last.isPaused, isTrue);
      expect(timers.last.duration, const Duration(seconds: 10));

      // Poll 2: paused (unchanged) -> deduplicated (still 2 states)
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(states, hasLength(2));
      expect(timers.last.duration, const Duration(seconds: 10));

      // Poll 3: 204 idle -> schedules 20s
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(timers.last.duration, const Duration(seconds: 20));

      // Poll 4: QUOTA_EXCEEDED -> pauses polling and emits error
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(driver.isPollingPausedForQuota, isTrue);
      expect(connectionErrors, hasLength(1));
      expect(connectionErrors.single, isA<SpotifyQuotaExceededException>());

      // User playback command wakes poller with postCommandRefreshDelay
      await driver.resume();
      expect(timers.last.duration, const Duration(milliseconds: 200));

      // Poll 5: 503 triggers ReconnectPolicy -> reconnecting (attempt 1)
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(connections.last.state, SpotifyConnectionState.reconnecting);
      expect(connections.last.reconnectAttempt, 1);
      expect(timers.last.duration, const Duration(seconds: 2));

      // Reconnect timer fires -> probe succeeds -> connected + new track/context
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(connections.last.state, SpotifyConnectionState.connected);
      expect(connections.last.reconnectAttempt, 0);
      expect(states.last.track?.name, 'Ghosts n Stuff');
      expect(contexts.last.uri, 'spotify:album:alb2');
    });

    test('derives Capabilities(canPlayOnDemand: false) from 403 '
        'PREMIUM_REQUIRED and /v1/me free product', () async {
      final mockHttp = MockClient((request) async {
        if (request.url.path == '/v1/me') {
          return http.Response(
            jsonEncode(<String, Object?>{'id': 'free_u', 'product': 'free'}),
            200,
          );
        }
        if (request.url.path == '/v1/me/player') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'error': <String, Object?>{
                'status': 403,
                'message': 'Player command failed: Premium required',
                'reason': 'PREMIUM_REQUIRED',
              },
            }),
            403,
          );
        }
        return http.Response('', 204);
      });

      final driver = ConnectDesktopDriver(httpClient: mockHttp);
      addTearDown(driver.dispose);

      final capabilities = <Capabilities>[];
      final connections = <ConnectionStatus>[];
      driver.capabilitiesStream.listen(capabilities.add);
      driver.connectionStatusStream.listen(connections.add);

      await expectLater(
        driver.connectToSpotifyRemote(
          clientId: 'c1',
          redirectUrl: 'http://127.0.0.1:8080/callback',
          accessToken: 'free_token',
        ),
        throwsA(isA<SpotifyPremiumRequiredException>()),
      );
      await Future<void>.delayed(Duration.zero);

      expect(capabilities, hasLength(1));
      expect(capabilities.single.canPlayOnDemand, isFalse);
      expect(connections.last.state, SpotifyConnectionState.disconnected);

      final fetched = await driver.getCapabilities();
      expect(fetched?.canPlayOnDemand, isFalse);
    });

    test('switchToLocalDevice throws SpotifyConnectionException when no '
        'computer device is available', () async {
      final mockHttp = MockClient((request) async {
        if (request.url.path == '/v1/me/player/devices') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'devices': <Object?>[
                <String, Object?>{
                  'id': 'speaker_1',
                  'name': 'Living Room',
                  'type': 'Speaker',
                },
              ],
            }),
            200,
          );
        }
        return http.Response('', 204);
      });

      final driver = ConnectDesktopDriver(httpClient: mockHttp);
      addTearDown(driver.dispose);

      driver.configureAuth(
        tokenStore: InMemorySpotifyTokenStore()
          ..save(
            const SpotifyToken(
              clientId: 'c1',
              accessToken: 'tok',
              refreshToken: 'ref',
              expiry: 4102444800,
            ),
          ),
      );

      await expectLater(
        driver.switchToLocalDevice(),
        throwsA(
          isA<SpotifyConnectionException>().having(
            (e) => e.code,
            'code',
            'switchToLocalDeviceError',
          ),
        ),
      );
    });

    test('connectToSpotifyRemote is idempotent when connected, plays initial '
        'spotifyUri, and supports custom authClient', () async {
      final playedBodies = <Map<String, dynamic>>[];
      final mockHttp = MockClient((request) async {
        if (request.url.path == '/v1/me') {
          return http.Response(
            jsonEncode(<String, Object?>{'id': 'u1', 'product': 'premium'}),
            200,
          );
        }
        if (request.method == 'GET' && request.url.path == '/v1/me/player') {
          return http.Response('', 204);
        }
        if (request.method == 'PUT' &&
            request.url.path == '/v1/me/player/play') {
          playedBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
          return http.Response('', 204);
        }
        return http.Response('', 204);
      });

      final customAuth = SpotifyAuthClient(
        tokenStore: InMemorySpotifyTokenStore()
          ..save(
            const SpotifyToken(
              clientId: 'c1',
              accessToken: 'custom_auth_token',
              refreshToken: 'ref',
              expiry: 4102444800,
            ),
          ),
        httpClient: mockHttp,
      );
      addTearDown(customAuth.close);

      final driver = ConnectDesktopDriver(httpClient: mockHttp);
      addTearDown(driver.dispose);

      driver
        ..configureAuth(authClient: customAuth)
        ..configureReconnectPolicy(const ReconnectPolicy(maxRetries: 1));

      expect(
        await driver.connectToSpotifyRemote(
          clientId: 'c1',
          redirectUrl: 'http://127.0.0.1:8080/callback',
          spotifyUri: 'spotify:track:intro',
        ),
        isTrue,
      );
      expect(playedBodies.single['uris'], const <String>[
        'spotify:track:intro',
      ]);

      // Calling connectToSpotifyRemote again while connected returns true
      // without issuing duplicate playback calls.
      expect(
        await driver.connectToSpotifyRemote(
          clientId: 'c1',
          redirectUrl: 'http://127.0.0.1:8080/callback',
          reconnectPolicy: ReconnectPolicy.disabled,
        ),
        isTrue,
      );
      expect(playedBodies, hasLength(1));
      expect(driver.connectionState, SpotifyConnectionState.connected);
    });

    test('handles 401 auth failure, 429 rate-limit, and 403 PREMIUM_REQUIRED '
        'during polling and commands', () async {
      final timers = <_FakeTimer>[];
      var pollStep = 0;

      final mockHttp = MockClient((request) async {
        if (request.url.path == '/v1/me') {
          return http.Response('{"error":{"message":"forbidden"}}', 403);
        }
        if (request.method == 'GET' && request.url.path == '/v1/me/player') {
          pollStep++;
          if (pollStep == 1) {
            return http.Response(jsonEncode(_samplePlaybackPayload()), 200);
          }
          if (pollStep == 2) {
            return http.Response(
              '{"error":{"message":"rate limited"}}',
              429,
              headers: const <String, String>{'retry-after': '120'},
            );
          }
          if (pollStep == 3) {
            return http.Response('{"error":{"message":"unauthorized"}}', 401);
          }
          return http.Response('', 204);
        }
        if (request.method == 'PUT' &&
            (request.url.path == '/v1/me/player' ||
                request.url.path == '/v1/me/player/volume')) {
          return http.Response(
            jsonEncode(<String, Object?>{
              'error': <String, Object?>{
                'status': 403,
                'message': 'Premium required',
                'reason': 'PREMIUM_REQUIRED',
              },
            }),
            403,
          );
        }
        return http.Response('', 204);
      });

      final driver = ConnectDesktopDriver(
        httpClient: mockHttp,
        timerFactory: (d, cb) {
          final t = _FakeTimer(d, cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(driver.dispose);

      final connections = <ConnectionStatus>[];
      final connectionErrors = <Object>[];
      final users = <UserStatus>[];
      final caps = <Capabilities>[];
      driver.connectionStatusStream.listen(
        connections.add,
        onError: connectionErrors.add,
      );
      driver.userStatusStream.listen(users.add);
      driver.capabilitiesStream.listen(caps.add);
      final playerSub = driver.playerStateStream.listen((_) {});
      addTearDown(playerSub.cancel);

      // /v1/me returns 403 (missing optional scope), but /v1/me/player succeeds
      await driver.connectToSpotifyRemote(
        clientId: 'c1',
        redirectUrl: 'http://127.0.0.1:8080/callback',
        accessToken: 'ext_token',
      );
      await Future<void>.delayed(Duration.zero);
      expect(caps.last.canPlayOnDemand, isTrue);

      // transferPlayback / setVolume 403 PREMIUM_REQUIRED updates capabilities
      await expectLater(
        driver.transferPlayback('dev1'),
        throwsA(isA<SpotifyPremiumRequiredException>()),
      );
      await expectLater(
        driver.setVolume(0.5),
        throwsA(isA<SpotifyPremiumRequiredException>()),
      );
      await Future<void>.delayed(Duration.zero);
      expect(caps.last.canPlayOnDemand, isFalse);

      // Poll 2: 429 with Retry-After > maxRetryWait -> poller backs off 120s
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(driver.currentPollDelay, const Duration(seconds: 120));

      // Poll 3: 401 on non-refreshable external token -> fails fast
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(connections.last.state, SpotifyConnectionState.disconnected);
      expect(users.last.isLoggedIn(), isFalse);
      expect(connectionErrors.last, isA<SpotifyAuthenticationException>());
    });

    test('seekToRelativePosition, toggleShuffle, and toggleRepeat always '
        'fetch fresh playback state and 204 clears cached snapshots', () async {
      var progressMs = 10000;
      var shuffleState = false;
      var repeatState = 'off';
      var returnIdle204 = false;
      final seekTargets = <String>[];
      final shuffleTargets = <String>[];
      final repeatTargets = <String>[];

      final mockHttp = MockClient((request) async {
        final path = request.url.path;
        if (path == '/v1/me') {
          return http.Response(
            jsonEncode(<String, Object?>{'id': 'u1', 'product': 'premium'}),
            200,
          );
        }
        if (request.method == 'GET' && path == '/v1/me/player') {
          if (returnIdle204) {
            return http.Response('', 204);
          }
          return http.Response(
            jsonEncode(
              _samplePlaybackPayload(
                progressMs: progressMs,
                shuffle: shuffleState,
                repeatState: repeatState,
              ),
            ),
            200,
          );
        }
        if (request.method == 'PUT' && path == '/v1/me/player/seek') {
          seekTargets.add(request.url.queryParameters['position_ms'] ?? '');
          return http.Response('', 204);
        }
        if (request.method == 'PUT' && path == '/v1/me/player/shuffle') {
          final next = request.url.queryParameters['state'] ?? '';
          shuffleTargets.add(next);
          shuffleState = next == 'true';
          return http.Response('', 204);
        }
        if (request.method == 'PUT' && path == '/v1/me/player/repeat') {
          final next = request.url.queryParameters['state'] ?? '';
          repeatTargets.add(next);
          repeatState = next;
          return http.Response('', 204);
        }
        return http.Response('', 204);
      });

      final timers = <_FakeTimer>[];
      final driver = ConnectDesktopDriver(
        httpClient: mockHttp,
        timerFactory: (d, cb) {
          final t = _FakeTimer(d, cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(driver.dispose);

      // Connect while unobserved (no playerStateStream listener -> no polling).
      await driver.connectToSpotifyRemote(
        clientId: 'c1',
        redirectUrl: 'http://127.0.0.1:8080/callback',
        accessToken: 'ext_token',
      );

      // Advance server playback position without polling; relative seek must
      // use fresh 50000ms rather than stale 10000ms from connect.
      progressMs = 50000;
      await driver.seekToRelativePosition(relativeMilliseconds: 5000);
      expect(seekTargets, const <String>['55000']);

      // Back-to-back toggleShuffle & toggleRepeat without manual
      // getPlayerState.
      await driver.toggleShuffle();
      await driver.toggleShuffle();
      expect(shuffleTargets, const <String>['true', 'false']);

      await driver.toggleRepeat();
      await driver.toggleRepeat();
      await driver.toggleRepeat();
      expect(repeatTargets, const <String>['context', 'track', 'off']);

      // 204 No Content clears cached PlayerState & PlayerContext so subsequent
      // playback of the same track/context re-emits and relative seek starts
      // at 0.
      final states = <PlayerState>[];
      final contexts = <PlayerContext>[];
      driver.playerStateStream.listen(states.add);
      driver.playerContextStream.listen(contexts.add);

      returnIdle204 = true;
      expect(await driver.getPlayerState(), isNull);
      await driver.seekToRelativePosition(relativeMilliseconds: 3000);
      expect(seekTargets.last, '3000');

      returnIdle204 = false;
      await driver.getPlayerState();
      await Future<void>.delayed(Duration.zero);
      expect(states, hasLength(1));
      expect(contexts, hasLength(1));
    });

    test('connectToSpotifyRemote with spotifyUri schedules initial poll using '
        'postCommandRefreshDelay even when pre-play probe was 204', () async {
      final timers = <_FakeTimer>[];
      final mockHttp = MockClient((request) async {
        if (request.url.path == '/v1/me') {
          return http.Response(
            jsonEncode(<String, Object?>{'id': 'u1', 'product': 'premium'}),
            200,
          );
        }
        if (request.method == 'GET' && request.url.path == '/v1/me/player') {
          return http.Response('', 204);
        }
        return http.Response('', 204);
      });

      const pollingConfig = DesktopPollingConfig(
        postCommandRefreshDelay: Duration(milliseconds: 250),
      );
      final driver = ConnectDesktopDriver(
        httpClient: mockHttp,
        pollingConfig: pollingConfig,
        timerFactory: (d, cb) {
          final t = _FakeTimer(d, cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(driver.dispose);

      final sub = driver.playerStateStream.listen((_) {});
      addTearDown(sub.cancel);

      await driver.connectToSpotifyRemote(
        clientId: 'c1',
        redirectUrl: 'http://127.0.0.1:8080/callback',
        spotifyUri: 'spotify:track:intro',
        accessToken: 'ext_token',
      );

      expect(timers, isNotEmpty);
      expect(timers.last.duration, const Duration(milliseconds: 250));
      expect(driver.currentPollDelay, const Duration(milliseconds: 250));
    });

    test('concurrent getSwapToken does not mutate shared authClient '
        'tokenSwapUrl for concurrent authorize()', () async {
      final swapGate = Completer<void>();
      final builtAuthUris = <Uri>[];
      final tokenEndpoints = <Uri>[];
      var adapterCallCount = 0;

      final oauthAdapter = _CallbackOAuthAdapter((request) async {
        final callIndex = ++adapterCallCount;
        builtAuthUris.add(request.buildAuthorizationUri(request.redirectUri));
        if (callIndex == 1) {
          // Hold the first (swap) authorization open while authorize() runs.
          await swapGate.future;
        }
        return SpotifyCallbackAuthorizationResult(
          callbackUri: request.redirectUri.replace(
            queryParameters: <String, String>{
              'code': 'code_$callIndex',
              'state': request.state,
            },
          ),
          effectiveRedirectUri: request.redirectUri,
        );
      });

      final mockHttp = MockClient((request) async {
        tokenEndpoints.add(request.url);
        final isSwap = request.url.host == 'swap.example.com';
        return http.Response(
          jsonEncode(<String, Object?>{
            'access_token': isSwap ? 'swap_access' : 'pkce_access',
            'refresh_token': isSwap ? 'swap_refresh' : 'pkce_refresh',
            'expires_in': 3600,
          }),
          200,
        );
      });

      final driver = ConnectDesktopDriver(
        oauthAdapter: oauthAdapter,
        httpClient: mockHttp,
      );
      addTearDown(driver.dispose);

      final swapFuture = driver.getSwapToken(
        clientId: 'c1',
        redirectUrl: 'http://127.0.0.1:8080/callback',
        tokenSwapUrl: 'https://swap.example.com/token',
      );

      // Concurrent PKCE authorize() must still include S256 challenge and post
      // to Spotify's /api/token endpoint.
      final pkceToken = await driver.authorize(
        clientId: 'c1',
        redirectUrl: 'http://127.0.0.1:8080/callback',
      );
      expect(pkceToken.accessToken, 'pkce_access');

      swapGate.complete();
      final swapToken = await swapFuture;
      expect(swapToken, 'swap_access');

      expect(builtAuthUris, hasLength(2));
      expect(builtAuthUris[0].queryParameters['code_challenge_method'], isNull);
      expect(builtAuthUris[1].queryParameters['code_challenge_method'], 'S256');
      expect(tokenEndpoints.map((u) => u.toString()).toList(), const <String>[
        'https://accounts.spotify.com/api/token',
        'https://swap.example.com/token',
      ]);
      expect(await driver.getValidAccessToken(), 'swap_access');
    });

    test('treats /v1/me HTTP 403 with custom reason code as non-fatal during '
        'connect', () async {
      final mockHttp = MockClient((request) async {
        if (request.url.path == '/v1/me') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'error': <String, Object?>{
                'status': 403,
                'message': 'Insufficient client scope',
                'reason': 'SCOPE_MISSING',
              },
            }),
            403,
          );
        }
        if (request.method == 'GET' && request.url.path == '/v1/me/player') {
          return http.Response(jsonEncode(_samplePlaybackPayload()), 200);
        }
        return http.Response('', 204);
      });

      final driver = ConnectDesktopDriver(httpClient: mockHttp);
      addTearDown(driver.dispose);

      expect(
        await driver.connectToSpotifyRemote(
          clientId: 'c1',
          redirectUrl: 'http://127.0.0.1:8080/callback',
          accessToken: 'ext_token',
        ),
        isTrue,
      );
      expect(driver.connectionState, SpotifyConnectionState.connected);
    });
  });
}

class _CallbackOAuthAdapter implements SpotifyOAuthAdapter {
  const new(this._handler);

  final Future<SpotifyAuthorizationResult> Function(
    SpotifyAuthorizationRequest request,
  )
  _handler;

  @override
  Future<SpotifyAuthorizationResult> authorize(
    SpotifyAuthorizationRequest request,
  ) => _handler(request);
}
