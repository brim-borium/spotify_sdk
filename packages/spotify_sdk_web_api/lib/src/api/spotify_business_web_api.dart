import 'package:spotify_sdk_web_api/src/api/spotify_web_api_base.dart';
import 'package:spotify_sdk_web_api/src/generated/business/business_generated_api.dart';

/// Modular Spotify Business-tier Albums API client (includes new releases and
/// per-type album library endpoints).
typedef BusinessAlbumsApi = AlbumsClient;

/// Modular Spotify Business-tier Artists API client (includes related artists
/// and top tracks).
typedef BusinessArtistsApi = ArtistsClient;

/// Modular Spotify Business-tier Audiobooks API client.
typedef BusinessAudiobooksApi = AudiobooksClient;

/// Modular Spotify Business-tier Browse Categories API client
/// (`/v1/browse/categories*`, requires KYB Business access).
typedef BusinessCategoriesApi = CategoriesClient;

/// Modular Spotify Business-tier Chapters API client.
typedef BusinessChaptersApi = ChaptersClient;

/// Modular Spotify Business-tier Episodes API client.
typedef BusinessEpisodesApi = EpisodesClient;

/// Modular Spotify Business-tier Genres API client
/// (`/v1/recommendations/available-genre-seeds`, requires KYB Business access).
typedef BusinessGenresApi = GenresClient;

/// Modular Spotify Business-tier Library API client.
typedef BusinessLibraryApi = LibraryClient;

/// Modular Spotify Business-tier Markets API client (`/v1/markets`, requires
/// KYB Business access).
typedef BusinessMarketsApi = MarketsClient;

/// Modular Spotify Business-tier Player & Connect API client.
typedef BusinessPlayerApi = PlayerClient;

/// Modular Spotify Business-tier Playlists API client (includes featured
/// playlists, followers, and user playlists).
typedef BusinessPlaylistsApi = PlaylistsClient;

/// Modular Spotify Business-tier Search API client.
typedef BusinessSearchApi = SearchClient;

/// Modular Spotify Business-tier Shows API client.
typedef BusinessShowsApi = ShowsClient;

/// Modular Spotify Business-tier Tracks API client (includes recommendations,
/// audio features, and audio analysis).
typedef BusinessTracksApi = TracksClient;

/// Modular Spotify Business-tier Users API client (includes `/v1/users/{id}`
/// and Business-tier profile fields such as `email`, `country`, and `product`).
typedef BusinessUsersApi = UsersClient;

/// First-party Spotify Web API facade for the **Business** developer tier
/// (all 70 paths, 96 operations: every Personal endpoint plus all 24
/// Business-only paths and Business-only response schema fields).
///
/// > **Requires Spotify KYB Business Developer Tier access:**
/// > Calling Business-only endpoints (such as `/v1/browse/categories*`,
/// > `/v1/browse/featured-playlists`, `/v1/browse/new-releases`, `/v1/markets`,
/// > `/v1/recommendations*`, `/v1/audio-features*`, `/v1/audio-analysis/*`,
/// > `/v1/artists/{id}/related-artists`, `/v1/artists/{id}/top-tracks`,
/// > `/v1/users/{user_id}`, or legacy per-type library mutations) from a
/// > Personal-tier Spotify app will be rejected by Spotify with HTTP `403`.
/// >
/// > For Personal-tier apps, use `SpotifyPersonalWebApi` from
/// > `package:spotify_sdk_web_api/spotify_sdk_web_api.dart`.
class SpotifyBusinessWebApi extends SpotifyWebApiBase {
  /// Creates a [SpotifyBusinessWebApi] backed by either [tokenProvider] or
  /// [httpClient].
  new({
    super.tokenProvider,
    super.httpClient,
    super.baseUrl,
    super.inner,
    super.maxRateLimitRetries,
    super.maxRetryWait,
    super.defaultRateLimitDelay,
    super.errorDomainResolver,
    super.delay,
    super.prepareRequest,
  });

  /// Spotify OpenAPI document version bundled in this release.
  static const String apiVersion = BusinessGeneratedApi.apiVersion;

  /// OpenAPI specification version bundled in this release.
  static const String specVersion = BusinessGeneratedApi.specVersion;

  /// Business Albums endpoints (includes `/v1/browse/new-releases` and
  /// per-type album library endpoints).
  late final BusinessAlbumsApi albums = BusinessAlbumsApi(
    httpClient,
    baseUrl: baseUrl,
    prepareRequest: prepareRequest,
  );

  /// Business Artists endpoints (includes `/v1/artists/{id}/related-artists`
  /// and `/v1/artists/{id}/top-tracks`).
  late final BusinessArtistsApi artists = BusinessArtistsApi(
    httpClient,
    baseUrl: baseUrl,
    prepareRequest: prepareRequest,
  );

  /// Business Audiobooks endpoints.
  late final BusinessAudiobooksApi audiobooks = BusinessAudiobooksApi(
    httpClient,
    baseUrl: baseUrl,
    prepareRequest: prepareRequest,
  );

  /// Business-only Browse Categories endpoints (`/v1/browse/categories*`).
  late final BusinessCategoriesApi categories = BusinessCategoriesApi(
    httpClient,
    baseUrl: baseUrl,
    prepareRequest: prepareRequest,
  );

  /// Business Chapters endpoints.
  late final BusinessChaptersApi chapters = BusinessChaptersApi(
    httpClient,
    baseUrl: baseUrl,
    prepareRequest: prepareRequest,
  );

  /// Business Episodes endpoints.
  late final BusinessEpisodesApi episodes = BusinessEpisodesApi(
    httpClient,
    baseUrl: baseUrl,
    prepareRequest: prepareRequest,
  );

  /// Business-only Genres endpoint
  /// (`/v1/recommendations/available-genre-seeds`).
  late final BusinessGenresApi genres = BusinessGenresApi(
    httpClient,
    baseUrl: baseUrl,
    prepareRequest: prepareRequest,
  );

  /// Business Library endpoints.
  late final BusinessLibraryApi library = BusinessLibraryApi(
    httpClient,
    baseUrl: baseUrl,
    prepareRequest: prepareRequest,
  );

  /// Business-only Markets endpoint (`/v1/markets`).
  late final BusinessMarketsApi markets = BusinessMarketsApi(
    httpClient,
    baseUrl: baseUrl,
    prepareRequest: prepareRequest,
  );

  /// Spotify Connect & Player endpoints (`/v1/me/player/*`).
  late final BusinessPlayerApi player = BusinessPlayerApi(
    httpClient,
    baseUrl: baseUrl,
    prepareRequest: prepareRequest,
  );

  /// Business Playlists endpoints (includes `/v1/browse/featured-playlists`,
  /// `/v1/playlists/{id}/followers*`, and `/v1/users/{user_id}/playlists`).
  late final BusinessPlaylistsApi playlists = BusinessPlaylistsApi(
    httpClient,
    baseUrl: baseUrl,
    prepareRequest: prepareRequest,
  );

  /// Business Search endpoint (`/v1/search`).
  late final BusinessSearchApi search = BusinessSearchApi(
    httpClient,
    baseUrl: baseUrl,
    prepareRequest: prepareRequest,
  );

  /// Business Shows endpoints.
  late final BusinessShowsApi shows = BusinessShowsApi(
    httpClient,
    baseUrl: baseUrl,
    prepareRequest: prepareRequest,
  );

  /// Business Tracks endpoints (includes `/v1/recommendations`,
  /// `/v1/audio-features*`, `/v1/audio-analysis/{id}`, and per-type saved
  /// tracks endpoints).
  late final BusinessTracksApi tracks = BusinessTracksApi(
    httpClient,
    baseUrl: baseUrl,
    prepareRequest: prepareRequest,
  );

  /// Business Users endpoints (includes `/v1/users/{user_id}` and
  /// Business-tier user profile fields).
  late final BusinessUsersApi users = BusinessUsersApi(
    httpClient,
    baseUrl: baseUrl,
    prepareRequest: prepareRequest,
  );
}
