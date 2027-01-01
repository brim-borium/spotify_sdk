import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotify_sdk_desktop/src/connect/adaptive_poller.dart';
import 'package:spotify_sdk_desktop/src/connect/desktop_polling_config.dart';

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
  group('DesktopPollingConfig', () {
    test('copyWith and equality work as expected', () {
      const defaults = DesktopPollingConfig();
      final updated = defaults.copyWith(
        playingInterval: const Duration(seconds: 5),
        pauseWhenUnobserved: false,
      );

      expect(updated.playingInterval, const Duration(seconds: 5));
      expect(updated.pauseWhenUnobserved, isFalse);
      expect(updated.pausedInterval, defaults.pausedInterval);
      expect(updated, isNot(equals(defaults)));
      expect(
        updated,
        equals(
          const DesktopPollingConfig(
            playingInterval: Duration(seconds: 5),
            pauseWhenUnobserved: false,
          ),
        ),
      );
      expect(
        updated.hashCode,
        const DesktopPollingConfig(
          playingInterval: Duration(seconds: 5),
          pauseWhenUnobserved: false,
        ).hashCode,
      );
    });
  });

  group('AdaptivePlaybackPoller', () {
    late List<_FakeTimer> timers;
    late bool observed;
    late List<AdaptivePollOutcome> outcomes;
    late int pollCount;

    Timer createTimer(Duration duration, void Function() callback) {
      final timer = _FakeTimer(duration, callback);
      timers.add(timer);
      return timer;
    }

    setUp(() {
      timers = <_FakeTimer>[];
      observed = true;
      outcomes = <AdaptivePollOutcome>[];
      pollCount = 0;
    });

    AdaptivePlaybackPoller buildPoller({
      DesktopPollingConfig config = const DesktopPollingConfig(
        postCommandRefreshDelay: Duration(milliseconds: 250),
      ),
    }) => AdaptivePlaybackPoller(
      config: config,
      poll: () async {
        pollCount++;
        return outcomes.removeAt(0);
      },
      isObserved: () => observed,
      timerFactory: createTimer,
    );

    test('polls at playingInterval while playing and backs off exponentially '
        'when paused unchanged or idle', () async {
      outcomes.addAll(const <AdaptivePollOutcome>[
        AdaptivePollOutcome.playing(),
        AdaptivePollOutcome.paused(changed: true),
        AdaptivePollOutcome.paused(changed: false),
        AdaptivePollOutcome.paused(changed: false),
        AdaptivePollOutcome.paused(changed: false),
        AdaptivePollOutcome.paused(changed: false),
        AdaptivePollOutcome.idle(),
        AdaptivePollOutcome.idle(),
        AdaptivePollOutcome.idle(),
      ]);

      final poller = buildPoller()..start();
      expect(timers.last.duration, const Duration(seconds: 3));

      // Playing -> 3s
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(timers.last.duration, const Duration(seconds: 3));

      // Paused (changed) -> 10s
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(timers.last.duration, const Duration(seconds: 10));

      // Paused (unchanged x4) -> 10s, 20s, 40s, clamped 60s
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(timers.last.duration, const Duration(seconds: 10));

      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(timers.last.duration, const Duration(seconds: 20));

      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(timers.last.duration, const Duration(seconds: 40));

      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(timers.last.duration, const Duration(seconds: 60));

      // Idle (x3) -> 20s, 40s, clamped 60s
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(timers.last.duration, const Duration(seconds: 20));

      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(timers.last.duration, const Duration(seconds: 40));

      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(timers.last.duration, const Duration(seconds: 60));

      expect(pollCount, 9);
      poller.dispose();
    });

    test('honors 429 retryAfter and fallback delay', () async {
      outcomes.addAll(const <AdaptivePollOutcome>[
        AdaptivePollOutcome.rateLimited(retryAfter: Duration(seconds: 42)),
        AdaptivePollOutcome.rateLimited(),
      ]);

      final poller = buildPoller()..start();

      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(timers.last.duration, const Duration(seconds: 42));

      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(timers.last.duration, const Duration(seconds: 15));

      poller.dispose();
    });

    test('pauses indefinitely on QUOTA_EXCEEDED without retryAfter and '
        'enforces minimum cooldown when retryAfter is present', () async {
      outcomes.addAll(const <AdaptivePollOutcome>[
        AdaptivePollOutcome.quotaExceeded(),
        AdaptivePollOutcome.quotaExceeded(retryAfter: Duration(seconds: 10)),
        AdaptivePollOutcome.quotaExceeded(retryAfter: Duration(seconds: 180)),
      ]);

      final poller = buildPoller()..start();

      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(poller.isPausedForQuota, isTrue);
      expect(timers.length, 1);

      // Post-command refresh wakes from quota pause.
      poller.schedulePostCommandRefresh();
      expect(poller.isPausedForQuota, isFalse);
      expect(timers.last.duration, const Duration(milliseconds: 250));

      // QUOTA_EXCEEDED with 10s retryAfter -> clamped up to 60s cooldown.
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(poller.isPausedForQuota, isTrue);
      expect(timers.last.duration, const Duration(seconds: 60));

      // QUOTA_EXCEEDED with 180s retryAfter -> waits full 180s.
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(timers.last.duration, const Duration(seconds: 180));

      poller.dispose();
    });

    test('pauses polling when unobserved and wakes immediately on new '
        'listener', () async {
      observed = false;
      outcomes.add(const AdaptivePollOutcome.playing());

      final poller = buildPoller()..start();
      expect(timers, isEmpty);

      observed = true;
      poller.onObservedChanged(observed: true);
      expect(timers.length, 1);
      expect(timers.last.duration, Duration.zero);

      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(pollCount, 1);
      expect(timers.last.duration, const Duration(seconds: 3));

      // Detaching listeners cancels active timer.
      final activeTimer = timers.last;
      observed = false;
      poller.onObservedChanged(observed: false);
      expect(activeTimer.isActive, isFalse);

      poller.dispose();
    });

    test('stops cleanly on AdaptivePollOutcome.stop', () async {
      outcomes.add(const AdaptivePollOutcome.stop());
      final poller = buildPoller()..start();

      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(poller.isRunning, isFalse);
      expect(timers.length, 1);

      poller.dispose();
    });
  });
}
