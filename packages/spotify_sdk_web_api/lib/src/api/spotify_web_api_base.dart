import 'package:http/http.dart' as http;
import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:spotify_sdk_web_api/src/http/spotify_web_api_http_client.dart';

/// Transport configuration options used when a Spotify Web API facade creates
/// its own internal [SpotifyWebApiHttpClient].
///
/// Pass this to `SpotifyPersonalWebApi(tokenProvider: ..., options: ...)` or
/// `SpotifyBusinessWebApi(tokenProvider: ..., options: ...)`. When reusing an
/// existing [SpotifyWebApiHttpClient], use the `.withClient(httpClient)`
/// constructor instead so transport configuration is never silently ignored.
class SpotifyWebApiClientOptions {
  /// Creates a [SpotifyWebApiClientOptions].
  const new({
    this.inner,
    this.maxRateLimitRetries =
        SpotifyWebApiHttpClient.defaultMaxRateLimitRetries,
    this.maxRetryWait = SpotifyWebApiHttpClient.defaultMaxRetryWait,
    this.defaultRateLimitDelay =
        SpotifyWebApiHttpClient.defaultFallbackRateLimitDelay,
    this.errorDomainResolver,
    this.delay,
  });

  /// Optional underlying [http.Client]. If omitted, an internal client is
  /// created and closed when the facade is closed.
  final http.Client? inner;

  /// Maximum automatic retries for short-term HTTP `429` responses.
  final int maxRateLimitRetries;

  /// Maximum cumulative wait budget across HTTP `429` retries per request.
  final Duration maxRetryWait;

  /// Fallback delay when a short-term HTTP `429` response omits `Retry-After`.
  final Duration defaultRateLimitDelay;

  /// Optional per-URI resolver selecting the [SpotifyErrorDomain] for error
  /// mapping (defaults to [SpotifyWebApiBase.inferErrorDomain]).
  final SpotifyErrorDomain Function(Uri uri)? errorDomainResolver;

  /// Optional sleep implementation used for HTTP `429` backoff (injectable for
  /// deterministic tests).
  final Future<void> Function(Duration duration)? delay;
}

/// Shared base class for tier-segregated Spotify Web API facades
/// (`SpotifyPersonalWebApi` and `SpotifyBusinessWebApi`).
///
/// Manages [SpotifyWebApiHttpClient] ownership so callers can either pass a
/// [SpotifyAccessTokenProvider] (for example `SpotifySdk.accessTokenProvider`
/// or `SpotifyAuthClient`) via the default constructor or reuse an existing
/// [SpotifyWebApiHttpClient] via `.withClient`.
abstract class SpotifyWebApiBase {
  /// Constructs a [SpotifyWebApiBase] backed by [tokenProvider], creating an
  /// owned [SpotifyWebApiHttpClient] configured with [options].
  ///
  /// Call [close] when finished to release the owned [httpClient].
  new({
    required SpotifyAccessTokenProvider tokenProvider,
    Uri? baseUrl,
    SpotifyWebApiClientOptions options = const SpotifyWebApiClientOptions(),
  }) : baseUrl = baseUrl ?? SpotifyWebApiHttpClient.defaultBaseUri,
       _ownsHttpClient = true,
       httpClient = SpotifyWebApiHttpClient(
         tokenProvider: tokenProvider,
         inner: options.inner,
         maxRateLimitRetries: options.maxRateLimitRetries,
         maxRetryWait: options.maxRetryWait,
         defaultRateLimitDelay: options.defaultRateLimitDelay,
         errorDomainResolver: options.errorDomainResolver ?? inferErrorDomain,
         delay: options.delay,
       );

  /// Constructs a [SpotifyWebApiBase] backed by an externally managed
  /// [httpClient].
  ///
  /// The caller retains ownership of [httpClient]; [close] is a no-op.
  new withClient(this.httpClient, {Uri? baseUrl})
    : baseUrl = baseUrl ?? SpotifyWebApiHttpClient.defaultBaseUri,
      _ownsHttpClient = false;

  /// Default path-based [SpotifyErrorDomain] resolver mapping `/me/player` and
  /// `/me/player/devices` to [SpotifyErrorDomain.connection], other
  /// `/me/player/*` endpoints to [SpotifyErrorDomain.playback], and
  /// `/me/library*` endpoints to [SpotifyErrorDomain.library].
  static SpotifyErrorDomain inferErrorDomain(Uri uri) {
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
    return SpotifyErrorDomain.general;
  }

  /// Authenticated HTTP client used for all generated endpoint calls.
  final SpotifyWebApiHttpClient httpClient;

  /// Base Spotify Web API URI (defaults to `https://api.spotify.com/v1`).
  final Uri baseUrl;

  final bool _ownsHttpClient;

  /// Releases the underlying [httpClient] if it was created by this facade.
  void close() {
    if (_ownsHttpClient) {
      httpClient.close();
    }
  }
}
