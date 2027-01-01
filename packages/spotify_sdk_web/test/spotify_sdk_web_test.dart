import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/models/player_options.dart'
    as options;
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart'
    hide PlayerOptions;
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

class _FakePlaybackPlayerHandle implements WebPlaybackPlayerHandle {
  new({
    required this.playerName,
    required this.getOAuthToken,
    required this.events,
    this.connectResult = true,
    this.autoEmitReadyDeviceId = 'web_dev_1',
    this.onConnect,
    this.connectDelay,
    this.volume = 0.6,
  });

  final String playerName;
  final Future<String> Function() getOAuthToken;
  final WebPlaybackPlayerEvents events;
  final bool connectResult;
  final String? autoEmitReadyDeviceId;
  final void Function(_FakePlaybackPlayerHandle handle)? onConnect;
  final Duration? connectDelay;

  double? volume;
  double? lastSetVolume;
  String? lastSetName;
  int connectCalls = 0;
  int disconnectCalls = 0;
  int pauseCalls = 0;
  int resumeCalls = 0;
  int nextTrackCalls = 0;
  int previousTrackCalls = 0;
  final List<int> seekPositions = <int>[];

  @override
  Future<bool> connect() async {
    connectCalls++;
    onConnect?.call(this);
    if (connectDelay != null) {
      await Future<void>.delayed(connectDelay!);
    }
    if (connectResult && autoEmitReadyDeviceId != null) {
      events.onReady(autoEmitReadyDeviceId!);
    }
    return connectResult;
  }

  @override
  void disconnect() {
    disconnectCalls++;
  }

  @override
  Future<double?> getVolume() async => volume;

  @override
  Future<void> setVolume(double volume) async {
    lastSetVolume = volume;
    this.volume = volume;
  }

  @override
  Future<void> setName(String name) async {
    lastSetName = name;
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
  }

  @override
  Future<void> resume() async {
    resumeCalls++;
  }

  @override
  Future<void> seek(int positionMs) async {
    seekPositions.add(positionMs);
  }

  @override
  Future<void> nextTrack() async {
    nextTrackCalls++;
  }

  @override
  Future<void> previousTrack() async {
    previousTrackCalls++;
  }
}

class _FakePlaybackSdkAdapter implements WebPlaybackSdkAdapter {
  new({this.autoEmitReadyDeviceId = 'web_dev_1'});

  bool connectResult = true;
  String? autoEmitReadyDeviceId;
  void Function(_FakePlaybackPlayerHandle handle)? onConnect;
  Duration? ensureLoadedDelay;
  Duration? connectDelay;
  double? initialVolume = 0.6;

  bool _loaded = false;
  int ensureLoadedCalls = 0;
  final List<_FakePlaybackPlayerHandle> createdPlayers = [];

  _FakePlaybackPlayerHandle get latestPlayer => createdPlayers.last;

  @override
  bool get isSdkLoaded => _loaded;

  @override
  Future<void> ensureSdkLoaded({Duration? timeout}) async {
    ensureLoadedCalls++;
    if (ensureLoadedDelay != null) {
      await Future<void>.delayed(ensureLoadedDelay!);
    }
    _loaded = true;
  }

  @override
  WebPlaybackPlayerHandle createPlayer({
    required String playerName,
    required Future<String> Function() getOAuthToken,
    required WebPlaybackPlayerEvents events,
  }) {
    final handle = _FakePlaybackPlayerHandle(
      playerName: playerName,
      getOAuthToken: getOAuthToken,
      events: events,
      connectResult: connectResult,
      autoEmitReadyDeviceId: autoEmitReadyDeviceId,
      onConnect: onConnect,
      connectDelay: connectDelay,
      volume: initialVolume,
    );
    createdPlayers.add(handle);
    return handle;
  }
}

PlayerState _samplePlayerState({
  String trackName = 'Track A',
  int positionMs = 15000,
  bool isShuffling = false,
  SpotifyRepeatMode repeatMode = SpotifyRepeatMode.off,
  bool isPaused = false,
}) => PlayerState(
  Track(
    Album('Album A', 'spotify:album:1'),
    Artist('Artist A', 'spotify:artist:1'),
    [Artist('Artist A', 'spotify:artist:1')],
    180000,
    const ImageUri('https://i.scdn.co/image/abc'),
    trackName,
    'spotify:track:1',
    '',
    isEpisode: false,
    isPodcast: false,
  ),
  1,
  positionMs,
  options.PlayerOptions(repeatMode, isShuffling: isShuffling),
  PlayerRestrictions(
    canSkipNext: true,
    canSkipPrevious: true,
    canSeek: true,
    canRepeatTrack: true,
    canRepeatContext: true,
    canToggleShuffle: true,
  ),
  isPaused: isPaused,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SpotifySdkPlugin', () {
    late StreamController<PlayerContext> playerContextController;
    late StreamController<PlayerState> playerStateController;
    late StreamController<Capabilities> capabilitiesController;
    late StreamController<UserStatus> userStatusController;
    late StreamController<ConnectionStatus> connectionStatusController;
    late _RecordingLogger logger;
    late _FakePlaybackSdkAdapter sdkAdapter;
    late SpotifySdkPlugin plugin;

    setUp(() {
      playerContextController = StreamController<PlayerContext>.broadcast();
      playerStateController = StreamController<PlayerState>.broadcast();
      capabilitiesController = StreamController<Capabilities>.broadcast();
      userStatusController = StreamController<UserStatus>.broadcast();
      connectionStatusController =
          StreamController<ConnectionStatus>.broadcast();
      logger = _RecordingLogger();
      sdkAdapter = _FakePlaybackSdkAdapter();

      plugin = SpotifySdkPlugin(
        playerContextController,
        playerStateController,
        capabilitiesController,
        userStatusController,
        connectionStatusController,
        playbackSdkAdapter: sdkAdapter,
        logger: logger,
      );
    });

    tearDown(() async {
      plugin.close();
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
        expect(sdkAdapter.ensureLoadedCalls, equals(0));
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
          playbackSdkAdapter: sdkAdapter,
          httpClient: mockHttp,
          logger: logger,
        );
        addTearDown(webPlugin.close);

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
        expect(sdkAdapter.ensureLoadedCalls, equals(0));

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
        playbackSdkAdapter: sdkAdapter,
        logger: logger,
      )..configureAuth(authClient: customClient);
      addTearDown(webPlugin.close);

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

        final webPlugin = SpotifySdkPlugin(
          playerContextController,
          playerStateController,
          capabilitiesController,
          userStatusController,
          connectionStatusController,
          authClient: authClient,
          oauthAdapter: adapter,
          playbackSdkAdapter: sdkAdapter,
          httpClient: mockHttp,
          logger: logger,
        );
        addTearDown(webPlugin.close);

        expect(await webPlugin.isSpotifyInstalled(), isFalse);
        expect(
          await webPlugin.connectToSpotifyRemote(
            clientId: 'client_web',
            redirectUrl: 'https://example.com/callback',
            playerName: 'Browser Deck',
          ),
          isTrue,
        );
        expect(sdkAdapter.ensureLoadedCalls, equals(1));
        expect(await webPlugin.isSpotifyInstalled(), isTrue);
        expect(sdkAdapter.latestPlayer.playerName, equals('Browser Deck'));
        expect(
          await sdkAdapter.latestPlayer.getOAuthToken(),
          equals('connect_acc'),
        );
        expect(stored?.accessToken, equals('connect_acc'));

        await webPlugin.disconnect();
        expect(sdkAdapter.latestPlayer.disconnectCalls, equals(1));
        expect(clearCalls, equals(1));
        expect(stored, isNull);
      },
    );

    test(
      'disconnect, no-ops, and pure REST/library/artwork calls never load '
      'the Web Playback SDK script and forward injected httpClient',
      () async {
        final store = InMemorySpotifyTokenStore()
          ..save(
            const SpotifyToken(
              clientId: 'client_web',
              accessToken: 'rest_token',
              refreshToken: 'rest_refresh',
              expiry: 4102444800,
            ),
          );
        final requests = <http.Request>[];
        final mockHttp = MockClient((request) async {
          requests.add(request);
          if (request.url.path == '/v1/me/library/contains') {
            return http.Response(jsonEncode([true]), 200);
          }
          if (request.url.host == 'i.scdn.co') {
            return http.Response.bytes([9, 8, 7], 200);
          }
          return http.Response('', 200);
        });
        final webPlugin = SpotifySdkPlugin(
          playerContextController,
          playerStateController,
          capabilitiesController,
          userStatusController,
          connectionStatusController,
          tokenStore: store,
          playbackSdkAdapter: sdkAdapter,
          httpClient: mockHttp,
          logger: logger,
        );
        addTearDown(webPlugin.close);

        expect(await webPlugin.isSpotifyInstalled(), isFalse);
        expect(await webPlugin.getCrossFadeState(), isNull);
        await webPlugin.setPodcastPlaybackSpeed(
          podcastPlaybackSpeed: PodcastPlaybackSpeed.playbackSpeed_150,
        );
        expect(await webPlugin.getPlayerState(), isNull);

        await webPlugin.addToLibrary(spotifyUri: 'spotify:track:t1');
        final libState = await webPlugin.getLibraryState(
          spotifyUri: 'spotify:track:t1',
        );
        expect(libState?.isSaved, isTrue);
        await webPlugin.removeFromLibrary(spotifyUri: 'spotify:track:t1');

        final image = await webPlugin.getImage(
          imageUri: const ImageUri('spotify:image:hash123'),
        );
        expect(image, equals(Uint8List.fromList([9, 8, 7])));

        // Disconnecting a never-connected session must not inject
        // spotify-player.js.
        expect(await webPlugin.disconnect(), isTrue);
        expect(sdkAdapter.ensureLoadedCalls, equals(0));
        expect(
          requests.map((r) => '${r.method} ${r.url.path}').toList(),
          equals([
            'PUT /v1/me/library',
            'GET /v1/me/library/contains',
            'DELETE /v1/me/library',
            'GET /image/hash123',
          ]),
        );
      },
    );

    test('connectToSpotifyRemote uses external accessToken for REST calls and '
        'preserves PKCE auto-refresh for managed tokens', () async {
      final store = InMemorySpotifyTokenStore();
      final authClient = SpotifyAuthClient(tokenStore: store);
      addTearDown(authClient.close);
      final seenAuthHeaders = <String?>[];
      final mockHttp = MockClient((request) async {
        seenAuthHeaders.add(request.headers['Authorization']);
        return http.Response(jsonEncode({'devices': <dynamic>[]}), 200);
      });
      final webPlugin = SpotifySdkPlugin(
        playerContextController,
        playerStateController,
        capabilitiesController,
        userStatusController,
        connectionStatusController,
        authClient: authClient,
        playbackSdkAdapter: sdkAdapter,
        httpClient: mockHttp,
        logger: logger,
      );
      addTearDown(webPlugin.close);

      // 1. Truly external token (no PKCE session) flows into Connect REST
      // and Web Playback SDK, and is cleared on disconnect().
      expect(
        await webPlugin.connectToSpotifyRemote(
          clientId: 'client_web',
          redirectUrl: 'https://example.com/callback',
          accessToken: 'external_access_token',
        ),
        isTrue,
      );
      expect(
        await sdkAdapter.latestPlayer.getOAuthToken(),
        equals('external_access_token'),
      );
      await webPlugin.getAvailableDevices();
      expect(seenAuthHeaders.last, equals('Bearer external_access_token'));

      // External non-refreshable tokens surface SpotifyAuthenticationException
      // on HTTP 401 without looping.
      var external401Attempts = 0;
      final external401Plugin = SpotifySdkPlugin(
        playerContextController,
        playerStateController,
        capabilitiesController,
        userStatusController,
        connectionStatusController,
        authClient: authClient,
        playbackSdkAdapter: _FakePlaybackSdkAdapter(
          autoEmitReadyDeviceId: 'ext_dev',
        ),
        httpClient: MockClient((_) async {
          external401Attempts++;
          return http.Response(
            '{"error":{"status":401,"message":"The access token expired"}}',
            401,
          );
        }),
        logger: logger,
      );
      addTearDown(external401Plugin.close);
      await external401Plugin.connectToSpotifyRemote(
        clientId: 'client_web',
        redirectUrl: 'https://example.com/callback',
        accessToken: 'expired_external_token',
      );
      await expectLater(
        external401Plugin.getAvailableDevices,
        throwsA(
          isA<SpotifyAuthenticationException>().having(
            (e) => e.code,
            'code',
            'token_refresh_failed',
          ),
        ),
      );
      expect(external401Attempts, equals(1));

      await webPlugin.disconnect();
      await expectLater(
        webPlugin.getAvailableDevices,
        throwsA(isA<SpotifyAuthenticationException>()),
      );

      // 2. Managed PKCE token passed to connectToSpotifyRemote stays wired to
      // authClient so subsequent 1h refreshes take effect automatically.
      await authClient.saveToken(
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
      await authClient.saveToken(
        const SpotifyToken(
          clientId: 'client_web',
          accessToken: 'managed_v2_refreshed',
          refreshToken: 'refresh_2',
          expiry: 4102448400,
        ),
      );
      await webPlugin.getAvailableDevices();
      expect(seenAuthHeaders.last, equals('Bearer managed_v2_refreshed'));
    });

    test('authorize runs PKCE without loading Web SDK and emits logged-in '
        'UserStatus', () async {
      plugin.configureAuth(authClient: _FakeAuthClient());

      final userStatuses = <UserStatus>[];
      final sub = plugin.subscribeUserStatus().listen(userStatuses.add);

      final token = await plugin.authorize(
        clientId: 'client_web',
        redirectUrl: 'https://example.com/callback',
      );
      await Future<void>.delayed(Duration.zero);

      expect(token.accessToken, equals('delegated_web_token'));
      expect(sdkAdapter.ensureLoadedCalls, equals(0));
      expect(userStatuses, hasLength(1));
      expect(userStatuses.single.isLoggedIn(), isTrue);
      await sub.cancel();
    });

    test('volume, setName, Connect devices, transfer, and queue route between '
        'local browser player and remote Connect REST', () async {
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
      final localSdkAdapter = _FakePlaybackSdkAdapter(
        autoEmitReadyDeviceId: 'local_web_dev',
      );
      final webPlugin = SpotifySdkPlugin(
        playerContextController,
        playerStateController,
        capabilitiesController,
        userStatusController,
        connectionStatusController,
        authClient: authClient,
        playbackSdkAdapter: localSdkAdapter,
        httpClient: mockHttp,
        logger: logger,
      );
      addTearDown(webPlugin.close);

      // Before connecting, setName fails with SpotifyConnectionException.
      await expectLater(
        () => webPlugin.setName('New Name'),
        throwsA(isA<SpotifyConnectionException>()),
      );

      await webPlugin.connectToSpotifyRemote(
        clientId: 'client_web',
        redirectUrl: 'https://example.com/callback',
        accessToken: 'web_token',
      );

      // Emit local playback state so local playback routing becomes active.
      final state = _samplePlayerState(
        positionMs: 12000,
        isShuffling: true,
        repeatMode: SpotifyRepeatMode.context,
      );
      final context = PlayerContext(
        'Daily Mix',
        'Playlist',
        'playlist',
        'spotify:playlist:mix1',
      );
      final seenStates = <PlayerState>[];
      final seenContexts = <PlayerContext>[];
      final stateSub = webPlugin.subscribePlayerState().listen(seenStates.add);
      final contextSub = webPlugin.subscribePlayerContext().listen(
        seenContexts.add,
      );

      localSdkAdapter.latestPlayer.events.onPlayerStateChanged(state, context);
      await Future<void>.delayed(Duration.zero);

      expect(seenStates.single.track?.name, equals('Track A'));
      expect(seenContexts.single.title, equals('Daily Mix'));
      expect((await webPlugin.getPlayerState())?.playbackPosition, 12000);

      // Local playback controls forward injected httpClient + encoded
      // device_id.
      await webPlugin.toggleShuffle();
      expect(requests.last.url.path, equals('/v1/me/player/shuffle'));
      expect(requests.last.url.queryParameters['state'], equals('false'));
      expect(
        requests.last.url.queryParameters['device_id'],
        equals('local_web_dev'),
      );

      await webPlugin.toggleRepeat();
      expect(requests.last.url.path, equals('/v1/me/player/repeat'));
      expect(requests.last.url.queryParameters['state'], equals('track'));

      // Zero-quota local JS controls execute on the active browser player
      // without issuing Web API REST requests.
      final requestCountBeforeLocalControls = requests.length;
      await webPlugin.pause();
      await webPlugin.resume();
      await webPlugin.seekTo(positionedMilliseconds: 9000);
      await webPlugin.seekToRelativePosition(relativeMilliseconds: 5000);
      await webPlugin.skipNext();
      await webPlugin.skipPrevious();
      expect(requests.length, equals(requestCountBeforeLocalControls));
      expect(localSdkAdapter.latestPlayer.pauseCalls, equals(1));
      expect(localSdkAdapter.latestPlayer.resumeCalls, equals(1));
      expect(localSdkAdapter.latestPlayer.seekPositions, equals([9000, 17000]));
      expect(localSdkAdapter.latestPlayer.nextTrackCalls, equals(1));
      expect(localSdkAdapter.latestPlayer.previousTrackCalls, equals(1));

      // Local player volume uses JS interop when local playback is active.
      expect(await webPlugin.getVolume(), closeTo(0.6, 0.0001));
      await webPlugin.setVolume(0.85);
      expect(localSdkAdapter.latestPlayer.lastSetVolume, closeTo(0.85, 0.0001));

      // Targeting a remote deviceId falls back to Connect REST.
      await webPlugin.setVolume(0.45, deviceId: 'remote_1');
      expect(requests.last.url.path, equals('/v1/me/player/volume'));
      expect(
        requests.last.url.queryParameters['device_id'],
        equals('remote_1'),
      );

      // Transferring playback to a remote device deactivates local playback
      // so controls and volume fall back to spotify_sdk_web_api REST calls
      // targeting the active remote device (omitting local device_id).
      await webPlugin.transferPlayback('remote_1', play: true);
      await webPlugin.pause();
      expect(requests.last.url.path, equals('/v1/me/player/pause'));
      expect(requests.last.url.queryParameters['device_id'], isNull);
      await webPlugin.resume();
      expect(requests.last.url.path, equals('/v1/me/player/play'));
      expect(requests.last.url.queryParameters['device_id'], isNull);
      // Resuming on a remote device must NOT mark local playback active.
      expect(await webPlugin.getVolume(), closeTo(0.35, 0.0001));
      await webPlugin.seekTo(positionedMilliseconds: 22000);
      expect(requests.last.url.path, equals('/v1/me/player/seek'));
      expect(requests.last.url.queryParameters['position_ms'], equals('22000'));
      expect(requests.last.url.queryParameters['device_id'], isNull);
      await webPlugin.skipNext();
      expect(requests.last.url.path, equals('/v1/me/player/next'));
      expect(requests.last.url.queryParameters['device_id'], isNull);
      await webPlugin.skipPrevious();
      expect(requests.last.url.path, equals('/v1/me/player/previous'));
      expect(requests.last.url.queryParameters['device_id'], isNull);
      expect(await webPlugin.getVolume(), closeTo(0.35, 0.0001));
      await webPlugin.setVolume(0.5);
      expect(requests.last.url.path, equals('/v1/me/player/volume'));
      expect(requests.last.url.queryParameters['volume_percent'], '50');
      expect(requests.last.url.queryParameters['device_id'], isNull);

      // Explicit local deviceId still targets local JS player.
      await webPlugin.setVolume(0.75, deviceId: 'local_web_dev');
      expect(localSdkAdapter.latestPlayer.lastSetVolume, closeTo(0.75, 0.0001));

      // Transferring back to the local device reactivates local routing.
      await webPlugin.transferPlayback('local_web_dev', play: true);
      expect(await webPlugin.getVolume(), closeTo(0.75, 0.0001));

      // Null player_state_changed (playback moved away from browser) clears
      // cached state and falls back to Connect REST volume.
      localSdkAdapter.latestPlayer.events.onPlayerStateChanged(null, null);
      expect(await webPlugin.getPlayerState(), isNull);
      expect(await webPlugin.getVolume(), closeTo(0.35, 0.0001));

      // setName trims valid names and rejects blank names.
      await webPlugin.setName('  Browser Player  ');
      expect(
        localSdkAdapter.latestPlayer.lastSetName,
        equals('Browser Player'),
      );
      await expectLater(
        () => webPlugin.setName('   '),
        throwsA(isA<SpotifyConnectionException>()),
      );

      // Connect devices and getQueue.
      final devices = await webPlugin.getAvailableDevices();
      expect(devices.single.id, equals('remote_1'));
      final queue = await webPlugin.getQueue();
      expect(queue.queue, isEmpty);

      // Disconnecting the browser player (not_ready) tears down the active
      // player while keeping PKCE auth intact so setName throws and getVolume
      // falls back to Connect REST.
      localSdkAdapter.latestPlayer.events.onNotReady();
      expect(localSdkAdapter.latestPlayer.disconnectCalls, equals(1));
      await expectLater(
        () => webPlugin.setName('After Disconnect'),
        throwsA(isA<SpotifyConnectionException>()),
      );
      expect(await webPlugin.getVolume(), closeTo(0.35, 0.0001));

      await stateSub.cancel();
      await contextSub.cancel();
    });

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
      expect(sdkAdapter.ensureLoadedCalls, equals(0));
      expect(logger.errors, hasLength(1));
      await sub.cancel();
    });

    test('player lifecycle events (ready, not_ready, account_error, '
        'authentication_error, autoplay) drive streams and teardown', () async {
      final connections = <ConnectionStatus>[];
      final caps = <Capabilities>[];
      final statuses = <UserStatus>[];
      final connSub = plugin.subscribeConnectionStatus().listen(
        connections.add,
      );
      final capSub = plugin.subscribeCapabilities().listen(caps.add);
      final statusSub = plugin.subscribeUserStatus().listen(statuses.add);

      plugin.configureAuth(authClient: _FakeAuthClient());

      // 1. Connect -> ready emits connected, Premium capabilities, and OK.
      expect(
        await plugin.connectToSpotifyRemote(
          clientId: 'client_web',
          redirectUrl: 'https://example.com/callback',
        ),
        isTrue,
      );
      final firstPlayer = sdkAdapter.latestPlayer;

      // Browser autoplay authentication_error and playback_error log through
      // the centralized Logger without disconnecting.
      firstPlayer.events.onAuthenticationError(
        'Browser prevented autoplay of audio',
      );
      firstPlayer.events.onPlaybackError('Decoder stalled');
      expect(firstPlayer.disconnectCalls, equals(0));
      expect(
        logger.infos,
        contains('authentication_error: Browser prevented autoplay of audio'),
      );
      expect(logger.errors, contains('playback_error: Decoder stalled'));

      // 2. not_ready disconnects player and emits not-ready status.
      firstPlayer.events.onNotReady();
      expect(firstPlayer.disconnectCalls, equals(1));

      // 3. Reconnect, then account_error disconnects and marks
      // canPlayOnDemand=false.
      expect(
        await plugin.connectToSpotifyRemote(
          clientId: 'client_web',
          redirectUrl: 'https://example.com/callback',
        ),
        isTrue,
      );
      final secondPlayer = sdkAdapter.latestPlayer;
      secondPlayer.events.onAccountError('Premium required');
      expect(secondPlayer.disconnectCalls, equals(1));
      expect((await plugin.getCapabilities())?.canPlayOnDemand, isFalse);

      // 4. Reconnect, then fatal authentication_error disconnects with error.
      expect(
        await plugin.connectToSpotifyRemote(
          clientId: 'client_web',
          redirectUrl: 'https://example.com/callback',
        ),
        isTrue,
      );
      final thirdPlayer = sdkAdapter.latestPlayer;
      thirdPlayer.events.onAuthenticationError('Token expired');
      expect(thirdPlayer.disconnectCalls, equals(1));

      // 5. Explicit disconnect clears capabilities and emits Not Logged In.
      await plugin.disconnect();
      await Future<void>.delayed(Duration.zero);

      expect(
        connections
            .where((c) => !c.connected && (c.errorCode?.isNotEmpty ?? false))
            .map((c) => c.errorCode),
        equals([
          'Spotify SDK not ready',
          'Account Error',
          'Authentication Error',
        ]),
      );
      expect(
        caps.map((c) => c.canPlayOnDemand).toList(),
        equals([true, true, false, true]),
      );
      expect(
        statuses.map((s) => s.shortMessage).toList(),
        equals([
          'OK',
          'OK',
          'Account Error',
          'OK',
          'Authentication Error',
          'Not Logged In',
        ]),
      );

      await connSub.cancel();
      await capSub.cancel();
      await statusSub.cancel();
    });

    test(
      'connectToSpotifyRemote cleans up player and ignores stale ready events '
      'on timeout, and aborts early on account_error during handshake',
      () async {
        final timeoutAdapter = _FakePlaybackSdkAdapter(
          autoEmitReadyDeviceId: null,
        );
        final timeoutPlugin = SpotifySdkPlugin(
          playerContextController,
          playerStateController,
          capabilitiesController,
          userStatusController,
          connectionStatusController,
          playbackSdkAdapter: timeoutAdapter,
          playerConnectTimeout: const Duration(milliseconds: 25),
          logger: logger,
        );
        addTearDown(timeoutPlugin.close);

        final connections = <ConnectionStatus>[];
        final connSub = timeoutPlugin.subscribeConnectionStatus().listen(
          connections.add,
        );

        // 1. Timeout waiting for `ready` tears down player cleanly.
        expect(
          await timeoutPlugin.connectToSpotifyRemote(
            clientId: 'client_web',
            redirectUrl: 'https://example.com/callback',
            accessToken: 'ext_token',
          ),
          isFalse,
        );
        await Future<void>.delayed(Duration.zero);
        final timedOutPlayer = timeoutAdapter.latestPlayer;
        expect(timedOutPlayer.disconnectCalls, equals(1));
        expect(connections.last.connected, isFalse);
        expect(connections.last.errorCode, equals('Initialization Error'));

        // A late `ready` from the torn-down player must be ignored.
        final countBeforeLateReady = connections.length;
        timedOutPlayer.events.onReady('stale_dev');
        await Future<void>.delayed(Duration.zero);
        expect(connections.length, equals(countBeforeLateReady));

        // 2. Early account_error during connect aborts immediately without
        // waiting for timeout or emitting a duplicate Initialization Error.
        timeoutAdapter.onConnect = (handle) {
          unawaited(
            Future<void>.microtask(
              () => handle.events.onAccountError('Free account'),
            ),
          );
        };
        expect(
          await timeoutPlugin.connectToSpotifyRemote(
            clientId: 'client_web',
            redirectUrl: 'https://example.com/callback',
            accessToken: 'ext_token',
          ),
          isFalse,
        );
        await Future<void>.delayed(Duration.zero);
        expect(timeoutAdapter.latestPlayer.disconnectCalls, equals(1));
        expect(connections.last.errorCode, equals('Account Error'));

        await connSub.cancel();
      },
    );

    test('connectToSpotifyRemote times out stalled ensureSdkLoaded and '
        'player.connect(), and tears down on empty ready device_id', () async {
      final connections = <ConnectionStatus>[];
      final caps = <Capabilities>[];
      final statuses = <UserStatus>[];
      final connSub = plugin.subscribeConnectionStatus().listen(
        connections.add,
      );
      final capSub = plugin.subscribeCapabilities().listen(caps.add);
      final statusSub = plugin.subscribeUserStatus().listen(statuses.add);

      // 1. Stalled ensureSdkLoaded times out cleanly.
      final scriptTimeoutAdapter = _FakePlaybackSdkAdapter()
        ..ensureLoadedDelay = const Duration(milliseconds: 200);
      final scriptTimeoutPlugin = SpotifySdkPlugin(
        playerContextController,
        playerStateController,
        capabilitiesController,
        userStatusController,
        connectionStatusController,
        playbackSdkAdapter: scriptTimeoutAdapter,
        playerConnectTimeout: const Duration(milliseconds: 25),
        logger: logger,
      );
      addTearDown(scriptTimeoutPlugin.close);

      expect(
        await scriptTimeoutPlugin.connectToSpotifyRemote(
          clientId: 'client_web',
          redirectUrl: 'https://example.com/callback',
          accessToken: 'ext_token',
        ),
        isFalse,
      );
      await Future<void>.delayed(Duration.zero);
      expect(scriptTimeoutAdapter.createdPlayers, isEmpty);
      expect(connections.last.errorCode, equals('Initialization Error'));

      // 2. Stalled player.connect() times out and tears down player.
      final connectTimeoutAdapter = _FakePlaybackSdkAdapter()
        ..connectDelay = const Duration(milliseconds: 200);
      final connectTimeoutPlugin = SpotifySdkPlugin(
        playerContextController,
        playerStateController,
        capabilitiesController,
        userStatusController,
        connectionStatusController,
        playbackSdkAdapter: connectTimeoutAdapter,
        playerConnectTimeout: const Duration(milliseconds: 25),
        logger: logger,
      );
      addTearDown(connectTimeoutPlugin.close);

      expect(
        await connectTimeoutPlugin.connectToSpotifyRemote(
          clientId: 'client_web',
          redirectUrl: 'https://example.com/callback',
          accessToken: 'ext_token',
        ),
        isFalse,
      );
      await Future<void>.delayed(Duration.zero);
      expect(connectTimeoutAdapter.latestPlayer.disconnectCalls, equals(1));
      expect(connections.last.errorCode, equals('Initialization Error'));

      // 3. Empty ready device_id tears down player without emitting
      // connected/capabilities/OK.
      final emptyIdAdapter = _FakePlaybackSdkAdapter(
        autoEmitReadyDeviceId: '   ',
      );
      final emptyIdPlugin = SpotifySdkPlugin(
        playerContextController,
        playerStateController,
        capabilitiesController,
        userStatusController,
        connectionStatusController,
        playbackSdkAdapter: emptyIdAdapter,
        playerConnectTimeout: const Duration(milliseconds: 25),
        logger: logger,
      );
      addTearDown(emptyIdPlugin.close);

      final connStart = connections.length;
      expect(
        await emptyIdPlugin.connectToSpotifyRemote(
          clientId: 'client_web',
          redirectUrl: 'https://example.com/callback',
          accessToken: 'ext_token',
        ),
        isFalse,
      );
      await Future<void>.delayed(Duration.zero);
      expect(emptyIdAdapter.latestPlayer.disconnectCalls, equals(1));
      expect(connections.sublist(connStart).any((c) => c.connected), isFalse);
      expect(connections.last.errorCode, equals('Initialization Error'));
      expect(caps, isEmpty);
      expect(statuses, isEmpty);

      await connSub.cancel();
      await capSub.cancel();
      await statusSub.cancel();
    });

    test(
      'close() respects injected webApiClient ownership and stays safe after '
      'stream controllers are closed',
      () async {
        final externalWebApi = _TrackingWebApiClient();
        final localCtx = StreamController<PlayerContext>.broadcast();
        final localState = StreamController<PlayerState>.broadcast();
        final localCaps = StreamController<Capabilities>.broadcast();
        final localUser = StreamController<UserStatus>.broadcast();
        final localConn = StreamController<ConnectionStatus>.broadcast();

        final emittedUserStatuses = <UserStatus>[];
        final sub = localUser.stream.listen(emittedUserStatuses.add);

        // Closing a never-connected plugin does not emit UserStatus or close
        // an externally supplied SpotifyWebApiClient.
        final customPlugin = SpotifySdkPlugin(
          localCtx,
          localState,
          localCaps,
          localUser,
          localConn,
          // Testing legacy backwards-compatible DI parameter until v6.0.0.
          // ignore: deprecated_member_use_from_same_package
          webApiClient: externalWebApi,
          playbackSdkAdapter: sdkAdapter,
          logger: logger,
        )..close();
        await Future<void>.delayed(Duration.zero);
        expect(externalWebApi.closeCalls, equals(0));
        expect(emittedUserStatuses, isEmpty);
        await sub.cancel();

        // Calling close() after stream controllers are already closed must not
        // throw StateError.
        await localCtx.close();
        await localState.close();
        await localCaps.close();
        await localUser.close();
        await localConn.close();
        expect(customPlugin.close, returnsNormally);
        expect(externalWebApi.closeCalls, equals(0));
      },
    );

    test(
      'wraps non-HTTP transport errors from PlayerApi and LibraryApi in typed '
      'domain exceptions with preserved cause',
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

        final rootCause = http.ClientException('offline');
        final failingPlugin = SpotifySdkPlugin(
          playerContextController,
          playerStateController,
          capabilitiesController,
          userStatusController,
          connectionStatusController,
          authClient: authClient,
          playbackSdkAdapter: sdkAdapter,
          httpClient: MockClient((_) async => throw rootCause),
          logger: logger,
        );
        addTearDown(failingPlugin.close);

        await expectLater(
          failingPlugin.pause,
          throwsA(
            isA<SpotifyPlaybackException>()
                .having((e) => e.code, 'code', 'pauseError')
                .having((e) => e.cause, 'cause', same(rootCause)),
          ),
        );
        await expectLater(
          () => failingPlugin.addToLibrary(spotifyUri: 'spotify:track:1'),
          throwsA(
            isA<SpotifyLibraryException>()
                .having((e) => e.code, 'code', 'addToLibraryError')
                .having((e) => e.cause, 'cause', same(rootCause)),
          ),
        );
      },
    );

    test(
      'getQueue parses local tracks and sparse episodes with 401 refresh and '
      '429 backoff parity on default plugin wiring',
      () async {
        final store = InMemorySpotifyTokenStore()
          ..save(
            const SpotifyToken(
              clientId: 'client_web',
              accessToken: 'stale_web_token',
              refreshToken: 'web_refresh',
              expiry: 4102444800,
            ),
          );
        final delays = <Duration>[];
        var queueAttempts = 0;
        var refreshCalls = 0;

        final sharedHttp = MockClient((request) async {
          if (request.url.host == 'accounts.spotify.com' &&
              request.url.path == '/api/token') {
            refreshCalls++;
            return http.Response(
              jsonEncode({
                'access_token': 'fresh_web_token',
                'token_type': 'Bearer',
                'expires_in': 3600,
                'refresh_token': 'web_refresh_2',
              }),
              200,
            );
          }

          expect(request.url.path, equals('/v1/me/player/queue'));
          queueAttempts++;
          if (queueAttempts == 1) {
            expect(
              request.headers['Authorization'],
              equals('Bearer stale_web_token'),
            );
            return http.Response(
              '{"error":{"status":401,"message":"Token expired"}}',
              401,
            );
          }
          if (queueAttempts == 2) {
            expect(
              request.headers['Authorization'],
              equals('Bearer fresh_web_token'),
            );
            return http.Response(
              '{"error":{"status":429,"message":"Rate limited"}}',
              429,
              headers: const {'Retry-After': '1'},
            );
          }
          return http.Response(
            jsonEncode({
              'currently_playing': {
                'type': 'track',
                'is_local': true,
                'name': 'Local Web Track',
                'uri': 'spotify:local:Artist:Album:Local+Web+Track:180',
                'duration_ms': 180000,
                'album': {
                  'name': 'Local Album',
                  'uri': null,
                  'images': <dynamic>[],
                },
                'artists': [
                  {'name': 'Local Artist', 'uri': null},
                ],
              },
              'queue': [
                {
                  'type': 'episode',
                  'name': 'Sparse Web Episode',
                  'uri': 'spotify:episode:web_ep_1',
                  'duration_ms': 600000,
                  'show': {
                    'name': 'Web Podcast',
                    'uri': 'spotify:show:web_show_1',
                    'publisher': 'Podcast Publisher',
                  },
                },
              ],
            }),
            200,
          );
        });

        final authClient = SpotifyAuthClient(
          tokenStore: store,
          httpClient: sharedHttp,
        );
        addTearDown(authClient.close);

        final webPlugin = SpotifySdkPlugin(
          playerContextController,
          playerStateController,
          capabilitiesController,
          userStatusController,
          connectionStatusController,
          authClient: authClient,
          playbackSdkAdapter: sdkAdapter,
          httpClient: sharedHttp,
          retryDelay: (duration) async => delays.add(duration),
          logger: logger,
        );
        addTearDown(webPlugin.close);

        final queue = await webPlugin.getQueue();
        expect(queue.currentlyPlaying?.name, equals('Local Web Track'));
        expect(queue.currentlyPlaying?.album.name, equals('Local Album'));
        expect(queue.queue, hasLength(1));
        expect(queue.queue.single.name, equals('Sparse Web Episode'));
        expect(queue.queue.single.isEpisode, isTrue);
        expect(refreshCalls, equals(1));
        expect(queueAttempts, equals(3));
        expect(delays, equals(const [Duration(seconds: 1)]));
      },
    );
  });
}

// Legacy compatibility test double retained until v6.0.0 removal.
// ignore: deprecated_member_use_from_same_package
class _TrackingWebApiClient extends SpotifyWebApiClient {
  int closeCalls = 0;

  @override
  void close() {
    closeCalls++;
    super.close();
  }
}
