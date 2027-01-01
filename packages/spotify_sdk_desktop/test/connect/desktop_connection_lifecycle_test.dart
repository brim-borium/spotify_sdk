import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotify_sdk_desktop/src/connect/desktop_connection_lifecycle.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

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

void main() {
  group('DesktopConnectionLifecycle', () {
    late List<_FakeTimer> timers;
    late StreamController<AppLifecycleState> appLifecycleController;
    late List<ConnectionStatus> statuses;
    late List<Object> errors;
    late int reconnectedCount;
    late int connectionLostCount;
    late Future<void> Function() probeHandler;

    Timer createTimer(Duration duration, void Function() callback) {
      final timer = _FakeTimer(duration, callback);
      timers.add(timer);
      return timer;
    }

    setUp(() {
      timers = <_FakeTimer>[];
      appLifecycleController = StreamController<AppLifecycleState>.broadcast();
      statuses = <ConnectionStatus>[];
      errors = <Object>[];
      reconnectedCount = 0;
      connectionLostCount = 0;
      probeHandler = () async {};
    });

    tearDown(() async {
      await appLifecycleController.close();
    });

    DesktopConnectionLifecycle buildLifecycle() {
      final lifecycle = DesktopConnectionLifecycle(
        reconnectProbe: () => probeHandler(),
        onReconnected: () => reconnectedCount++,
        onConnectionLost: () => connectionLostCount++,
        appLifecycleStream: appLifecycleController.stream,
        timerFactory: createTimer,
      );
      lifecycle.stream.listen(statuses.add, onError: errors.add);
      return lifecycle;
    }

    test(
      'emits connecting -> connected -> disconnected without policy',
      () async {
        final lifecycle = buildLifecycle();

        final gen = lifecycle.beginConnect();
        lifecycle
          ..markConnected(gen)
          ..handleTransientError(
            const SpotifyConnectionException(
              'network timeout',
              code: 'timeout',
            ),
          );
        await Future<void>.delayed(Duration.zero);

        expect(
          statuses.map((s) => s.state).toList(),
          const <SpotifyConnectionState>[
            SpotifyConnectionState.connecting,
            SpotifyConnectionState.connected,
            SpotifyConnectionState.disconnected,
          ],
        );
        expect(connectionLostCount, 1);
        expect(timers, isEmpty);

        await lifecycle.dispose();
      },
    );

    test(
      'retries with exponential backoff and recovers to connected',
      () async {
        var attempt = 0;
        probeHandler = () async {
          attempt++;
          if (attempt < 2) {
            throw const SpotifyConnectionException(
              'temporary outage',
              code: 'HTTP_503',
            );
          }
        };

        final lifecycle = buildLifecycle();
        final gen = lifecycle.beginConnect(
          reconnectPolicy: const ReconnectPolicy(
            maxRetries: 3,
            initialDelay: Duration(seconds: 2),
            maxDelay: Duration(seconds: 10),
          ),
        );
        lifecycle
          ..markConnected(gen)
          ..handleTransientError(
            const SpotifyConnectionException(
              'socket drop',
              code: 'errorConnection',
            ),
          );
        await Future<void>.delayed(Duration.zero);

        expect(timers.length, 1);
        expect(timers.last.duration, const Duration(seconds: 2));
        expect(statuses.last.state, SpotifyConnectionState.reconnecting);
        expect(statuses.last.reconnectAttempt, 1);

        // Attempt 1 fails -> schedules attempt 2 with 4s delay.
        timers.last.fire();
        await Future<void>.delayed(Duration.zero);

        expect(timers.length, 2);
        expect(timers.last.duration, const Duration(seconds: 4));
        expect(statuses.last.state, SpotifyConnectionState.reconnecting);
        expect(statuses.last.reconnectAttempt, 2);

        // Attempt 2 succeeds -> transitions back to connected.
        timers.last.fire();
        await Future<void>.delayed(Duration.zero);

        expect(statuses.last.state, SpotifyConnectionState.connected);
        expect(statuses.last.connected, isTrue);
        expect(statuses.last.reconnectAttempt, 0);
        expect(reconnectedCount, 1);

        await lifecycle.dispose();
      },
    );

    test('settles into disconnected after exhausting maxRetries', () async {
      probeHandler = () async {
        throw const SpotifyConnectionException('offline', code: 'HTTP_503');
      };

      final lifecycle = buildLifecycle();
      final gen = lifecycle.beginConnect(
        reconnectPolicy: const ReconnectPolicy(maxRetries: 2),
      );
      lifecycle
        ..markConnected(gen)
        ..handleTransientError(
          const SpotifyConnectionException('offline', code: 'HTTP_503'),
        );
      await Future<void>.delayed(Duration.zero);

      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(statuses.last.reconnectAttempt, 2);

      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(statuses.last.state, SpotifyConnectionState.disconnected);
      expect(statuses.last.reconnectAttempt, 2);

      await lifecycle.dispose();
    });

    test(
      'fails fast on permanent auth or premium errors during reconnect',
      () async {
        probeHandler = () async {
          throw const SpotifyAuthenticationException(
            'Refresh token revoked',
            code: 'invalid_grant',
          );
        };

        final lifecycle = buildLifecycle();
        final gen = lifecycle.beginConnect(
          reconnectPolicy: const ReconnectPolicy(),
        );
        lifecycle
          ..markConnected(gen)
          ..handleTransientError(
            const SpotifyConnectionException(
              'network glitch',
              code: 'HTTP_502',
            ),
          );
        await Future<void>.delayed(Duration.zero);

        timers.last.fire();
        await Future<void>.delayed(Duration.zero);

        expect(statuses.last.state, SpotifyConnectionState.disconnected);
        expect(timers.length, 1);
        expect(errors, hasLength(1));
        expect(errors.single, isA<SpotifyAuthenticationException>());

        await lifecycle.dispose();
      },
    );

    test('disabling policy cancels pending retry timer', () async {
      final lifecycle = buildLifecycle();
      final gen = lifecycle.beginConnect(
        reconnectPolicy: const ReconnectPolicy(maxRetries: 3),
      );
      lifecycle
        ..markConnected(gen)
        ..handleTransientError(
          const SpotifyConnectionException('glitch', code: 'HTTP_503'),
        );
      await Future<void>.delayed(Duration.zero);
      expect(timers.single.isActive, isTrue);

      lifecycle.configureReconnectPolicy(ReconnectPolicy.disabled);
      expect(timers.single.isActive, isFalse);

      await lifecycle.dispose();
    });

    test('app resume wakes pending backoff timer and skips after user '
        'disconnect', () async {
      final lifecycle = buildLifecycle();
      final gen = lifecycle.beginConnect(
        reconnectPolicy: const ReconnectPolicy(maxRetries: 3),
      );
      lifecycle
        ..markConnected(gen)
        ..handleTransientError(
          const SpotifyConnectionException('sleep drop', code: 'HTTP_503'),
        );
      await Future<void>.delayed(Duration.zero);
      expect(timers.single.isActive, isTrue);

      appLifecycleController.add(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);

      expect(timers.single.isActive, isFalse);
      expect(statuses.last.state, SpotifyConnectionState.connected);
      expect(reconnectedCount, 1);

      // Explicit user disconnect disables resume reconnect.
      lifecycle.markUserDisconnected();
      appLifecycleController.add(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      expect(statuses.last.state, SpotifyConnectionState.disconnected);
      expect(reconnectedCount, 1);

      await lifecycle.dispose();
    });

    test('app resume reconnects from disconnected when maxRetries is 0 and '
        'wraps non-Spotify exceptions during retry', () async {
      var probeCalls = 0;
      probeHandler = () async {
        probeCalls++;
        if (probeCalls == 1) {
          throw Exception('raw socket error');
        }
      };

      final lifecycle = buildLifecycle();
      final gen = lifecycle.beginConnect(
        reconnectPolicy: const ReconnectPolicy(maxRetries: 0),
      );
      lifecycle
        ..markConnected(gen)
        ..handleTransientError(
          const SpotifyConnectionException('drop', code: 'HTTP_503'),
        );
      await Future<void>.delayed(Duration.zero);
      expect(statuses.last.state, SpotifyConnectionState.disconnected);
      expect(timers, isEmpty);

      // First resume attempt throws raw Exception -> settles back disconnected
      appLifecycleController.add(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      expect(statuses.last.state, SpotifyConnectionState.disconnected);

      // Second resume attempt succeeds -> connected
      appLifecycleController.add(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      expect(statuses.last.state, SpotifyConnectionState.connected);
      expect(reconnectedCount, 1);

      await lifecycle.dispose();
    });
  });
}
