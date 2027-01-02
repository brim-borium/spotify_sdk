import 'package:meta/meta.dart';

/// Configuration for adaptive Spotify Connect playback state polling on
/// desktop platforms.
///
/// Defaults are tuned to stay comfortably within Spotify Personal-tier shared
/// rolling quotas while keeping active playback responsive:
/// - [playingInterval]: polls every 3s while actively playing.
/// - [pausedInterval]: slows to 10s when paused, backing off exponentially on
///   unchanged snapshots up to [maxIdleInterval] (60s).
/// - [idleInterval]: starts at 20s on `204 No Content` (no active device),
///   backing off up to [maxIdleInterval].
/// - [pauseWhenUnobserved]: pauses background polling completely when no
///   `subscribePlayerState()` or `subscribePlayerContext()` listeners are
///   attached.
@immutable
class DesktopPollingConfig {
  /// Creates a [DesktopPollingConfig].
  const new({
    this.playingInterval = const Duration(seconds: 3),
    this.pausedInterval = const Duration(seconds: 10),
    this.idleInterval = const Duration(seconds: 20),
    this.maxIdleInterval = const Duration(seconds: 60),
    this.postCommandRefreshDelay = const Duration(milliseconds: 300),
    this.rateLimitFallbackDelay = const Duration(seconds: 15),
    this.quotaExceededCooldown = const Duration(seconds: 60),
    this.pauseWhenUnobserved = true,
  });

  /// Polling interval while media is actively playing.
  final Duration playingInterval;

  /// Initial polling interval when media is paused.
  final Duration pausedInterval;

  /// Initial polling interval when Spotify returns `204 No Content` (no active
  /// playback session).
  final Duration idleInterval;

  /// Upper bound for exponential backoff during prolonged paused or idle
  /// periods.
  final Duration maxIdleInterval;

  /// Short delay before refreshing playback state after a user-initiated
  /// playback control command so Spotify Connect reflects the mutation.
  final Duration postCommandRefreshDelay;

  /// Fallback cooldown when Spotify returns HTTP `429` without a `Retry-After`
  /// header.
  final Duration rateLimitFallbackDelay;

  /// Minimum cooldown applied when Spotify returns HTTP `429` with
  /// `"reason": "QUOTA_EXCEEDED"` and an explicit `Retry-After` header.
  final Duration quotaExceededCooldown;

  /// Whether to suspend periodic background polling whenever neither
  /// `subscribePlayerState()` nor `subscribePlayerContext()` has active
  /// listeners.
  final bool pauseWhenUnobserved;

  /// Returns a copy of this configuration with selected fields overridden.
  DesktopPollingConfig copyWith({
    Duration? playingInterval,
    Duration? pausedInterval,
    Duration? idleInterval,
    Duration? maxIdleInterval,
    Duration? postCommandRefreshDelay,
    Duration? rateLimitFallbackDelay,
    Duration? quotaExceededCooldown,
    bool? pauseWhenUnobserved,
  }) => DesktopPollingConfig(
    playingInterval: playingInterval ?? this.playingInterval,
    pausedInterval: pausedInterval ?? this.pausedInterval,
    idleInterval: idleInterval ?? this.idleInterval,
    maxIdleInterval: maxIdleInterval ?? this.maxIdleInterval,
    postCommandRefreshDelay:
        postCommandRefreshDelay ?? this.postCommandRefreshDelay,
    rateLimitFallbackDelay:
        rateLimitFallbackDelay ?? this.rateLimitFallbackDelay,
    quotaExceededCooldown: quotaExceededCooldown ?? this.quotaExceededCooldown,
    pauseWhenUnobserved: pauseWhenUnobserved ?? this.pauseWhenUnobserved,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DesktopPollingConfig &&
          other.playingInterval == playingInterval &&
          other.pausedInterval == pausedInterval &&
          other.idleInterval == idleInterval &&
          other.maxIdleInterval == maxIdleInterval &&
          other.postCommandRefreshDelay == postCommandRefreshDelay &&
          other.rateLimitFallbackDelay == rateLimitFallbackDelay &&
          other.quotaExceededCooldown == quotaExceededCooldown &&
          other.pauseWhenUnobserved == pauseWhenUnobserved;

  @override
  int get hashCode => Object.hash(
    playingInterval,
    pausedInterval,
    idleInterval,
    maxIdleInterval,
    postCommandRefreshDelay,
    rateLimitFallbackDelay,
    quotaExceededCooldown,
    pauseWhenUnobserved,
  );
}
