import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';
import 'package:spotify_sdk_platform_interface/src/generated/spotify_sdk_api.g.dart';

class _FakeTimer implements Timer {
  new(this.duration, this.callback);

  final Duration duration;
  final void Function() callback;
  bool _isActive = true;
  bool cancelled = false;

  @override
  bool get isActive => _isActive;

  @override
  int get tick => _isActive ? 0 : 1;

  @override
  void cancel() {
    _isActive = false;
    cancelled = true;
  }

  void fire() {
    if (!_isActive) {
      return;
    }
    _isActive = false;
    callback();
  }
}

class _SilentLogger extends Logger {
  final List<String> errors = [];

  @override
  void e(String message) {
    errors.add(message);
  }
}

class _FakeLifecycleHostApi extends SpotifyHostApi {
  int connectCalls = 0;
  int disconnectCalls = 0;
  int connectionStatusListenCount = 0;
  int connectionStatusCancelCount = 0;
  int playerStateListenCount = 0;
  int playerStateCancelCount = 0;

  ConnectRequestDto? lastConnectRequest;
  Future<bool> Function(ConnectRequestDto request)? onConnect;
  bool disconnectResult = true;

  StreamController<ConnectionStatusDto>? connectionStatusController;
  StreamController<PlayerStateDto>? playerStateController;

  @override
  Future<bool> connectToSpotifyRemote(ConnectRequestDto request) async {
    connectCalls++;
    lastConnectRequest = request;
    if (onConnect != null) {
      return await onConnect!(request);
    }
    return true;
  }

  @override
  Future<bool> disconnect() async {
    disconnectCalls++;
    return disconnectResult;
  }

  @override
  Stream<ConnectionStatusDto> subscribeConnectionStatus() {
    connectionStatusListenCount++;
    connectionStatusController = StreamController<ConnectionStatusDto>(
      onCancel: () {
        connectionStatusCancelCount++;
      },
    );
    return connectionStatusController!.stream;
  }

  @override
  Stream<PlayerStateDto> subscribePlayerState() {
    playerStateListenCount++;
    playerStateController = StreamController<PlayerStateDto>(
      onCancel: () {
        playerStateCancelCount++;
      },
    );
    return playerStateController!.stream;
  }
}

class _FakeAuthClient extends SpotifyAuthClient {
  new();

  String nextValidToken = 'refreshed_pkce_token';

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async =>
      nextValidToken;
}

void main() {
  group('ReconnectPolicy & ConnectionStatus models', () {
    test('ReconnectPolicy computes clamped exponential backoff delays', () {
      const policy = ReconnectPolicy(maxDelay: Duration(seconds: 10));
      expect(policy.delayForAttempt(1), equals(const Duration(seconds: 1)));
      expect(policy.delayForAttempt(2), equals(const Duration(seconds: 2)));
      expect(policy.delayForAttempt(3), equals(const Duration(seconds: 4)));
      expect(policy.delayForAttempt(4), equals(const Duration(seconds: 8)));
      expect(policy.delayForAttempt(5), equals(const Duration(seconds: 10)));
      expect(ReconnectPolicy.disabled.enabled, isFalse);
      expect(ReconnectPolicy.disabled.maxRetries, equals(0));
      expect(ReconnectPolicy.disabled.reconnectOnAppResume, isFalse);
      expect(
        policy.copyWith(maxRetries: 2, reconnectOnAppResume: false).maxRetries,
        equals(2),
      );
    });

    test('ConnectionStatus defaults and JSON roundtrip preserve state', () {
      final legacyConnected = ConnectionStatus.fromJson(const {
        'connected': true,
        'message': 'OK',
      });
      expect(legacyConnected.state, equals(SpotifyConnectionState.connected));
      expect(legacyConnected.reconnectAttempt, equals(0));

      final legacyDisconnected = ConnectionStatus.fromJson(const {
        'connected': false,
      });
      expect(
        legacyDisconnected.state,
        equals(SpotifyConnectionState.disconnected),
      );

      final reconnecting = ConnectionStatus(
        'Reconnecting...',
        'SpotifyDisconnectedException',
        'idle timeout',
        connected: false,
        state: SpotifyConnectionState.reconnecting,
        reconnectAttempt: 3,
      );
      final encoded = reconnecting.toJson();
      expect(encoded['state'], equals('reconnecting'));
      expect(encoded['reconnect_attempt'], equals(3));

      final decoded = ConnectionStatus.fromJson(encoded);
      expect(decoded.state, equals(SpotifyConnectionState.reconnecting));
      expect(decoded.reconnectAttempt, equals(3));
      expect(decoded.connected, isFalse);
      expect(decoded.hasError(), isTrue);
    });
  });

  group('AppRemoteLifecycleManager via PigeonSpotifySdk', () {
    late _FakeLifecycleHostApi fakeApi;
    late _SilentLogger logger;
    late StreamController<AppLifecycleState> lifecycleController;
    late List<_FakeTimer> timers;
    late PigeonSpotifySdk sdk;

    setUp(() {
      fakeApi = _FakeLifecycleHostApi();
      logger = _SilentLogger();
      lifecycleController = StreamController<AppLifecycleState>.broadcast();
      timers = <_FakeTimer>[];
      sdk = PigeonSpotifySdk(
        api: fakeApi,
        logger: logger,
        random: math.Random(1),
        appLifecycleStream: lifecycleController.stream,
        reconnectTimerFactory: (duration, callback) {
          final timer = _FakeTimer(duration, callback);
          timers.add(timer);
          return timer;
        },
      );
    });

    tearDown(() async {
      await sdk.dispose();
      await lifecycleController.close();
    });

    test('opt-in disabled by default emits connecting -> connected -> '
        'disconnected without retrying', () async {
      final events = <ConnectionStatus>[];
      final sub = sdk.subscribeConnectionStatus().listen(events.add);

      final ok = await sdk.connectToSpotifyRemote(
        clientId: 'cid',
        redirectUrl: 'app://cb',
      );
      expect(ok, isTrue);

      fakeApi.connectionStatusController!.add(
        ConnectionStatusDto(
          connected: false,
          message: 'Idle timeout',
          errorCode: 'SpotifyDisconnectedException',
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        events.map((e) => e.state).toList(),
        equals([
          SpotifyConnectionState.connecting,
          SpotifyConnectionState.connected,
          SpotifyConnectionState.disconnected,
        ]),
      );
      expect(timers, isEmpty);
      expect(fakeApi.connectCalls, equals(1));
      await sub.cancel();
    });

    test('auto-reconnects with exponential backoff and emits deterministic '
        'connecting -> connected -> reconnecting -> connected states without '
        'leaking subscriptions', () async {
      final events = <ConnectionStatus>[];
      final connSub = sdk.subscribeConnectionStatus().listen(events.add);
      final playerSub = sdk.subscribePlayerState().listen((_) {});

      var attemptNum = 0;
      fakeApi.onConnect = (request) async {
        attemptNum++;
        if (attemptNum == 1) {
          return true;
        }
        if (attemptNum == 2 || attemptNum == 3) {
          throw PlatformException(
            code: 'errorConnection',
            message: 'Temporary IPC error',
          );
        }
        return true;
      };

      await sdk.connectToSpotifyRemote(
        clientId: 'cid',
        redirectUrl: 'app://cb',
        reconnectPolicy: const ReconnectPolicy(
          maxRetries: 4,
          maxDelay: Duration(seconds: 10),
        ),
      );

      // Trigger unexpected disconnect after 10 min idle.
      fakeApi.connectionStatusController!.add(
        ConnectionStatusDto(
          connected: false,
          message: 'Disconnected by Spotify',
          errorCode: 'SpotifyDisconnectedException',
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(timers, hasLength(1));
      expect(timers[0].duration, equals(const Duration(seconds: 1)));

      // Attempt 1 fails -> schedules attempt 2 at 2s.
      timers[0].fire();
      await Future<void>.delayed(Duration.zero);
      expect(timers, hasLength(2));
      expect(timers[1].duration, equals(const Duration(seconds: 2)));

      // Attempt 2 fails -> schedules attempt 3 at 4s.
      timers[1].fire();
      await Future<void>.delayed(Duration.zero);
      expect(timers, hasLength(3));
      expect(timers[2].duration, equals(const Duration(seconds: 4)));

      // Attempt 3 succeeds -> transitions cleanly back to connected.
      timers[2].fire();
      await Future<void>.delayed(Duration.zero);

      expect(
        events.map((e) => (e.state, e.reconnectAttempt)).toList(),
        equals([
          (SpotifyConnectionState.connecting, 0),
          (SpotifyConnectionState.connected, 0),
          (SpotifyConnectionState.reconnecting, 1),
          (SpotifyConnectionState.reconnecting, 2),
          (SpotifyConnectionState.reconnecting, 3),
          (SpotifyConnectionState.connected, 0),
        ]),
      );

      // Zero duplicate native subscriptions across reconnect cycles.
      expect(fakeApi.connectionStatusListenCount, equals(1));
      expect(fakeApi.playerStateListenCount, equals(1));

      await connSub.cancel();
      await playerSub.cancel();
    });

    test(
      'exhausting maxRetries settles into disconnected and stops looping',
      () async {
        final events = <ConnectionStatus>[];
        final sub = sdk.subscribeConnectionStatus().listen(events.add);

        var allowConnect = true;
        fakeApi.onConnect = (_) async {
          if (allowConnect) {
            return true;
          }
          throw PlatformException(
            code: 'errorConnection',
            message: 'Transient failure',
          );
        };

        await sdk.connectToSpotifyRemote(
          clientId: 'cid',
          redirectUrl: 'app://cb',
          reconnectPolicy: const ReconnectPolicy(
            maxRetries: 2,
            initialDelay: Duration(milliseconds: 500),
          ),
        );

        allowConnect = false;
        fakeApi.connectionStatusController!.add(
          ConnectionStatusDto(
            connected: false,
            errorCode: 'SpotifyDisconnectedException',
          ),
        );
        await Future<void>.delayed(Duration.zero);

        // Attempt 1 (500ms) -> fails -> schedules attempt 2 (1000ms).
        timers[0].fire();
        await Future<void>.delayed(Duration.zero);
        expect(timers[1].duration, equals(const Duration(seconds: 1)));

        // Attempt 2 -> fails -> exhausts maxRetries and emits disconnected.
        timers[1].fire();
        await Future<void>.delayed(Duration.zero);

        expect(timers, hasLength(2));
        expect(
          events.map((e) => (e.state, e.reconnectAttempt)).toList(),
          equals([
            (SpotifyConnectionState.connecting, 0),
            (SpotifyConnectionState.connected, 0),
            (SpotifyConnectionState.reconnecting, 1),
            (SpotifyConnectionState.reconnecting, 2),
            (SpotifyConnectionState.disconnected, 2),
          ]),
        );
        await sub.cancel();
      },
    );

    test(
      'fails fast with typed SpotifyConnectionException on iOS Socket SO_ERROR '
      'without looping retries',
      () async {
        final events = <ConnectionStatus>[];
        final sub = sdk.subscribeConnectionStatus().listen(events.add);

        // Case 1: Initial connect fails with raw iOS Socket SO_ERROR code.
        fakeApi.onConnect = (_) async {
          throw PlatformException(
            code: '-1000',
            message: 'Stream error: Socket SO_ERROR (61 Connection refused)',
          );
        };

        await expectLater(
          () => sdk.connectToSpotifyRemote(
            clientId: 'cid',
            redirectUrl: 'app://cb',
            reconnectPolicy: const ReconnectPolicy(),
          ),
          throwsA(
            isA<SpotifyConnectionException>().having(
              (e) => e.code,
              'code',
              equals('spotifyConnectionTerminated'),
            ),
          ),
        );
        expect(timers, isEmpty);

        // Case 2: Connected session drops with terminal iOS socket error ->
        // fails fast directly to disconnected with zero retry timers.
        events.clear();
        fakeApi.onConnect = (_) async => true;
        await sdk.connectToSpotifyRemote(
          clientId: 'cid',
          redirectUrl: 'app://cb',
          reconnectPolicy: const ReconnectPolicy(),
        );
        fakeApi.connectionStatusController!.add(
          ConnectionStatusDto(
            connected: false,
            message: 'Connection refused (Socket SO_ERROR)',
            errorCode: 'spotifyConnectionTerminated',
            errorDetails: 'NSPOSIXErrorDomain (61): Connection refused',
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(timers, isEmpty);
        expect(events.last.state, equals(SpotifyConnectionState.disconnected));
        expect(events.last.errorCode, equals('spotifyConnectionTerminated'));

        // Case 3: Transient disconnect starts retry 1, which hits terminated
        // Spotify app -> fails fast immediately without scheduling retry 2.
        events.clear();
        var calls = 0;
        fakeApi.onConnect = (_) async {
          calls++;
          if (calls == 1) {
            return true;
          }
          throw PlatformException(
            code: 'spotifyConnectionTerminated',
            message: 'Spotify app terminated (Socket SO_ERROR)',
          );
        };
        await sdk.connectToSpotifyRemote(
          clientId: 'cid',
          redirectUrl: 'app://cb',
          reconnectPolicy: const ReconnectPolicy(),
        );
        fakeApi.connectionStatusController!.add(
          ConnectionStatusDto(
            connected: false,
            errorCode: 'SpotifyDisconnectedException',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(timers, hasLength(1));

        timers[0].fire();
        await Future<void>.delayed(Duration.zero);

        expect(timers, hasLength(1));
        expect(events.last.state, equals(SpotifyConnectionState.disconnected));
        expect(events.last.errorCode, equals('spotifyConnectionTerminated'));

        await sub.cancel();
      },
    );

    test('reconnectOnAppResume recovers after disconnect or wakes sleeping '
        'backoff timer, and respects explicit disconnect()', () async {
      final events = <ConnectionStatus>[];
      final sub = sdk.subscribeConnectionStatus().listen(events.add);

      await sdk.connectToSpotifyRemote(
        clientId: 'cid',
        redirectUrl: 'app://cb',
        reconnectPolicy: const ReconnectPolicy(maxRetries: 0),
      );

      // Disconnect with maxRetries=0 settles to disconnected until resume.
      fakeApi.connectionStatusController!.add(
        ConnectionStatusDto(
          connected: false,
          errorCode: 'SpotifyDisconnectedException',
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(events.last.state, equals(SpotifyConnectionState.disconnected));
      expect(fakeApi.connectCalls, equals(1));

      // App resumes -> triggers reconnect cleanly.
      lifecycleController.add(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      expect(fakeApi.connectCalls, equals(2));
      expect(events.last.state, equals(SpotifyConnectionState.connected));

      // Explicit disconnect cancels resume reconnection.
      await sdk.disconnect();
      await Future<void>.delayed(Duration.zero);
      lifecycleController.add(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      expect(fakeApi.connectCalls, equals(2));

      await sub.cancel();
    });

    test('app resume wakes an active backoff timer immediately and refreshes '
        'PKCE access token on reconnect', () async {
      final fakeAuth = _FakeAuthClient();
      final authedSdk = PigeonSpotifySdk(
        api: fakeApi,
        authClient: fakeAuth,
        logger: logger,
        appLifecycleStream: lifecycleController.stream,
        reconnectTimerFactory: (duration, callback) {
          final timer = _FakeTimer(duration, callback);
          timers.add(timer);
          return timer;
        },
      );
      addTearDown(authedSdk.dispose);

      await authedSdk.connectToSpotifyRemote(
        clientId: 'cid',
        redirectUrl: 'app://cb',
        accessToken: 'initial_token',
        reconnectPolicy: const ReconnectPolicy(
          initialDelay: Duration(seconds: 15),
        ),
      );

      fakeApi.connectionStatusController!.add(
        ConnectionStatusDto(
          connected: false,
          errorCode: 'SpotifyDisconnectedException',
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(timers, hasLength(1));
      expect(timers[0].cancelled, isFalse);

      // Resuming cancels the 15s backoff timer and reconnects immediately
      // using the refreshed PKCE access token.
      lifecycleController.add(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);

      expect(timers[0].cancelled, isTrue);
      expect(fakeApi.connectCalls, equals(2));
      expect(
        fakeApi.lastConnectRequest?.accessToken,
        equals('refreshed_pkce_token'),
      );
    });

    test(
      'configureReconnectPolicy(disabled) cancels pending backoff timer',
      () async {
        await sdk.connectToSpotifyRemote(
          clientId: 'cid',
          redirectUrl: 'app://cb',
          reconnectPolicy: const ReconnectPolicy(),
        );

        fakeApi.connectionStatusController!.add(
          ConnectionStatusDto(
            connected: false,
            errorCode: 'SpotifyDisconnectedException',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(timers, hasLength(1));
        expect(timers[0].cancelled, isFalse);

        sdk.configureReconnectPolicy(ReconnectPolicy.disabled);
        expect(timers[0].cancelled, isTrue);

        // Even if the timer callback were somehow invoked, no connect occurs.
        timers[0].fire();
        await Future<void>.delayed(Duration.zero);
        expect(fakeApi.connectCalls, equals(1));
      },
    );
  });
}
