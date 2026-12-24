import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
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

class _FakeAuthClient extends SpotifyAuthClient {
  new() : super(tokenStore: InMemorySpotifyTokenStore());

  @override
  Future<SpotifyToken> authorize({
    required String clientId,
    required String redirectUrl,
    String? scopes,
    bool showDialog = false,
    SpotifyOAuthAdapter? adapter,
  }) async => const SpotifyToken(
    clientId: 'client_web',
    accessToken: 'delegated_web_token',
    refreshToken: 'delegated_web_refresh',
    expiry: 4102444800,
  );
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

    test('authorize validates clientId and redirectUrl', () async {
      await expectLater(
        () => plugin.authorize(clientId: '', redirectUrl: ''),
        throwsA(isA<SpotifyAuthenticationException>()),
      );
      expect(logger.errors, hasLength(1));
      expect(logger.errors.single, contains('authorize'));
    });

    test(
      'configureAuth and getValidAccessToken use configured store',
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
      },
    );

    test(
      'getAccessToken delegates to PKCE authorize without loading Web SDK',
      () async {
        plugin.configureAuth(authClient: _FakeAuthClient());

        final accessToken = await plugin.getAccessToken(
          clientId: 'client_web',
          redirectUrl: 'https://example.com/callback',
        );

        expect(accessToken, equals('delegated_web_token'));
        expect(sdkLoader.ensureLoadedCalls, equals(0));
      },
    );
  });
}
