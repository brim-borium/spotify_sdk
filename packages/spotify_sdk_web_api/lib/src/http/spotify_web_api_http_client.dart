import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';

/// Shared transport configuration for [SpotifyWebApiHttpClient] and Spotify
/// Web API facades (`SpotifyPersonalWebApi` and `SpotifyBusinessWebApi`).
///
/// Pass this to [SpotifyWebApiHttpClient], `SpotifyPersonalWebApi`, or
/// `SpotifyBusinessWebApi` to customize the underlying [http.Client], HTTP
/// `429` retry budgets, error-domain resolution, or error-throwing behavior.
class SpotifyWebApiClientOptions {
  /// Creates a [SpotifyWebApiClientOptions].
  ///
  /// - [inner]: Optional underlying [http.Client]. If omitted, an internal
  ///   client is created and closed when the owning client/facade is closed.
  /// - [maxRateLimitRetries]: Maximum automatic retries for short-term HTTP
  ///   `429` [SpotifyRateLimitException] responses (defaults to
  ///   [SpotifyWebApiHttpClient.defaultMaxRateLimitRetries]).
  /// - [maxRetryWait]: Maximum cumulative wait time across HTTP `429` retries
  ///   for a single request (defaults to
  ///   [SpotifyWebApiHttpClient.defaultMaxRetryWait]). If a `Retry-After` delay
  ///   would exceed this budget, the [SpotifyRateLimitException] is thrown
  ///   immediately without waiting.
  /// - [defaultRateLimitDelay]: Fallback delay when Spotify returns a
  ///   short-term HTTP `429` without a `Retry-After` header (defaults to
  ///   [SpotifyWebApiHttpClient.defaultFallbackRateLimitDelay]).
  /// - [defaultErrorDomain]: Fallback [SpotifyErrorDomain] used by
  ///   [SpotifyWebApiHttpClient.inferErrorDomain] for paths outside
  ///   `/me/player*` and `/me/library*` (defaults to
  ///   [SpotifyErrorDomain.general]).
  /// - [errorDomainResolver]: Optional per-URI resolver overriding
  ///   [SpotifyWebApiHttpClient.inferErrorDomain] when mapping HTTP errors to
  ///   [SpotifyErrorDomain].
  /// - [throwOnError]: When `true` (default), non-`429` HTTP `>= 400` responses
  ///   (including a second `401` after refresh) throw typed [SpotifyException]
  ///   instances via [SpotifyException.fromHttpResponse]. Note that
  ///   [SpotifyQuotaExceededException], exhausted [SpotifyRateLimitException],
  ///   and non-refreshable `401` errors are always thrown.
  /// - [delay]: Optional sleep implementation used for `429` backoff (defaults
  ///   to [Future.delayed]; injectable for fast deterministic unit tests).
  const new({
    this.inner,
    this.maxRateLimitRetries =
        SpotifyWebApiHttpClient.defaultMaxRateLimitRetries,
    this.maxRetryWait = SpotifyWebApiHttpClient.defaultMaxRetryWait,
    this.defaultRateLimitDelay =
        SpotifyWebApiHttpClient.defaultFallbackRateLimitDelay,
    this.defaultErrorDomain = SpotifyErrorDomain.general,
    this.errorDomainResolver,
    this.throwOnError = true,
    this.delay,
  });

  /// Optional underlying [http.Client]. If omitted, an internal client is
  /// created and closed when the owning client/facade is closed.
  final http.Client? inner;

  /// Maximum automatic retries for short-term HTTP `429` responses.
  final int maxRateLimitRetries;

  /// Maximum cumulative wait budget across HTTP `429` retries per request.
  final Duration maxRetryWait;

  /// Fallback delay when a short-term HTTP `429` response omits `Retry-After`.
  final Duration defaultRateLimitDelay;

  /// Fallback [SpotifyErrorDomain] used for paths that do not match the
  /// built-in `/me/player*` or `/me/library*` rules in
  /// [SpotifyWebApiHttpClient.inferErrorDomain].
  final SpotifyErrorDomain defaultErrorDomain;

  /// Optional per-URI resolver overriding
  /// [SpotifyWebApiHttpClient.inferErrorDomain] when selecting the
  /// [SpotifyErrorDomain] for HTTP error mapping.
  final SpotifyErrorDomain Function(Uri uri)? errorDomainResolver;

  /// Whether non-`429` HTTP `>= 400` responses (including a second `401` after
  /// refresh) throw typed [SpotifyException] instances instead of returning the
  /// raw [http.StreamedResponse].
  final bool throwOnError;

  /// Optional sleep implementation used for HTTP `429` backoff (injectable for
  /// deterministic tests).
  final Future<void> Function(Duration duration)? delay;
}

/// Pure-Dart [http.BaseClient] for calling the Spotify Web API with automatic
/// OAuth bearer injection, single-flight `401` token refresh retry, HTTP `429`
/// `Retry-After` backoff, path-based [SpotifyErrorDomain] inference, and
/// [http.AbortableRequest] cancellation propagation.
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
  /// - [options]: Shared transport configuration controlling the inner
  ///   [http.Client], HTTP `429` retry budgets, error-domain resolution,
  ///   error-throwing behavior, and backoff delay implementation.
  new({
    required this.tokenProvider,
    this.options = const SpotifyWebApiClientOptions(),
  }) : _inner = options.inner ?? http.Client(),
       _ownsInner = options.inner == null,
       _delay = options.delay ?? Future<void>.delayed {
    if (options.maxRateLimitRetries < 0) {
      throw RangeError.value(
        options.maxRateLimitRetries,
        'maxRateLimitRetries',
        'Must be non-negative.',
      );
    }
    if (options.maxRetryWait.isNegative) {
      throw ArgumentError.value(
        options.maxRetryWait,
        'maxRetryWait',
        'Must be non-negative.',
      );
    }
    if (options.defaultRateLimitDelay.isNegative) {
      throw ArgumentError.value(
        options.defaultRateLimitDelay,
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

  /// Default path-based [SpotifyErrorDomain] resolver mapping `/me/player` and
  /// `/me/player/devices` to [SpotifyErrorDomain.connection], other
  /// `/me/player/*` endpoints to [SpotifyErrorDomain.playback],
  /// `/me/library*` endpoints to [SpotifyErrorDomain.library], and all other
  /// paths to [fallback] (defaults to [SpotifyErrorDomain.general]).
  static SpotifyErrorDomain inferErrorDomain(
    Uri uri, {
    SpotifyErrorDomain fallback = SpotifyErrorDomain.general,
  }) {
    final path = uri.path;
    if (path.endsWith('/me/player') || path.endsWith('/me/player/devices')) {
      return SpotifyErrorDomain.connection;
    }
    if (path.contains('/me/player')) {
      return SpotifyErrorDomain.playback;
    }
    if (path.contains('/me/library')) {
      return SpotifyErrorDomain.library;
    }
    return fallback;
  }

  /// Resolves the effective [SpotifyErrorDomain] for [uri] using
  /// [errorDomainResolver] when set, or [inferErrorDomain] with
  /// [defaultErrorDomain] otherwise.
  SpotifyErrorDomain resolveErrorDomain(Uri uri) =>
      errorDomainResolver?.call(uri) ??
      inferErrorDomain(uri, fallback: defaultErrorDomain);

  /// Provider supplying valid OAuth bearer tokens and `forceRefresh` support.
  final SpotifyAccessTokenProvider tokenProvider;

  /// Transport configuration options active on this client.
  final SpotifyWebApiClientOptions options;

  /// Maximum number of retries performed for short-term HTTP `429` responses.
  int get maxRateLimitRetries => options.maxRateLimitRetries;

  /// Maximum cumulative wait time across HTTP `429` retries for a single
  /// request.
  Duration get maxRetryWait => options.maxRetryWait;

  /// Fallback delay when a short-term HTTP `429` response omits `Retry-After`.
  Duration get defaultRateLimitDelay => options.defaultRateLimitDelay;

  /// Fallback [SpotifyErrorDomain] used when mapping HTTP error responses for
  /// paths outside `/me/player*` and `/me/library*`.
  SpotifyErrorDomain get defaultErrorDomain => options.defaultErrorDomain;

  /// Optional per-URI resolver overriding [inferErrorDomain].
  SpotifyErrorDomain Function(Uri uri)? get errorDomainResolver =>
      options.errorDomainResolver;

  /// Whether non-`429` HTTP `>= 400` responses (including a second `401` after
  /// refresh) throw typed [SpotifyException] instances instead of returning the
  /// raw [http.StreamedResponse].
  bool get throwOnError => options.throwOnError;

  final http.Client _inner;
  final bool _ownsInner;
  final Future<void> Function(Duration duration) _delay;
  Future<String>? _inFlightRefresh;
  String? _inFlightRefreshFailedToken;
  String? _lastRefreshedFromToken;
  String? _lastRefreshedToken;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final abortTrigger = request is http.Abortable
        ? request.abortTrigger
        : null;
    var aborted = false;
    if (abortTrigger != null) {
      unawaited(
        abortTrigger.then<void>(
          (_) => aborted = true,
          onError: (Object _, StackTrace _) => aborted = true,
        ),
      );
    }

    // Buffer the incoming request once so 401 refresh and 429 backoff retries
    // can reconstruct a fresh unfinalized http.Request for every attempt.
    final byteStream = request.finalize();
    final bodyBytes = await byteStream.toBytes();
    if (aborted) {
      throw http.RequestAbortedException(request.url);
    }

    final baseHeaders = Map<String, String>.from(request.headers);
    final errorDomain = resolveErrorDomain(request.url);

    var accessToken = await _awaitOrAbort(
      _fetchAccessToken(forceRefresh: false),
      abortTrigger: abortTrigger,
      url: request.url,
    );
    var hasRetriedAuth = false;
    var rateLimitRetries = 0;
    var totalRateLimitWait = Duration.zero;

    while (true) {
      if (aborted) {
        throw http.RequestAbortedException(request.url);
      }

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
        if (aborted) {
          throw http.RequestAbortedException(request.url);
        }
        hasRetriedAuth = true;
        final failedToken = accessToken;
        final refreshedToken = await _awaitOrAbort(
          _refreshAccessToken(failedToken: failedToken),
          abortTrigger: abortTrigger,
          url: request.url,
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
        if (aborted) {
          throw http.RequestAbortedException(request.url);
        }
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
            await _awaitOrAbort(
              _delay(wait),
              abortTrigger: abortTrigger,
              url: request.url,
            );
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

  static Future<T> _awaitOrAbort<T>(
    Future<T> future, {
    required Future<void>? abortTrigger,
    required Uri url,
  }) {
    if (abortTrigger == null) {
      return future;
    }

    final completer = Completer<T>();
    unawaited(
      future.then(
        (value) {
          if (!completer.isCompleted) {
            completer.complete(value);
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!completer.isCompleted) {
            completer.completeError(error, stackTrace);
          }
        },
      ),
    );
    unawaited(
      abortTrigger.then<void>(
        (_) {
          if (!completer.isCompleted) {
            completer.completeError(http.RequestAbortedException(url));
          }
        },
        onError: (Object _, StackTrace _) {
          if (!completer.isCompleted) {
            completer.completeError(http.RequestAbortedException(url));
          }
        },
      ),
    );
    return completer.future;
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
    final http.Request clone;
    if (original case http.Abortable(:final abortTrigger)) {
      clone = http.AbortableRequest(
        original.method,
        original.url,
        abortTrigger: abortTrigger,
      );
    } else {
      clone = http.Request(original.method, original.url);
    }

    clone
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
