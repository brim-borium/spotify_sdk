import 'dart:convert';

/// Domain hint used by [SpotifyException.fromHttpResponse] when mapping
/// non-specialized HTTP error responses into typed domain exceptions.
enum SpotifyErrorDomain {
  /// Authentication or OAuth token exchange/refresh errors.
  auth,

  /// Playback control or player state errors.
  playback,

  /// User library or capabilities errors.
  library,

  /// Device connection or transfer errors.
  connection,

  /// Artwork or image retrieval errors.
  image,

  /// Uncategorized general errors.
  general,
}

/// Base exception class for all Spotify SDK errors.
abstract class SpotifyException implements Exception {
  /// Constructs a [SpotifyException].
  const new(this.message, {this.code, this.details, this.cause});

  /// Factory returning [e] unchanged if it is already a [SpotifyException],
  /// translating Flutter platform/missing-plugin exceptions when encountered,
  /// or wrapping any other [Exception] in a [SpotifyGeneralException].
  factory fromException(Exception e) {
    if (e is SpotifyException) {
      return e;
    }
    final typeName = e.runtimeType.toString();
    if (typeName == 'MissingPluginException') {
      final dynamic missingPlugin = e;
      // Pure-Dart package avoids importing package:flutter/services.dart.
      // ignore: avoid_dynamic_calls
      final message = missingPlugin.message as String?;
      return SpotifyUnimplementedException(
        message ?? 'Method not implemented on this platform',
        cause: e,
      );
    }
    if (typeName == 'PlatformException') {
      // Preserve backwards compatibility for PlatformException callers.
      // ignore: deprecated_member_use_from_same_package
      return SpotifyException.fromPlatformException(e);
    }
    return SpotifyGeneralException(e.toString(), cause: e);
  }

  /// Translates a Flutter `PlatformException`-shaped object into the matching
  /// [SpotifyException] subclass.
  ///
  /// Deprecated: use `SpotifyPlatformExceptionMapper.fromPlatformException`
  /// from `spotify_sdk_platform_interface` or [SpotifyException.fromErrorCode]
  /// instead.
  // Kept for v5.x compatibility; scheduled for removal in v6.0.0 (#328).
  // ignore: remove_deprecations_in_breaking_versions
  @Deprecated(
    'Use SpotifyPlatformExceptionMapper.fromPlatformException() or '
    'SpotifyException.fromErrorCode() instead. Will be removed in v6.0.0.',
  )
  factory fromPlatformException(dynamic e) {
    if (e is SpotifyException) {
      return e;
    }
    // Pure-Dart compatibility shim reads Flutter PlatformException fields
    // without importing package:flutter/services.dart.
    // ignore: avoid_dynamic_calls
    final code = (e.code as String?) ?? 'unknown';
    // Pure-Dart compatibility shim for Flutter PlatformException.message.
    // ignore: avoid_dynamic_calls
    final message = e.message as String?;
    // Pure-Dart compatibility shim for Flutter PlatformException.details.
    // ignore: avoid_dynamic_calls
    final dynamic details = e.details;
    return SpotifyException.fromErrorCode(
      code: code,
      message: message,
      details: details,
      cause: e as Object?,
    );
  }

  /// Factory mapping a platform or SDK error [code] and optional [message]
  /// into the appropriate domain exception subtype.
  factory fromErrorCode({
    required String code,
    String? message,
    dynamic details,
    Object? cause,
  }) {
    final codeLower = code.toLowerCase();
    final msg = (message != null && message.isNotEmpty) ? message : code;

    if (codeLower.contains('notinstalled') ||
        codeLower.contains('not_installed') ||
        codeLower.contains('spotifynotinstalled') ||
        codeLower.contains('couldnotfindspotifyapp')) {
      return SpotifyNotInstalledException(
        msg,
        code: code,
        details: details,
        cause: cause,
      );
    }

    if (codeLower.contains('cancel') || codeLower == 'access_denied') {
      return SpotifyUserCancelledException(
        msg,
        code: code,
        details: details,
        cause: cause,
      );
    }

    if (codeLower.contains('quota')) {
      return SpotifyQuotaExceededException(
        msg,
        retryAfter: _parseRetryAfterFromDetails(details),
        code: code,
        details: details,
        cause: cause,
      );
    }

    if (codeLower.contains('ratelimit') ||
        codeLower.contains('rate_limit') ||
        codeLower.contains('429')) {
      return SpotifyRateLimitException(
        msg,
        retryAfter: _parseRetryAfterFromDetails(details),
        code: code,
        details: details,
        cause: cause,
      );
    }

    if (codeLower.contains('premium') ||
        codeLower.contains('account_error') ||
        codeLower == 'account error') {
      return SpotifyPremiumRequiredException(
        msg,
        code: code,
        details: details,
        cause: cause,
      );
    }

    if (codeLower.contains('auth') ||
        codeLower.contains('token') ||
        codeLower.contains('notloggedin') ||
        codeLower.contains('not_logged_in')) {
      return SpotifyAuthenticationException(
        msg,
        code: code,
        details: details,
        cause: cause,
      );
    }

    if (codeLower.contains('connecting') ||
        codeLower.contains('connection') ||
        codeLower.contains('disconnect') ||
        codeLower.contains('appremotenull') ||
        codeLower.contains('pendingoperation') ||
        codeLower.contains('not ready') ||
        codeLower.contains('so_error') ||
        codeLower.contains('econnrefused') ||
        codeLower.contains('epipe') ||
        codeLower.contains('switchtolocaldevice') ||
        codeLower.contains('remoteservice') ||
        codeLower.contains('offlinemode')) {
      return SpotifyConnectionException(
        msg,
        code: code,
        details: details,
        cause: cause,
      );
    }

    if (codeLower.contains('library') || codeLower.contains('capabilities')) {
      return SpotifyLibraryException(
        msg,
        code: code,
        details: details,
        cause: cause,
      );
    }

    if (codeLower.contains('image')) {
      return SpotifyImageException(
        msg,
        code: code,
        details: details,
        cause: cause,
      );
    }

    if (codeLower.contains('play') ||
        codeLower.contains('pause') ||
        codeLower.contains('resume') ||
        codeLower.contains('skip') ||
        codeLower.contains('seek') ||
        codeLower.contains('shuffle') ||
        codeLower.contains('repeat') ||
        codeLower.contains('queue') ||
        codeLower.contains('crossfade') ||
        codeLower.contains('content')) {
      return SpotifyPlaybackException(
        msg,
        code: code,
        details: details,
        cause: cause,
      );
    }

    if (codeLower.contains('unimplemented') ||
        codeLower.contains('unsupportedfeature') ||
        codeLower == 'channel-error') {
      return SpotifyUnimplementedException(
        msg,
        code: code,
        details: details,
        cause: cause,
      );
    }

    return SpotifyGeneralException(
      msg,
      code: code,
      details: details,
      cause: cause,
    );
  }

  /// Factory mapping a Spotify Web API or OAuth HTTP error response
  /// (`statusCode >= 400`) into the appropriate typed [SpotifyException].
  ///
  /// Handles Spotify's structured HTTP `429` responses (`Retry-After` header
  /// and `"reason": "QUOTA_EXCEEDED"`), HTTP `403` responses
  /// (`PREMIUM_REQUIRED`, allowlist, and scope errors), HTTP `401`
  /// authentication errors, and domain-scoped [domain] fallbacks.
  factory fromHttpResponse({
    required int statusCode,
    String? body,
    Map<String, String>? headers,
    SpotifyErrorDomain domain = SpotifyErrorDomain.general,
    Object? cause,
  }) {
    final parsed = _parseErrorPayload(body);
    final reason = parsed.reason;
    final reasonUpper = reason?.toUpperCase();
    final rawMessage = parsed.message;
    final retryAfter = _parseRetryAfterHeader(headers);

    final effectiveMessage = (rawMessage != null && rawMessage.isNotEmpty)
        ? rawMessage
        : 'Spotify HTTP request failed with status $statusCode';
    final msgLower = effectiveMessage.toLowerCase();

    if (statusCode == 429) {
      if (reasonUpper == 'QUOTA_EXCEEDED' || msgLower.contains('quota')) {
        return SpotifyQuotaExceededException(
          effectiveMessage,
          retryAfter: retryAfter,
          code: reason ?? 'QUOTA_EXCEEDED',
          details: body,
          cause: cause,
        );
      }
      return SpotifyRateLimitException(
        effectiveMessage,
        retryAfter: retryAfter,
        code: reason ?? 'RATE_LIMITED',
        details: body,
        cause: cause,
      );
    }

    if (statusCode == 401) {
      return SpotifyAuthenticationException(
        effectiveMessage,
        code: reason ?? 'HTTP_401',
        details: body,
        cause: cause,
      );
    }

    if (statusCode == 403) {
      if (reasonUpper == 'PREMIUM_REQUIRED' || msgLower.contains('premium')) {
        return SpotifyPremiumRequiredException(
          effectiveMessage,
          code: reason ?? 'PREMIUM_REQUIRED',
          details: body,
          cause: cause,
        );
      }
      if (reasonUpper != null && _isPlaybackRestrictionReason(reasonUpper)) {
        return SpotifyPlaybackException(
          effectiveMessage,
          code: reason,
          details: body,
          cause: cause,
        );
      }
      return SpotifyAuthenticationException(
        effectiveMessage,
        code: reason ?? 'HTTP_403',
        details: body,
        cause: cause,
      );
    }

    final errorCode = reason ?? 'HTTP_$statusCode';
    switch (domain) {
      case SpotifyErrorDomain.auth:
        return SpotifyAuthenticationException(
          effectiveMessage,
          code: errorCode,
          details: body,
          cause: cause,
        );
      case SpotifyErrorDomain.playback:
        return SpotifyPlaybackException(
          effectiveMessage,
          code: errorCode,
          details: body,
          cause: cause,
        );
      case SpotifyErrorDomain.library:
        return SpotifyLibraryException(
          effectiveMessage,
          code: errorCode,
          details: body,
          cause: cause,
        );
      case SpotifyErrorDomain.connection:
        return SpotifyConnectionException(
          effectiveMessage,
          code: errorCode,
          details: body,
          cause: cause,
        );
      case SpotifyErrorDomain.image:
        return SpotifyImageException(
          effectiveMessage,
          code: errorCode,
          details: body,
          cause: cause,
        );
      case SpotifyErrorDomain.general:
        return SpotifyGeneralException(
          effectiveMessage,
          code: errorCode,
          details: body,
          cause: cause,
        );
    }
  }

  static bool _isPlaybackRestrictionReason(String reasonUpper) {
    if (reasonUpper.endsWith('_DISALLOW')) {
      return true;
    }
    return const <String>{
      'RESTRICTION_VIOLATED',
      'DEVICE_NOT_CONTROLLABLE',
      'ALREADY_PLAYING',
      'ALREADY_PAUSED',
      'NOT_PAUSED',
      'NO_PREV_TRACK',
      'NO_NEXT_TRACK',
      'NO_SPECIFIC_TRACK',
      'NOT_PLAYING_LOCALLY',
      'NOT_PLAYING_TRACK',
      'NOT_PLAYING_CONTEXT',
      'ENDLESS_CONTEXT',
    }.contains(reasonUpper);
  }

  static ({String? message, String? reason}) _parseErrorPayload(String? body) {
    if (body == null || body.trim().isEmpty) {
      return (message: null, reason: null);
    }
    try {
      final dynamic decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final dynamic error = decoded['error'];
        if (error is Map<String, dynamic>) {
          final message = error['message']?.toString();
          final reason = error['reason']?.toString();
          return (message: message, reason: reason);
        }
        if (error is String) {
          final description = decoded['error_description']?.toString();
          return (
            message: (description != null && description.isNotEmpty)
                ? description
                : error,
            reason: error,
          );
        }
        final topMessage = decoded['message']?.toString();
        final topReason = decoded['reason']?.toString();
        if (topMessage != null || topReason != null) {
          return (message: topMessage, reason: topReason);
        }
      }
    } on FormatException {
      // Fall through to raw body string.
    }
    return (message: body.trim(), reason: null);
  }

  static Duration? _parseRetryAfterHeader(Map<String, String>? headers) {
    if (headers == null || headers.isEmpty) {
      return null;
    }
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == 'retry-after') {
        final trimmed = entry.value.trim();
        final seconds = int.tryParse(trimmed);
        if (seconds != null && seconds >= 0) {
          return Duration(seconds: seconds);
        }
        final fractionalSeconds = double.tryParse(trimmed);
        if (fractionalSeconds != null && fractionalSeconds >= 0) {
          return Duration(milliseconds: (fractionalSeconds * 1000).round());
        }
      }
    }
    return null;
  }

  static Duration? _parseRetryAfterFromDetails(dynamic details) {
    if (details is Duration) {
      return details;
    }
    if (details is int && details >= 0) {
      return Duration(seconds: details);
    }
    if (details is Map) {
      final dynamic raw = details['retryAfter'] ?? details['retry_after'];
      if (raw is Duration) {
        return raw;
      }
      if (raw is int && raw >= 0) {
        return Duration(seconds: raw);
      }
      if (raw is String) {
        final parsed = int.tryParse(raw.trim());
        if (parsed != null && parsed >= 0) {
          return Duration(seconds: parsed);
        }
      }
    }
    return null;
  }

  /// Human-readable error message describing the failure.
  final String message;

  /// Error code identifying the category or native error code.
  final String? code;

  /// Additional diagnostic details if provided by the platform.
  final dynamic details;

  /// Underlying error or cause if translated from a platform or network error.
  final Object? cause;

  @override
  String toString() {
    final buffer = StringBuffer(runtimeType.toString())..write(': $message');
    if (code != null && code!.isNotEmpty) {
      buffer.write(' (code: $code)');
    }
    if (details != null && details.toString().isNotEmpty) {
      buffer.write(' [details: $details]');
    }
    return buffer.toString();
  }
}

/// Thrown when authentication, token swap, or token refresh fails.
class SpotifyAuthenticationException extends SpotifyException {
  /// Constructs a [SpotifyAuthenticationException].
  const new(super.message, {super.code, super.details, super.cause});
}

/// Thrown when the user explicitly cancels an authorization or login flow.
class SpotifyUserCancelledException extends SpotifyException {
  /// Constructs a [SpotifyUserCancelledException].
  const new(super.message, {super.code, super.details, super.cause});
}

/// Thrown when Spotify app is not installed on the mobile host device.
class SpotifyNotInstalledException extends SpotifyException {
  /// Constructs a [SpotifyNotInstalledException].
  const new(super.message, {super.code, super.details, super.cause});
}

/// Thrown when an operation requires a Spotify Premium subscription
/// (e.g. Web Playback SDK or Connect playback control).
class SpotifyPremiumRequiredException extends SpotifyException {
  /// Constructs a [SpotifyPremiumRequiredException].
  const new(super.message, {super.code, super.details, super.cause});
}

/// Base exception for retryable Spotify throttling responses carrying an
/// optional [retryAfter] duration parsed from HTTP `Retry-After` headers.
abstract class SpotifyRetryableException extends SpotifyException {
  /// Constructs a [SpotifyRetryableException].
  const new(
    super.message, {
    this.retryAfter,
    super.code,
    super.details,
    super.cause,
  });

  /// Suggested duration to wait before retrying, parsed from `Retry-After`.
  final Duration? retryAfter;

  @override
  String toString() {
    final base = super.toString();
    if (retryAfter != null) {
      return '$base [retryAfter: ${retryAfter!.inSeconds}s]';
    }
    return base;
  }
}

/// Thrown when Spotify Web API short-term rate limits are hit (HTTP 429).
class SpotifyRateLimitException extends SpotifyRetryableException {
  /// Constructs a [SpotifyRateLimitException].
  const new(
    super.message, {
    super.retryAfter,
    super.code,
    super.details,
    super.cause,
  });
}

/// Thrown when a Spotify application's rolling quota is exhausted
/// (HTTP 429 with `"reason": "QUOTA_EXCEEDED"`).
class SpotifyQuotaExceededException extends SpotifyRetryableException {
  /// Constructs a [SpotifyQuotaExceededException].
  const new(
    super.message, {
    super.retryAfter,
    super.code,
    super.details,
    super.cause,
  });
}

/// Thrown when connecting to Spotify App Remote fails or Spotify Remote
/// is disconnected.
class SpotifyConnectionException extends SpotifyException {
  /// Constructs a [SpotifyConnectionException].
  const new(super.message, {super.code, super.details, super.cause});
}

/// Thrown when playback commands (play, pause, skip, seek, queue, repeat,
/// shuffle) fail.
class SpotifyPlaybackException extends SpotifyException {
  /// Constructs a [SpotifyPlaybackException].
  const new(super.message, {super.code, super.details, super.cause});
}

/// Thrown when user library or capability operations fail.
class SpotifyLibraryException extends SpotifyException {
  /// Constructs a [SpotifyLibraryException].
  const new(super.message, {super.code, super.details, super.cause});
}

/// Thrown when image / artwork fetching fails.
class SpotifyImageException extends SpotifyException {
  /// Constructs a [SpotifyImageException].
  const new(super.message, {super.code, super.details, super.cause});
}

/// Thrown when a method is not implemented on the current platform.
class SpotifyUnimplementedException extends SpotifyException {
  /// Constructs a [SpotifyUnimplementedException].
  const new(super.message, {super.code, super.details, super.cause});
}

/// Generic Spotify SDK exception for uncategorized errors.
class SpotifyGeneralException extends SpotifyException {
  /// Constructs a [SpotifyGeneralException].
  const new(super.message, {super.code, super.details, super.cause});
}
