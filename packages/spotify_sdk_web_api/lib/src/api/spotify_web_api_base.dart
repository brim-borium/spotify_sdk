import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:spotify_sdk_web_api/src/http/spotify_web_api_http_client.dart';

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
         options: options,
       );

  /// Constructs a [SpotifyWebApiBase] backed by an externally managed
  /// [httpClient].
  ///
  /// The caller retains ownership of [httpClient]; [close] is a no-op.
  new withClient(this.httpClient, {Uri? baseUrl})
    : baseUrl = baseUrl ?? SpotifyWebApiHttpClient.defaultBaseUri,
      _ownsHttpClient = false;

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
