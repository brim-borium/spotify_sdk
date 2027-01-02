import 'dart:async';
import 'dart:math' as math;

import 'package:spotify_sdk_desktop/src/connect/desktop_polling_config.dart';

/// Factory creating a one-shot [Timer], injectable for deterministic tests.
typedef DesktopTimerFactory = Timer Function(
  Duration duration,
  void Function() callback,
);

/// Result of a single adaptive playback poll cycle.
sealed class AdaptivePollOutcome {
  const new();

  /// Media is actively playing; poll at `playingInterval`.
  const factory playing() = _PlayingPollOutcome;

  /// Media is paused; slows to `pausedInterval` and backs off exponentially
  /// when [changed] is `false`.
  const factory paused({required bool changed}) = _PausedPollOutcome;

  /// No active playback (`204 No Content`); backs off from `idleInterval` up
  /// to `maxIdleInterval`.
  const factory idle() = _IdlePollOutcome;

  /// Spotify returned short-term HTTP `429`; pause until [retryAfter] (or
  /// fallback delay).
  const factory rateLimited({Duration? retryAfter}) = _RateLimitedPollOutcome;

  /// Spotify returned HTTP `429` with `QUOTA_EXCEEDED`; suspend polling to
  /// protect Personal-tier shared quotas.
  const factory quotaExceeded({Duration? retryAfter}) =
      _QuotaExceededPollOutcome;

  /// Polling should stop immediately (for example on disconnect, reconnect
  /// transition, auth failure, or `PREMIUM_REQUIRED`).
  const factory stop() = _StopPollOutcome;
}

final class _PlayingPollOutcome extends AdaptivePollOutcome {
  const new();
}

final class _PausedPollOutcome extends AdaptivePollOutcome {
  const new({required this.changed});

  final bool changed;
}

final class _IdlePollOutcome extends AdaptivePollOutcome {
  const new();
}

final class _RateLimitedPollOutcome extends AdaptivePollOutcome {
  const new({this.retryAfter});

  final Duration? retryAfter;
}

final class _QuotaExceededPollOutcome extends AdaptivePollOutcome {
  const new({this.retryAfter});

  final Duration? retryAfter;
}

final class _StopPollOutcome extends AdaptivePollOutcome {
  const new();
}

/// Intelligent adaptive scheduler for Spotify Connect playback polling.
///
/// Automatically adjusts polling intervals between active playback, paused
/// playback, idle `204` sessions, HTTP `429` rate limits, `QUOTA_EXCEEDED`
/// exhaustion, and unobserved (zero-listener) periods.
class AdaptivePlaybackPoller {
  /// Creates an [AdaptivePlaybackPoller].
  new({
    required this._config,
    required this._poll,
    required this._isObserved,
    DesktopTimerFactory? timerFactory,
  }) : _timerFactory = timerFactory ?? Timer.new;

  final DesktopPollingConfig _config;
  final Future<AdaptivePollOutcome> Function() _poll;
  final bool Function() _isObserved;
  final DesktopTimerFactory _timerFactory;

  Timer? _timer;
  Duration? _lastScheduledDelay;
  bool _running = false;
  bool _pollInFlight = false;
  bool _pausedForQuota = false;
  bool _disposed = false;
  int _unchangedPausedCount = 0;
  int _idleCount = 0;
  int _generation = 0;

  /// Whether the poller is currently started.
  bool get isRunning => _running;

  /// Whether polling is currently suspended due to `QUOTA_EXCEEDED`.
  bool get isPausedForQuota => _pausedForQuota;

  /// Most recent timer delay scheduled by this poller (useful for diagnostics
  /// and tests).
  Duration? get lastScheduledDelay => _lastScheduledDelay;

  /// Starts adaptive polling from a clean backoff baseline.
  ///
  /// When [initialDelay] is provided, schedules the first tick after that
  /// delay; otherwise uses `playingInterval` (unless unobserved and
  /// `pauseWhenUnobserved` is `true`, in which case it stays dormant until
  /// [onObservedChanged] signals listeners).
  void start({Duration? initialDelay}) {
    if (_disposed) {
      return;
    }
    _generation++;
    _running = true;
    _pausedForQuota = false;
    _unchangedPausedCount = 0;
    _idleCount = 0;
    _cancelTimer();

    if (!_shouldPollNow) {
      return;
    }
    _scheduleNext(initialDelay ?? _config.playingInterval);
  }

  /// Stops polling and cancels any pending timer.
  void stop() {
    _generation++;
    _running = false;
    _pausedForQuota = false;
    _unchangedPausedCount = 0;
    _idleCount = 0;
    _cancelTimer();
  }

  /// Updates polling dormancy when stream listeners attach or detach.
  void onObservedChanged({required bool observed}) {
    if (_disposed || !_running || !_config.pauseWhenUnobserved) {
      return;
    }
    if (!observed) {
      _cancelTimer();
      return;
    }
    if (_pausedForQuota) {
      return;
    }
    if (_timer == null && !_pollInFlight) {
      _unchangedPausedCount = 0;
      _idleCount = 0;
      _scheduleNext(Duration.zero);
    }
  }

  /// Resets paused/idle backoff and schedules a prompt refresh after a user
  /// playback mutation (such as play, pause, skip, or seek).
  void schedulePostCommandRefresh() {
    if (_disposed || !_running || !_shouldPollNow) {
      return;
    }
    _pausedForQuota = false;
    _unchangedPausedCount = 0;
    _idleCount = 0;
    _cancelTimer();
    _scheduleNext(_config.postCommandRefreshDelay);
  }

  /// Releases all timers permanently.
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    stop();
  }

  bool get _shouldPollNow =>
      !_disposed && _running && (!_config.pauseWhenUnobserved || _isObserved());

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _scheduleNext(Duration delay) {
    if (!_shouldPollNow) {
      return;
    }
    final safeDelay = delay.isNegative ? Duration.zero : delay;
    _cancelTimer();
    _lastScheduledDelay = safeDelay;
    final generation = _generation;
    _timer = _timerFactory(safeDelay, () {
      _timer = null;
      if (_disposed || !_running || generation != _generation) {
        return;
      }
      if (!_shouldPollNow) {
        return;
      }
      unawaited(_runPollCycle(generation));
    });
  }

  Future<void> _runPollCycle(int generation) async {
    if (_pollInFlight || _disposed || !_running || generation != _generation) {
      return;
    }
    _pollInFlight = true;
    final AdaptivePollOutcome outcome;
    try {
      outcome = await _poll();
    } finally {
      _pollInFlight = false;
    }

    if (_disposed || !_running || generation != _generation) {
      return;
    }
    if (!_shouldPollNow) {
      return;
    }

    switch (outcome) {
      case _PlayingPollOutcome():
        _pausedForQuota = false;
        _unchangedPausedCount = 0;
        _idleCount = 0;
        _scheduleNext(_config.playingInterval);

      case _PausedPollOutcome(:final changed):
        _pausedForQuota = false;
        _idleCount = 0;
        if (changed) {
          _unchangedPausedCount = 0;
          _scheduleNext(_config.pausedInterval);
        } else {
          final exponent = _unchangedPausedCount;
          _unchangedPausedCount++;
          _scheduleNext(
            _backedOffDelay(_config.pausedInterval, exponent: exponent),
          );
        }

      case _IdlePollOutcome():
        _pausedForQuota = false;
        _unchangedPausedCount = 0;
        final exponent = _idleCount;
        _idleCount++;
        _scheduleNext(
          _backedOffDelay(_config.idleInterval, exponent: exponent),
        );

      case _RateLimitedPollOutcome(:final retryAfter):
        final delay = (retryAfter != null && retryAfter > Duration.zero)
            ? retryAfter
            : _config.rateLimitFallbackDelay;
        _scheduleNext(delay);

      case _QuotaExceededPollOutcome(:final retryAfter):
        _pausedForQuota = true;
        _cancelTimer();
        if (retryAfter != null && retryAfter > Duration.zero) {
          final cooldown = retryAfter > _config.quotaExceededCooldown
              ? retryAfter
              : _config.quotaExceededCooldown;
          _scheduleNext(cooldown);
        }

      case _StopPollOutcome():
        stop();
    }
  }

  Duration _backedOffDelay(Duration base, {required int exponent}) {
    final baseMs = math.max(0, base.inMilliseconds);
    final maxMs = math.max(baseMs, _config.maxIdleInterval.inMilliseconds);
    if (baseMs == 0 || maxMs == 0) {
      return Duration.zero;
    }
    final factor = math.pow(2, math.min(exponent, 10)).toInt();
    final rawMs = baseMs * factor;
    return Duration(milliseconds: math.min(rawMs, maxMs));
  }
}
