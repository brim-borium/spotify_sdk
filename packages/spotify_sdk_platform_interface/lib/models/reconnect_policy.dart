import 'dart:math' as math;

import 'package:meta/meta.dart';

/// Opt-in automatic reconnection and app-lifecycle resilience configuration for
/// Spotify App Remote sessions.
///
/// Pass an instance to `SpotifySdk.connectToSpotifyRemote(...,
/// reconnectPolicy: ...)` or `SpotifySdk.configureReconnectPolicy(...)` to
/// automatically recover from inactivity disconnects and mobile background
/// suspension using exponential backoff while failing fast on terminal errors
/// (such as iOS `Socket SO_ERROR` or a terminated Spotify app).
@immutable
class ReconnectPolicy {
  /// Creates a [ReconnectPolicy].
  ///
  /// Defaults are tuned for mobile App Remote sessions: up to 5 retry attempts
  /// with exponential backoff starting at 1 second (doubling up to 30 seconds)
  /// and automatic reconnection when the host app returns to the foreground.
  const new({
    this.enabled = true,
    this.maxRetries = 5,
    this.initialDelay = const Duration(seconds: 1),
    this.maxDelay = const Duration(seconds: 30),
    this.backoffMultiplier = 2.0,
    this.reconnectOnAppResume = true,
  }) : assert(maxRetries >= 0, 'maxRetries must be non-negative'),
       assert(backoffMultiplier >= 1.0, 'backoffMultiplier must be >= 1.0');

  /// Disabled policy (default when omitted) that never auto-reconnects.
  static const ReconnectPolicy disabled = ReconnectPolicy(
    enabled: false,
    maxRetries: 0,
    reconnectOnAppResume: false,
  );

  /// Whether automatic reconnection is enabled.
  final bool enabled;

  /// Maximum consecutive automatic reconnect attempts after a disconnect before
  /// settling into `disconnected`.
  ///
  /// Set to `0` to disable timed backoff retries while still permitting
  /// [reconnectOnAppResume] when [enabled] is `true`.
  final int maxRetries;

  /// Backoff delay before the first reconnect attempt.
  final Duration initialDelay;

  /// Upper bound on the delay between consecutive reconnect attempts.
  final Duration maxDelay;

  /// Exponential multiplier applied per attempt
  /// (`initialDelay * backoffMultiplier^(attempt - 1)`).
  final double backoffMultiplier;

  /// Whether to attempt reconnection automatically when the Flutter app
  /// resumes to the foreground after a disconnect.
  final bool reconnectOnAppResume;

  /// Computes the clamped exponential backoff delay for 1-based [attempt].
  Duration delayForAttempt(int attempt) {
    final safeInitialMs = math.max(0, initialDelay.inMilliseconds);
    final safeMaxMs = math.max(0, maxDelay.inMilliseconds);
    if (safeMaxMs == 0) {
      return Duration.zero;
    }
    if (attempt <= 1) {
      return Duration(milliseconds: math.min(safeInitialMs, safeMaxMs));
    }
    final factor = math.pow(backoffMultiplier, attempt - 1).toDouble();
    final rawMs = safeInitialMs * factor;
    if (!rawMs.isFinite || rawMs >= safeMaxMs) {
      return Duration(milliseconds: safeMaxMs);
    }
    return Duration(milliseconds: rawMs.round().clamp(0, safeMaxMs));
  }

  /// Returns a copy of this policy with the provided fields overridden.
  ReconnectPolicy copyWith({
    bool? enabled,
    int? maxRetries,
    Duration? initialDelay,
    Duration? maxDelay,
    double? backoffMultiplier,
    bool? reconnectOnAppResume,
  }) => ReconnectPolicy(
    enabled: enabled ?? this.enabled,
    maxRetries: maxRetries ?? this.maxRetries,
    initialDelay: initialDelay ?? this.initialDelay,
    maxDelay: maxDelay ?? this.maxDelay,
    backoffMultiplier: backoffMultiplier ?? this.backoffMultiplier,
    reconnectOnAppResume: reconnectOnAppResume ?? this.reconnectOnAppResume,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReconnectPolicy &&
          runtimeType == other.runtimeType &&
          enabled == other.enabled &&
          maxRetries == other.maxRetries &&
          initialDelay == other.initialDelay &&
          maxDelay == other.maxDelay &&
          backoffMultiplier == other.backoffMultiplier &&
          reconnectOnAppResume == other.reconnectOnAppResume;

  @override
  int get hashCode => Object.hash(
    enabled,
    maxRetries,
    initialDelay,
    maxDelay,
    backoffMultiplier,
    reconnectOnAppResume,
  );

  @override
  String toString() =>
      'ReconnectPolicy(enabled: $enabled, maxRetries: $maxRetries, '
      'initialDelay: $initialDelay, maxDelay: $maxDelay, '
      'backoffMultiplier: $backoffMultiplier, '
      'reconnectOnAppResume: $reconnectOnAppResume)';
}
