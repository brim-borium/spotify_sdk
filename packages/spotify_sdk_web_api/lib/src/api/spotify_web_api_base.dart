import 'package:http/http.dart' as http;
import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:spotify_sdk_web_api/src/http/spotify_web_api_http_client.dart';

/// Callback invoked before each generated Spotify Web API HTTP request is sent.
typedef SpotifyRequestPreparer = void Function(
  http.BaseRequest request,
  Map<String, Object?> extra,
);

/// Shared base class for tier-segregated Spotify Web API facades
/// (`SpotifyPersonalWebApi` and `SpotifyBusinessWebApi`).
///
/// Manages [SpotifyWebApiHttpClient] ownership so callers can either pass a
/// [SpotifyAccessTokenProvider] (for example `SpotifySdk.accessTokenProvider`
/// or `SpotifyAuthClient`) or reuse an existing [SpotifyWebApiHttpClient].
abstract class SpotifyWebApiBase {
  /// Constructs a [SpotifyWebApiBase] backed by either [tokenProvider] or
  /// [httpClient] (exactly one must be provided).
  ///
  /// When [tokenProvider] is supplied, an internal [SpotifyWebApiHttpClient] is
  /// created and closed when [close] is called. When [httpClient] is supplied,
  /// the caller retains ownership and [close] is a no-op.
  new({
    SpotifyAccessTokenProvider? tokenProvider,
    SpotifyWebApiHttpClient? httpClient,
    Uri? baseUrl,
    http.Client? inner,
    int maxRateLimitRetries =
        SpotifyWebApiHttpClient.defaultMaxRateLimitRetries,
    Duration maxRetryWait = SpotifyWebApiHttpClient.defaultMaxRetryWait,
    Duration defaultRateLimitDelay =
        SpotifyWebApiHttpClient.defaultFallbackRateLimitDelay,
    SpotifyErrorDomain Function(Uri uri)? errorDomainResolver,
    Future<void> Function(Duration duration)? delay,
    this.prepareRequest,
  }) : baseUrl = baseUrl ?? SpotifyWebApiHttpClient.defaultBaseUri,
       _ownsHttpClient = httpClient == null,
       httpClient = _resolveHttpClient(
         tokenProvider: tokenProvider,
         httpClient: httpClient,
         inner: inner,
         maxRateLimitRetries: maxRateLimitRetries,
         maxRetryWait: maxRetryWait,
         defaultRateLimitDelay: defaultRateLimitDelay,
         errorDomainResolver: errorDomainResolver,
         delay: delay,
       );

  static SpotifyWebApiHttpClient _resolveHttpClient({
    required SpotifyAccessTokenProvider? tokenProvider,
    required SpotifyWebApiHttpClient? httpClient,
    required http.Client? inner,
    required int maxRateLimitRetries,
    required Duration maxRetryWait,
    required Duration defaultRateLimitDelay,
    required SpotifyErrorDomain Function(Uri uri)? errorDomainResolver,
    required Future<void> Function(Duration duration)? delay,
  }) {
    if (httpClient != null && tokenProvider != null) {
      throw ArgumentError(
        'Provide either tokenProvider or httpClient, not both.',
      );
    }
    if (httpClient != null) {
      return httpClient;
    }
    if (tokenProvider == null) {
      throw ArgumentError(
        'Either tokenProvider or httpClient must be provided.',
      );
    }
    return SpotifyWebApiHttpClient(
      tokenProvider: tokenProvider,
      inner: inner,
      maxRateLimitRetries: maxRateLimitRetries,
      maxRetryWait: maxRetryWait,
      defaultRateLimitDelay: defaultRateLimitDelay,
      errorDomainResolver: errorDomainResolver ?? inferErrorDomain,
      delay: delay,
    );
  }

  /// Default path-based [SpotifyErrorDomain] resolver mapping `/me/player*` to
  /// [SpotifyErrorDomain.playback] and `/me/library*` to
  /// [SpotifyErrorDomain.library].
  static SpotifyErrorDomain inferErrorDomain(Uri uri) {
    final path = uri.path;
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

  /// Optional hook invoked before each request is sent.
  final SpotifyRequestPreparer? prepareRequest;

  final bool _ownsHttpClient;

  /// Releases the underlying [httpClient] if it was created by this facade.
  void close() {
    if (_ownsHttpClient) {
      httpClient.close();
    }
  }
}
