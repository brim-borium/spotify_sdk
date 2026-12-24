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
  @override
  bool get isLoaded => true;

  @override
  Future<void> ensureSdkLoaded({String scriptUrl = ''}) async {}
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
    late SpotifySdkPlugin plugin;

    setUp(() {
      playerContextController = StreamController<PlayerContext>.broadcast();
      playerStateController = StreamController<PlayerState>.broadcast();
      capabilitiesController = StreamController<Capabilities>.broadcast();
      userStatusController = StreamController<UserStatus>.broadcast();
      connectionStatusController =
          StreamController<ConnectionStatus>.broadcast();
      logger = _RecordingLogger();

      plugin = SpotifySdkPlugin(
        playerContextController,
        playerStateController,
        capabilitiesController,
        userStatusController,
        connectionStatusController,
        sdkLoader: _NoopSdkLoader(),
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
  });
}
