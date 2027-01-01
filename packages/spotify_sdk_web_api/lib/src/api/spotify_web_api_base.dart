import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:spotify_sdk_web_api/src/http/spotify_web_api_http_client.dart';
import 'package:spotify_sdk_web_api/src/pagination/spotify_cursor_page.dart';
import 'package:spotify_sdk_web_api/src/pagination/spotify_page.dart';
import 'package:spotify_sdk_web_api/src/pagination/spotify_paging_object.dart';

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

  /// Wraps a generated offset-based paging DTO (for example from
  /// `api.tracks.getUsersSavedTracks()` or `api.playlists.getPlaylistsItems()`)
  /// into a [SpotifyPage] bound to [httpClient] for lazy `next()`,
  /// `previous()`, `pages()`, and `all()` traversal.
  ///
  /// Subsequent requests automatically inherit this facade's `401`
  /// single-flight refresh, `429` backoff, and path-based error-domain
  /// inference.
  SpotifyPage<T> paginate<T>(
    SpotifyOffsetPagingObject<T> firstPage, {
    String? envelopeKey,
    bool skipNullItems = true,
  }) => SpotifyPage<T>.fromPagingObject(
    firstPage,
    client: httpClient,
    envelopeKey: envelopeKey,
    skipNullItems: skipNullItems,
  );

  /// Wraps a generated cursor-based paging DTO (for example from
  /// `api.player.getRecentlyPlayed()` or `api.users.getFollowed()`) into a
  /// [SpotifyCursorPage] bound to [httpClient] for lazy `next()`, `pages()`,
  /// and `all()` traversal.
  ///
  /// Subsequent requests automatically inherit this facade's `401`
  /// single-flight refresh, `429` backoff, and path-based error-domain
  /// inference.
  SpotifyCursorPage<T> paginateCursor<T>(
    SpotifyCursorPagingObject<T> firstPage, {
    String? envelopeKey,
    bool skipNullItems = true,
  }) => SpotifyCursorPage<T>.fromPagingObject(
    firstPage,
    client: httpClient,
    envelopeKey: envelopeKey,
    skipNullItems: skipNullItems,
  );

  /// Releases the underlying [httpClient] if it was created by this facade.
  void close() {
    if (_ownsHttpClient) {
      httpClient.close();
    }
  }
}
