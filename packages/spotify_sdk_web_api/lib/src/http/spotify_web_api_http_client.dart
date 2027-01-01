import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';

/// Pure-Dart [http.BaseClient] for calling the Spotify Web API with automatic
/// OAuth bearer injection, single-flight `401` token refresh retry, and HTTP
/// `429` `Retry-After` backoff.
///
/// Reuses [SpotifyAccessTokenProvider] and [SpotifyException.fromHttpResponse]
/// from `spotify_sdk_auth` so all Spotify HTTP errors map consistently without
/// duplicating error-parsing logic.
///
/// Call [close] when disposing a client that owns its inner [http.Client].
class SpotifyWebApiHttpClient extends http.BaseClient {
  /// Creates a [SpotifyWebApiHttpClient].
  ///
  /// - [tokenProvider]: Supplies valid OAuth bearer access tokens and handles
  ///   single-flight `forceRefresh: true` on HTTP `401`.
  /// - [inner]: Optional underlying [http.Client]. If omitted, an internal
  ///   client is created and closed by [close].
  /// - [maxRateLimitRetries]: Maximum number of automatic retries on short-term
  ///   HTTP `429` [SpotifyRateLimitException] responses (defaults to
  ///   [defaultMaxRateLimitRetries]).
  /// - [maxRetryWait]: Maximum cumulative wait time across HTTP `429` retries
  ///   for a single request (defaults to [defaultMaxRetryWait]). If a
  ///   `Retry-After` delay would exceed this budget, the
  ///   [SpotifyRateLimitException] is thrown immediately without waiting.
  /// - [defaultRateLimitDelay]: Fallback delay when Spotify returns a
  ///   short-term HTTP `429` without a `Retry-After` header (defaults to
  ///   [defaultFallbackRateLimitDelay]).
  /// - [defaultErrorDomain]: Fallback [SpotifyErrorDomain] passed to
  ///   [SpotifyException.fromHttpResponse] when [errorDomainResolver] is
  ///   omitted.
  /// - [errorDomainResolver]: Optional callback mapping each request [Uri] to a
  ///   [SpotifyErrorDomain].
  /// - [throwOnError]: When `true` (default), HTTP `>= 400` responses (after
  ///   any `401` refresh retry or `429` backoff) throw typed [SpotifyException]
  ///   instances via [SpotifyException.fromHttpResponse]. Note that
  ///   [SpotifyQuotaExceededException] and exhausted
  ///   [SpotifyRateLimitException] are always thrown on HTTP `429`.
  /// - [delay]: Optional sleep implementation used for `429` backoff (defaults
  ///   to [Future.delayed]; injectable for fast deterministic unit tests).
  new({
    required this.tokenProvider,
    http.Client? inner,
    this.maxRateLimitRetries = defaultMaxRateLimitRetries,
    this.maxRetryWait = defaultMaxRetryWait,
    this.defaultRateLimitDelay = defaultFallbackRateLimitDelay,
    this.defaultErrorDomain = SpotifyErrorDomain.general,
    this.errorDomainResolver,
    this.throwOnError = true,
    Future<void> Function(Duration duration)? delay,
  }) : _inner = inner ?? http.Client(),
       _ownsInner = inner == null,
       _delay = delay ?? Future<void>.delayed {
    if (maxRateLimitRetries < 0) {
      throw RangeError.value(
        maxRateLimitRetries,
        'maxRateLimitRetries',
        'Must be non-negative.',
      );
    }
    if (maxRetryWait.isNegative) {
      throw ArgumentError.value(
        maxRetryWait,
        'maxRetryWait',
        'Must be non-negative.',
      );
    }
    if (defaultRateLimitDelay.isNegative) {
      throw ArgumentError.value(
        defaultRateLimitDelay,
        'defaultRateLimitDelay',
        'Must be non-negative.',
      );
    }
  }

  /// Default base URI for the Spotify Web API v1.
  static final Uri defaultBaseUri = Uri.https('api.spotify.com', '/v1');

  /// Default maximum automatic retry attempts for short-term HTTP `429`
  /// rate-limit responses.
  static const int defaultMaxRateLimitRetries = 3;

  /// Default maximum cumulative sleep budget for HTTP `429` retries per
  /// request.
  static const Duration defaultMaxRetryWait = Duration(seconds: 30);

  /// Default delay used when an HTTP `429` response omits `Retry-After`.
  static const Duration defaultFallbackRateLimitDelay = Duration(seconds: 1);

  /// Provider supplying valid OAuth bearer tokens and `forceRefresh` support.
  final SpotifyAccessTokenProvider tokenProvider;

  /// Maximum number of retries performed for short-term HTTP `429` responses.
  final int maxRateLimitRetries;

  /// Maximum cumulative wait time across HTTP `429` retries for a single
  /// request.
  final Duration maxRetryWait;

  /// Fallback delay when a short-term HTTP `429` response omits `Retry-After`.
  final Duration defaultRateLimitDelay;

  /// Default [SpotifyErrorDomain] used when mapping HTTP error responses.
  final SpotifyErrorDomain defaultErrorDomain;

  /// Optional per-URI resolver selecting the [SpotifyErrorDomain] for error
  /// mapping.
  final SpotifyErrorDomain Function(Uri uri)? errorDomainResolver;

  /// Whether non-`429` HTTP `>= 400` responses (including a second `401` after
  /// refresh) throw typed [SpotifyException] instances instead of returning the
  /// raw [http.StreamedResponse].
  final bool throwOnError;

  final http.Client _inner;
  final bool _ownsInner;
  final Future<void> Function(Duration duration) _delay;
  Future<String>? _inFlightRefresh;
  String? _inFlightRefreshFailedToken;
  String? _lastRefreshedFromToken;
  String? _lastRefreshedToken;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    // Buffer the incoming request once so 401 refresh and 429 backoff retries
    // can reconstruct a fresh unfinalized http.Request for every attempt.
    final byteStream = request.finalize();
    final bodyBytes = await byteStream.toBytes();
    final baseHeaders = Map<String, String>.from(request.headers);
    final errorDomain =
        errorDomainResolver?.call(request.url) ?? defaultErrorDomain;

    var accessToken = await _fetchAccessToken(forceRefresh: false);
    var hasRetriedAuth = false;
    var rateLimitRetries = 0;
    var totalRateLimitWait = Duration.zero;

    while (true) {
      final attempt = _cloneRequest(
        original: request,
        baseHeaders: baseHeaders,
        bodyBytes: bodyBytes,
        accessToken: accessToken,
      );

      final response = await _inner.send(attempt);

      if (response.statusCode < 400) {
        return response;
      }

      if (response.statusCode == 401 && !hasRetriedAuth) {
        final body = await response.stream.bytesToString();
        hasRetriedAuth = true;
        final failedToken = accessToken;
        final refreshedToken = await _refreshAccessToken(
          failedToken: failedToken,
        );
        if (refreshedToken == failedToken) {
          throw SpotifyException.fromHttpResponse(
            statusCode: response.statusCode,
            body: body,
            headers: response.headers,
            domain: errorDomain,
          );
        }
        accessToken = refreshedToken;
        continue;
      }

      if (response.statusCode == 429) {
        final body = await response.stream.bytesToString();
        final error = SpotifyException.fromHttpResponse(
          statusCode: response.statusCode,
          body: body,
          headers: response.headers,
          domain: errorDomain,
        );

        // Never wait or retry when the application's rolling quota is
        // exhausted — surface SpotifyQuotaExceededException immediately.
        if (error is SpotifyQuotaExceededException) {
          throw error;
        }

        if (error is SpotifyRateLimitException) {
          final wait = error.retryAfter ?? defaultRateLimitDelay;
          final canRetry =
              rateLimitRetries < maxRateLimitRetries &&
              totalRateLimitWait + wait <= maxRetryWait;
          if (!canRetry) {
            throw error;
          }

          rateLimitRetries++;
          totalRateLimitWait += wait;
          if (wait > Duration.zero) {
            await _delay(wait);
          }
          continue;
        }

        throw error;
      }

      if (!throwOnError) {
        return response;
      }

      final body = await response.stream.bytesToString();
      throw SpotifyException.fromHttpResponse(
        statusCode: response.statusCode,
        body: body,
        headers: response.headers,
        domain: errorDomain,
      );
    }
  }

  /// Performs a client-side single-flight token refresh for [failedToken].
  ///
  /// - If another request already refreshed [failedToken] to a newer token,
  ///   reuses that token immediately without triggering a redundant refresh.
  /// - If a refresh for [failedToken] is already in flight, awaits the shared
  ///   future so concurrent `401` responses coalesce onto a single refresh.
  Future<String> _refreshAccessToken({required String failedToken}) async {
    if (_lastRefreshedFromToken == failedToken &&
        _lastRefreshedToken != null &&
        _lastRefreshedToken != failedToken) {
      return _lastRefreshedToken!;
    }

    final existing = _inFlightRefresh;
    if (existing != null) {
      final existingFailedToken = _inFlightRefreshFailedToken;
      final refreshed = await existing;
      if (existingFailedToken == failedToken || refreshed != failedToken) {
        return refreshed;
      }
    }

    final refreshFuture = _fetchAccessToken(forceRefresh: true);
    _inFlightRefresh = refreshFuture;
    _inFlightRefreshFailedToken = failedToken;
    try {
      final refreshed = await refreshFuture;
      if (refreshed != failedToken) {
        _lastRefreshedFromToken = failedToken;
        _lastRefreshedToken = refreshed;
      }
      return refreshed;
    } finally {
      if (identical(_inFlightRefresh, refreshFuture)) {
        _inFlightRefresh = null;
        _inFlightRefreshFailedToken = null;
      }
    }
  }

  Future<String> _fetchAccessToken({required bool forceRefresh}) async {
    final String rawToken;
    try {
      rawToken = await tokenProvider.getValidAccessToken(
        forceRefresh: forceRefresh,
      );
    } on SpotifyException {
      rethrow;
    } on Object catch (error) {
      throw SpotifyAuthenticationException(
        forceRefresh
            ? 'Failed to refresh Spotify access token after HTTP 401: $error'
            : 'Failed to obtain Spotify access token: $error',
        code: forceRefresh ? 'token_refresh_failed' : 'authenticationError',
        cause: error,
      );
    }

    final token = rawToken.trim();
    if (token.isEmpty) {
      throw SpotifyAuthenticationException(
        forceRefresh
            ? 'Token provider returned an empty access token on refresh.'
            : 'Token provider returned an empty access token.',
        code: forceRefresh ? 'token_refresh_failed' : 'authenticationError',
      );
    }
    return token;
  }

  static http.Request _cloneRequest({
    required http.BaseRequest original,
    required Map<String, String> baseHeaders,
    required Uint8List bodyBytes,
    required String accessToken,
  }) {
    final clone = http.Request(original.method, original.url)
      ..followRedirects = original.followRedirects
      ..maxRedirects = original.maxRedirects
      ..persistentConnection = original.persistentConnection;

    for (final entry in baseHeaders.entries) {
      final lowerKey = entry.key.toLowerCase();
      if (lowerKey == 'authorization' || lowerKey == 'content-length') {
        continue;
      }
      clone.headers[entry.key] = entry.value;
    }
    clone.headers['Authorization'] = 'Bearer $accessToken';

    if (bodyBytes.isNotEmpty) {
      clone.bodyBytes = bodyBytes;
    }

    return clone;
  }

  @override
  void close() {
    if (_ownsInner) {
      _inner.close();
    }
    super.close();
  }
}
