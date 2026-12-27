import 'package:spotify_sdk_web_api/library.dart' show LibraryApi;
import 'package:spotify_sdk_web_api/player.dart' show PlayerApi;
import 'package:spotify_sdk_web_api/src/api/spotify_web_api_base.dart';
import 'package:spotify_sdk_web_api/src/generated/personal/personal_generated_api.dart';

/// Modular Spotify Personal-tier Albums API client.
typedef AlbumsApi = AlbumsClient;

/// Modular Spotify Personal-tier Artists API client.
typedef ArtistsApi = ArtistsClient;

/// Modular Spotify Personal-tier Audiobooks API client.
typedef AudiobooksApi = AudiobooksClient;

/// Modular Spotify Personal-tier Chapters API client.
typedef ChaptersApi = ChaptersClient;

/// Modular Spotify Personal-tier Episodes API client.
typedef EpisodesApi = EpisodesClient;

/// Modular Spotify Personal-tier Playlists API client.
typedef PlaylistsApi = PlaylistsClient;

/// Modular Spotify Personal-tier Search API client.
typedef SearchApi = SearchClient;

/// Modular Spotify Personal-tier Shows API client.
typedef ShowsApi = ShowsClient;

/// Modular Spotify Personal-tier Tracks API client.
typedef TracksApi = TracksClient;

/// Modular Spotify Personal-tier Users API client.
typedef UsersApi = UsersClient;

/// First-party Spotify Web API facade scoped strictly to the **Personal**
/// developer tier (46 paths, 55 operations).
///
/// Every endpoint exposed by [SpotifyPersonalWebApi] is accessible to Personal
/// Spotify Developer apps without KYB Business verification. Business-only
/// paths (such as recommendations, audio features, browse categories, markets,
/// and legacy per-type library endpoints) are intentionally excluded so apps
/// cannot accidentally call endpoints that fail on Personal tier.
///
/// For KYB-approved Business apps, import
/// `package:spotify_sdk_web_api/business.dart` and use `SpotifyBusinessWebApi`.
///
/// Pass a `SpotifyAccessTokenProvider` (such as
/// `SpotifySdk.accessTokenProvider` or `SpotifyAuthClient`) to the default
/// constructor, or reuse an existing `SpotifyWebApiHttpClient` via
/// [SpotifyPersonalWebApi.withClient]:
///
/// ```dart
/// final api = SpotifyPersonalWebApi(
///   tokenProvider: SpotifySdk.accessTokenProvider,
/// );
/// try {
///   final devices = await api.player.getAUsersAvailableDevices();
/// } finally {
///   api.close();
/// }
/// ```
class SpotifyPersonalWebApi extends SpotifyWebApiBase {
  /// Creates a [SpotifyPersonalWebApi] backed by [tokenProvider].
  new({required super.tokenProvider, super.baseUrl, super.options});

  /// Creates a [SpotifyPersonalWebApi] backed by an externally managed
  /// [httpClient].
  new withClient(super.httpClient, {super.baseUrl}) : super.withClient();

  /// Spotify OpenAPI document version bundled in this release.
  static const String apiVersion = PersonalGeneratedApi.apiVersion;

  /// OpenAPI specification version bundled in this release.
  static const String specVersion = PersonalGeneratedApi.specVersion;

  /// Albums endpoints (`/v1/albums*`, `/v1/me/albums`).
  late final AlbumsApi albums = AlbumsApi(httpClient, baseUrl: baseUrl);

  /// Artists endpoints (`/v1/artists*`).
  late final ArtistsApi artists = ArtistsApi(httpClient, baseUrl: baseUrl);

  /// Audiobooks endpoints (`/v1/audiobooks*`, `/v1/me/audiobooks`).
  late final AudiobooksApi audiobooks = AudiobooksApi(
    httpClient,
    baseUrl: baseUrl,
  );

  /// Chapters endpoints (`/v1/chapters*`).
  late final ChaptersApi chapters = ChaptersApi(httpClient, baseUrl: baseUrl);

  /// Episodes endpoints (`/v1/episodes*`, `/v1/me/episodes`).
  late final EpisodesApi episodes = EpisodesApi(httpClient, baseUrl: baseUrl);

  /// Unified Personal library endpoints (`/v1/me/library`,
  /// `/v1/me/library/contains`).
  late final LibraryApi library = LibraryApi(httpClient, baseUrl: baseUrl);

  /// Spotify Connect & Player endpoints (`/v1/me/player/*`).
  late final PlayerApi player = PlayerApi(httpClient, baseUrl: baseUrl);

  /// Playlists endpoints (`/v1/playlists*`, `/v1/me/playlists`).
  late final PlaylistsApi playlists = PlaylistsApi(
    httpClient,
    baseUrl: baseUrl,
  );

  /// Catalog search endpoint (`/v1/search`).
  late final SearchApi search = SearchApi(httpClient, baseUrl: baseUrl);

  /// Shows endpoints (`/v1/shows*`, `/v1/me/shows`).
  late final ShowsApi shows = ShowsApi(httpClient, baseUrl: baseUrl);

  /// Tracks endpoints (`/v1/tracks*`, `/v1/me/tracks`).
  late final TracksApi tracks = TracksApi(httpClient, baseUrl: baseUrl);

  /// Current-user profile, top items, and following endpoints (`/v1/me*`).
  late final UsersApi users = UsersApi(httpClient, baseUrl: baseUrl);
}
