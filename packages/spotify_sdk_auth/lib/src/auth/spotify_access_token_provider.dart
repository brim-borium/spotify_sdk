/// Minimal token-provider contract for consumers that need a valid Spotify
/// OAuth bearer access token without coupling to a specific auth flow.
///
/// Directly consumable by `spotify_sdk`, `spotify_sdk_web_api`, `dio` / `http`
/// interceptors, or `package:spotify`.
abstract interface class SpotifyAccessTokenProvider {
  /// Returns a valid Spotify access token, transparently refreshing an expired
  /// token (or forcing a single-flight refresh when [forceRefresh] is `true`).
  Future<String> getValidAccessToken({bool forceRefresh = false});
}
