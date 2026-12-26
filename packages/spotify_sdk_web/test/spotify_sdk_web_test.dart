import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';
import 'package:spotify_sdk_web/spotify_sdk_web.dart';

class _RecordingLogger extends Logger {
  final List<String> errors = [];
  final List<String> infos = [];

  @override
  void e(String message) {
    errors.add(message);
  }

  @override
  void i(String message) {
    infos.add(message);
  }
}

class _NoopSdkLoader extends WebSdkLoader {
  int ensureLoadedCalls = 0;

  @override
  bool get isLoaded => true;

  @override
  Future<void> ensureSdkLoaded({String scriptUrl = ''}) async {
    ensureLoadedCalls++;
  }
}

class _FakeOAuthAdapter implements SpotifyOAuthAdapter {
  new({this.authCode = 'mock_web_code'});

  final String authCode;
  SpotifyAuthorizationRequest? lastRequest;
  Uri? lastAuthorizationUri;

  @override
  Future<SpotifyCallbackAuthorizationResult> authorize(
    SpotifyAuthorizationRequest request,
  ) async {
    lastRequest = request;
    lastAuthorizationUri = request.buildAuthorizationUri();
    return SpotifyCallbackAuthorizationResult(
      callbackUri: request.redirectUri.replace(
        queryParameters: {'code': authCode, 'state': request.state},
      ),
      effectiveRedirectUri: request.redirectUri,
    );
  }
}

class _FakeAuthClient extends SpotifyAuthClient {
  new() : super(tokenStore: InMemorySpotifyTokenStore());

  @override
  Future<SpotifyToken> authorize({
    required String clientId,
    required String redirectUrl,
    String? scopes,
    bool showDialog = false,
    bool prefersEphemeralSession = false,
    SpotifyOAuthAdapter? adapter,
  }) async => const SpotifyToken(
    clientId: 'client_web',
    accessToken: 'delegated_web_token',
    refreshToken: 'delegated_web_refresh',
    expiry: 4102444800,
  );
}

class _FailingAuthClient extends SpotifyAuthClient {
  new() : super(tokenStore: InMemorySpotifyTokenStore());

  @override
  Future<SpotifyToken> authorize({
    required String clientId,
    required String redirectUrl,
    String? scopes,
    bool showDialog = false,
    bool prefersEphemeralSession = false,
    SpotifyOAuthAdapter? adapter,
  }) async {
    throw const SpotifyUserCancelledException(
      'User closed auth popup',
      code: 'authenticationCancelled',
    );
  }
}

class _FakeWebPlayerManager extends WebPlayerManager {
  new({required super.authSession, required super.playerDispatcher});

  bool active = false;
  String? fakeDeviceId;
  double? localVolume = 0.6;
  double? lastSetVolume;
  String? lastSetName;

  @override
  Future<bool> connectPlayer({
    String playerName = 'Spotify SDK',
    Duration timeout = const Duration(seconds: 10),
  }) async {
    active = true;
    return true;
  }

  @override
  bool get hasActivePlayer => active;

  @override
  String? get deviceId => fakeDeviceId;

  @override
  Future<double?> getVolume() async => active ? localVolume : null;

  @override
  Future<void> setVolume(double volume) async {
    lastSetVolume = volume;
    localVolume = volume;
  }

  @override
  Future<void> setName(String name) async {
    lastSetName = name;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SpotifySdkPlugin', () {
    late StreamController<PlayerContext> playerContextController;
    late StreamController<PlayerState> playerStateController;
    late StreamController<Capabilities> capabilitiesController;
    late StreamController<UserStatus> userStatusController;
    late StreamController<ConnectionStatus> connectionStatusController;
    late _RecordingLogger logger;
    late _NoopSdkLoader sdkLoader;
    late SpotifySdkPlugin plugin;

    setUp(() {
      playerContextController = StreamController<PlayerContext>.broadcast();
      playerStateController = StreamController<PlayerState>.broadcast();
      capabilitiesController = StreamController<Capabilities>.broadcast();
      userStatusController = StreamController<UserStatus>.broadcast();
      connectionStatusController =
          StreamController<ConnectionStatus>.broadcast();
      logger = _RecordingLogger();
      sdkLoader = _NoopSdkLoader();

      plugin = SpotifySdkPlugin(
        playerContextController,
        playerStateController,
        capabilitiesController,
        userStatusController,
        connectionStatusController,
        sdkLoader: sdkLoader,
        logger: logger,
      );
    });

    tearDown(() async {
      SpotifySdkPlugin.tokenSwapURL = null;
      SpotifySdkPlugin.tokenRefreshURL = null;
      await playerContextController.close();
      await playerStateController.close();
      await capabilitiesController.close();
      await userStatusController.close();
      await connectionStatusController.close();
    });

    test('default token swap/refresh URLs are null', () {
      expect(SpotifySdkPlugin.tokenSwapURL, isNull);
      expect(SpotifySdkPlugin.tokenRefreshURL, isNull);
    });

    test('typed stream subscriptions return expected stream instances', () {
      expect(plugin.subscribePlayerContext(), isA<Stream<PlayerContext>>());
      expect(plugin.subscribePlayerState(), isA<Stream<PlayerState>>());
      expect(plugin.subscribeCapabilities(), isA<Stream<Capabilities>>());
      expect(plugin.subscribeUserStatus(), isA<Stream<UserStatus>>());
      expect(
        plugin.subscribeConnectionStatus(),
        isA<Stream<ConnectionStatus>>(),
      );
    });

    test(
      'connectToSpotifyRemote throws auth exception when client ID is missing',
      () async {
        await expectLater(
          () => plugin.connectToSpotifyRemote(clientId: '', redirectUrl: ''),
          throwsA(isA<SpotifyAuthenticationException>()),
        );
        expect(logger.errors, hasLength(1));
        expect(logger.errors.single, contains('connectToSpotifyRemote'));
      },
    );

    test('getSwapToken logs failures once through shared Logger', () async {
      await expectLater(
        () => plugin.getSwapToken(clientId: '   ', redirectUrl: ''),
        throwsA(isA<SpotifyAuthenticationException>()),
      );
      expect(logger.errors, hasLength(1));
      expect(logger.errors.single, contains('getSwapToken'));
    });

    test(
      'authorize validates clientId and redirectUrl with unified codes',
      () async {
        await expectLater(
          () => plugin.authorize(clientId: '', redirectUrl: ''),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'authenticationError',
            ),
          ),
        );
        await expectLater(
          () => plugin.authorize(clientId: 'cid', redirectUrl: ''),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'invalid_redirect_uri',
            ),
          ),
        );
        expect(logger.errors, hasLength(2));
        expect(logger.errors.first, contains('authorize'));
      },
    );

    test(
      'configureAuth, getValidAccessToken, and clearAuth use configured store',
      () async {
        final store = InMemorySpotifyTokenStore()
          ..save(
            const SpotifyToken(
              clientId: 'client_web',
              accessToken: 'web_access_token',
              refreshToken: 'web_refresh_token',
              expiry: 4102444800,
            ),
          );
        plugin.configureAuth(tokenStore: store);

        final valid = await plugin.getValidAccessToken();
        expect(valid, equals('web_access_token'));

        await plugin.clearAuth();
        expect(store.load(), isNull);
        await expectLater(
          () => plugin.getValidAccessToken(),
          throwsA(isA<SpotifyAuthenticationException>()),
        );
      },
    );

    test(
      'authorize runs full PKCE flow via SpotifyAuthClient and fake adapter, '
      'persists token, and honors dynamic tokenSwapURL / tokenRefreshURL',
      () async {
        final store = InMemorySpotifyTokenStore();
        final adapter = _FakeOAuthAdapter(authCode: 'pkce_web_code');
        final seenUrls = <Uri>[];
        var refreshHits = 0;

        final mockHttp = MockClient((request) async {
          seenUrls.add(request.url);
          if (request.url.path.contains('refresh')) {
            refreshHits++;
            await Future<void>.delayed(const Duration(milliseconds: 20));
          }
          return http.Response(
            jsonEncode({
              'access_token': 'web_acc_$refreshHits',
              'refresh_token': 'web_ref_1',
              'expires_in': 3600,
              'scope': 'streaming',
            }),
            200,
          );
        });

        final webPlugin = SpotifySdkPlugin(
          playerContextController,
          playerStateController,
          capabilitiesController,
          userStatusController,
          connectionStatusController,
          tokenStore: store,
          oauthAdapter: adapter,
          httpClient: mockHttp,
          sdkLoader: sdkLoader,
          logger: logger,
        );

        final token = await webPlugin.authorize(
          clientId: 'client_web',
          redirectUrl: 'https://example.com/callback',
          scope: 'streaming',
          showDialog: true,
        );
        expect(token.accessToken, equals('web_acc_0'));
        expect(store.load()?.accessToken, equals('web_acc_0'));
        expect(adapter.lastRequest?.showDialog, isTrue);
        expect(seenUrls.last, equals(SpotifyAuthClient.defaultTokenEndpoint));

        // Dynamic tokenSwapURL / tokenRefreshURL take effect without recreating
        // the underlying SpotifyAuthClient single-flight refresh lock.
        SpotifySdkPlugin.tokenSwapURL = 'https://backend.example.com/swap';
        SpotifySdkPlugin.tokenRefreshURL =
            'https://backend.example.com/refresh';

        await webPlugin.authorize(
          clientId: 'client_web',
          redirectUrl: 'https://example.com/callback',
        );
        expect(
          seenUrls.last.toString(),
          equals('https://backend.example.com/swap'),
        );

        // Concurrent forced refreshes coalesce into a single HTTP request.
        refreshHits = 0;
        final concurrent = await Future.wait(
          List.generate(
            4,
            (_) => webPlugin.getValidAccessToken(forceRefresh: true),
          ),
        );
        expect(refreshHits, equals(1));
        expect(concurrent, everyElement(equals('web_acc_1')));
        expect(
          seenUrls.last.toString(),
          equals('https://backend.example.com/refresh'),
        );
      },
    );

    test('configureAuth with custom SpotifyAuthClient still uses plugin '
        'oauthAdapter for authorize()', () async {
      final adapter = _FakeOAuthAdapter(authCode: 'custom_client_code');
      final customStore = InMemorySpotifyTokenStore();
      final customClient = SpotifyAuthClient(
        tokenStore: customStore,
        httpClient: MockClient(
          (request) async => http.Response(
            jsonEncode({
              'access_token': 'custom_client_acc',
              'refresh_token': 'custom_client_ref',
              'expires_in': 3600,
            }),
            200,
          ),
        ),
      );
      addTearDown(customClient.close);

      final webPlugin = SpotifySdkPlugin(
        playerContextController,
        playerStateController,
        capabilitiesController,
        userStatusController,
        connectionStatusController,
        oauthAdapter: adapter,
        sdkLoader: sdkLoader,
        logger: logger,
      )..configureAuth(authClient: customClient);

      final token = await webPlugin.authorize(
        clientId: 'client_custom',
        redirectUrl: 'https://example.com/callback',
      );
      expect(token.accessToken, equals('custom_client_acc'));
      expect(customStore.load()?.accessToken, equals('custom_client_acc'));
      expect(adapter.lastRequest?.clientId, equals('client_custom'));
    });

    test(
      'connectToSpotifyRemote authorizes via PKCE when accessToken is omitted '
      'and disconnect awaits async token store clear',
      () async {
        SpotifyToken? stored;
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
        final adapter = _FakeOAuthAdapter(authCode: 'connect_pkce_code');
        final dispatcher = WebPlayerDispatcher(
          playerContextEventController: playerContextController,
          playerStateEventController: playerStateController,
          connectionStatusEventController: connectionStatusController,
          onSpotifyConnected: (_) {},
          onSpotifyDisconnected: ({errorCode, errorDetails}) {},
        );
        final mockHttp = MockClient(
          (request) async => http.Response(
            jsonEncode({
              'access_token': 'connect_acc',
              'refresh_token': 'connect_ref',
              'expires_in': 3600,
            }),
            200,
          ),
        );
        final authClient = SpotifyAuthClient(
          tokenStore: asyncStore,
          oauthAdapter: adapter,
          httpClient: mockHttp,
        );
        addTearDown(authClient.close);

        final playerManager = _FakeWebPlayerManager(
          authSession: authClient,
          playerDispatcher: dispatcher,
        );
        final webPlugin = SpotifySdkPlugin(
          playerContextController,
          playerStateController,
          capabilitiesController,
          userStatusController,
          connectionStatusController,
          authClient: authClient,
          oauthAdapter: adapter,
          playerDispatcher: dispatcher,
          playerManager: playerManager,
          httpClient: mockHttp,
          sdkLoader: sdkLoader,
          logger: logger,
        );

        expect(
          await webPlugin.connectToSpotifyRemote(
            clientId: 'client_web',
            redirectUrl: 'https://example.com/callback',
          ),
          isTrue,
        );
        expect(stored?.accessToken, equals('connect_acc'));

        await webPlugin.disconnect();
        expect(clearCalls, equals(1));
        expect(stored, isNull);
      },
    );

    test('connectToSpotifyRemote uses external accessToken for REST calls and '
        'preserves PKCE auto-refresh for managed tokens', () async {
      final store = InMemorySpotifyTokenStore();
      final authClient = SpotifyAuthClient(tokenStore: store);
      addTearDown(authClient.close);
      final dispatcher = WebPlayerDispatcher(
        playerContextEventController: playerContextController,
        playerStateEventController: playerStateController,
        connectionStatusEventController: connectionStatusController,
        onSpotifyConnected: (_) {},
        onSpotifyDisconnected: ({errorCode, errorDetails}) {},
      );
      final seenAuthHeaders = <String?>[];
      final mockHttp = MockClient((request) async {
        seenAuthHeaders.add(request.headers['Authorization']);
        return http.Response(jsonEncode({'devices': <dynamic>[]}), 200);
      });
      final playerManager = _FakeWebPlayerManager(
        authSession: authClient,
        playerDispatcher: dispatcher,
      );
      final webPlugin = SpotifySdkPlugin(
        playerContextController,
        playerStateController,
        capabilitiesController,
        userStatusController,
        connectionStatusController,
        authClient: authClient,
        playerDispatcher: dispatcher,
        playerManager: playerManager,
        httpClient: mockHttp,
        sdkLoader: sdkLoader,
        logger: logger,
      );

      // 1. Truly external token (no PKCE session) flows into Connect REST
      // and is cleared on disconnect().
      expect(
        await webPlugin.connectToSpotifyRemote(
          clientId: 'client_web',
          redirectUrl: 'https://example.com/callback',
          accessToken: 'external_access_token',
        ),
        isTrue,
      );
      await webPlugin.getAvailableDevices();
      expect(seenAuthHeaders.last, equals('Bearer external_access_token'));

      await webPlugin.disconnect();
      await expectLater(
        webPlugin.getAvailableDevices,
        throwsA(isA<SpotifyAuthenticationException>()),
      );

      // 2. Managed PKCE token passed to connectToSpotifyRemote stays wired to
      // authClient so subsequent 1h refreshes take effect automatically.
      store.save(
        const SpotifyToken(
          clientId: 'client_web',
          accessToken: 'managed_v1',
          refreshToken: 'refresh_1',
          expiry: 4102444800,
        ),
      );
      expect(
        await webPlugin.connectToSpotifyRemote(
          clientId: 'client_web',
          redirectUrl: 'https://example.com/callback',
          accessToken: 'managed_v1',
        ),
        isTrue,
      );
      store.save(
        const SpotifyToken(
          clientId: 'client_web',
          accessToken: 'managed_v2_refreshed',
          refreshToken: 'refresh_2',
          expiry: 4102448400,
        ),
      );
      webPlugin.configureAuth(tokenStore: store);
      await webPlugin.getAvailableDevices();
      expect(seenAuthHeaders.last, equals('Bearer managed_v2_refreshed'));
    });

    test(
      'getAccessToken delegates to PKCE authorize without loading Web SDK',
      () async {
        plugin.configureAuth(authClient: _FakeAuthClient());

        final userStatuses = <UserStatus>[];
        final sub = plugin.subscribeUserStatus().listen(userStatuses.add);

        final accessToken = await plugin.getAccessToken(
          clientId: 'client_web',
          redirectUrl: 'https://example.com/callback',
        );
        await Future<void>.delayed(Duration.zero);

        expect(accessToken, equals('delegated_web_token'));
        expect(sdkLoader.ensureLoadedCalls, equals(0));
        expect(userStatuses, hasLength(1));
        expect(userStatuses.single.isLoggedIn(), isTrue);
        await sub.cancel();
      },
    );

    test(
      'volume, setName, Connect devices, transfer, and queue work on Web',
      () async {
        final store = InMemorySpotifyTokenStore()
          ..save(
            const SpotifyToken(
              clientId: 'client_web',
              accessToken: 'web_token',
              refreshToken: 'web_refresh',
              expiry: 4102444800,
            ),
          );
        final authClient = SpotifyAuthClient(tokenStore: store);
        addTearDown(authClient.close);
        final requests = <http.Request>[];
        final mockHttp = MockClient((request) async {
          requests.add(request);
          if (request.url.path == '/v1/me/player/devices') {
            return http.Response(
              jsonEncode({
                'devices': [
                  {
                    'id': 'remote_1',
                    'is_active': true,
                    'name': 'Remote Speaker',
                    'type': 'Speaker',
                    'volume_percent': 35,
                    'supports_volume': true,
                  },
                ],
              }),
              200,
            );
          }
          if (request.url.path == '/v1/me/player/queue') {
            return http.Response(
              jsonEncode({'currently_playing': null, 'queue': <dynamic>[]}),
              200,
            );
          }
          return http.Response('', 204);
        });
        final connectApiClient = SpotifyConnectApiClient(
          tokenProvider: authClient,
          httpClient: mockHttp,
        );
        final webApiClient = SpotifyWebApiClient(
          authSession: authClient,
          httpClient: mockHttp,
          connectApiClient: connectApiClient,
        );
        final dispatcher = WebPlayerDispatcher(
          playerContextEventController: playerContextController,
          playerStateEventController: playerStateController,
          connectionStatusEventController: connectionStatusController,
          onSpotifyConnected: (_) {},
          onSpotifyDisconnected: ({errorCode, errorDetails}) {},
        );
        final playerManager =
            _FakeWebPlayerManager(
                authSession: authClient,
                playerDispatcher: dispatcher,
              )
              ..active = true
              ..fakeDeviceId = 'local_web_dev'
              ..isLocalPlaybackActive = true;

        final webPlugin = SpotifySdkPlugin(
          playerContextController,
          playerStateController,
          capabilitiesController,
          userStatusController,
          connectionStatusController,
          authClient: authClient,
          playerDispatcher: dispatcher,
          webApiClient: webApiClient,
          connectApiClient: connectApiClient,
          sdkLoader: sdkLoader,
          playerManager: playerManager,
          logger: logger,
        );

        // Local player volume uses JS interop when local playback is active.
        expect(await webPlugin.getVolume(), closeTo(0.6, 0.0001));
        await webPlugin.setVolume(0.85);
        expect(playerManager.lastSetVolume, closeTo(0.85, 0.0001));

        // Targeting a remote deviceId falls back to Connect REST.
        await webPlugin.setVolume(0.45, deviceId: 'remote_1');
        expect(requests.last.url.path, equals('/v1/me/player/volume'));
        expect(
          requests.last.url.queryParameters['device_id'],
          equals('remote_1'),
        );

        // Transferring playback to a remote device deactivates local playback
        // so getVolume/setVolume route to Connect REST even while connected.
        await webPlugin.transferPlayback('remote_1', play: true);
        expect(playerManager.isLocalPlaybackActive, isFalse);
        expect(await webPlugin.getVolume(), closeTo(0.35, 0.0001));
        await webPlugin.setVolume(0.5);
        expect(requests.last.url.path, equals('/v1/me/player/volume'));
        expect(requests.last.url.queryParameters['volume_percent'], '50');
        expect(requests.last.url.queryParameters['device_id'], isNull);

        // Explicit local deviceId still targets local JS player.
        await webPlugin.setVolume(0.75, deviceId: 'local_web_dev');
        expect(playerManager.lastSetVolume, closeTo(0.75, 0.0001));

        // Transferring back to the local device reactivates local routing.
        await webPlugin.transferPlayback('local_web_dev', play: true);
        expect(playerManager.isLocalPlaybackActive, isTrue);
        expect(await webPlugin.getVolume(), closeTo(0.75, 0.0001));

        // Disconnected local player falls back to Connect REST for getVolume.
        playerManager.active = false;
        expect(await webPlugin.getVolume(), closeTo(0.35, 0.0001));

        // setName requires active player and non-empty name.
        await expectLater(
          () => webPlugin.setName('New Name'),
          throwsA(isA<SpotifyConnectionException>()),
        );
        playerManager.active = true;
        await webPlugin.setName('  Browser Player  ');
        expect(playerManager.lastSetName, equals('Browser Player'));
        await expectLater(
          () => webPlugin.setName('   '),
          throwsA(isA<SpotifyConnectionException>()),
        );

        // Connect devices and getQueue.
        final devices = await webPlugin.getAvailableDevices();
        expect(devices.single.id, equals('remote_1'));
        final queue = await webPlugin.getQueue();
        expect(queue.queue, isEmpty);
      },
    );

    test(
      'mobile-only ContentApi methods throw SpotifyUnimplementedException',
      () async {
        const item = ContentItem(
          id: '1',
          uri: 'spotify:playlist:1',
          imageUri: ImageUri(''),
          title: 'Mix',
          subtitle: '',
          playable: true,
          hasChildren: true,
        );
        await expectLater(
          plugin.getRecommendedContentItems,
          throwsA(isA<SpotifyUnimplementedException>()),
        );
        await expectLater(
          () => plugin.getChildrenOfContentItem(item),
          throwsA(isA<SpotifyUnimplementedException>()),
        );
        await expectLater(
          () => plugin.playContentItem(item),
          throwsA(isA<SpotifyUnimplementedException>()),
        );
      },
    );

    test('connectToSpotifyRemote transitions connecting -> disconnected when '
        'authorization throws', () async {
      plugin.configureAuth(authClient: _FailingAuthClient());
      final statuses = <ConnectionStatus>[];
      final sub = plugin.subscribeConnectionStatus().listen(statuses.add);

      await expectLater(
        () => plugin.connectToSpotifyRemote(
          clientId: 'client_web',
          redirectUrl: 'https://example.com/callback',
        ),
        throwsA(isA<SpotifyUserCancelledException>()),
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        statuses.map((s) => s.state).toList(),
        equals([
          SpotifyConnectionState.connecting,
          SpotifyConnectionState.disconnected,
        ]),
      );
      expect(statuses.last.errorCode, equals('authenticationCancelled'));
      expect(logger.errors, hasLength(1));
      await sub.cancel();
    });

    test(
      'capabilities and userStatus streams emit on Web lifecycle events',
      () async {
        final caps = <Capabilities>[];
        final statuses = <UserStatus>[];
        final capSub = plugin.subscribeCapabilities().listen(caps.add);
        final statusSub = plugin.subscribeUserStatus().listen(statuses.add);

        plugin.configureAuth(authClient: _FakeAuthClient());
        await plugin.authorize(
          clientId: 'client_web',
          redirectUrl: 'https://example.com/callback',
        );
        plugin
          ..handleSpotifyConnectedForTesting('web_dev_1')
          ..handleSpotifyDisconnectedForTesting(
            errorCode: 'Account Error',
            errorDetails: 'Premium required',
          )
          ..handleSpotifyDisconnectedForTesting(
            errorCode: 'Authentication Error',
            errorDetails: 'Token expired',
          );
        final afterAccountErrCaps = await plugin.getCapabilities();
        await plugin.disconnect();
        await Future<void>.delayed(Duration.zero);

        expect(caps, hasLength(2));
        expect(caps[0].canPlayOnDemand, isTrue);
        expect(caps[1].canPlayOnDemand, isFalse);
        expect(afterAccountErrCaps?.canPlayOnDemand, isFalse);

        expect(statuses, hasLength(5));
        expect(statuses[0].isLoggedIn(), isTrue);
        expect(statuses[1].isLoggedIn(), isTrue);
        expect(statuses[2].isLoggedIn(), isFalse);
        expect(statuses[2].shortMessage, equals('Account Error'));
        expect(statuses[3].isLoggedIn(), isFalse);
        expect(statuses[3].shortMessage, equals('Authentication Error'));
        expect(statuses[4].isLoggedIn(), isFalse);
        expect(statuses[4].shortMessage, equals('Not Logged In'));

        await capSub.cancel();
        await statusSub.cancel();
      },
    );
  });
}
