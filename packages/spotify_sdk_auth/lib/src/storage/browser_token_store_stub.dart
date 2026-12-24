import 'package:spotify_sdk_auth/src/models/spotify_token.dart';
import 'package:spotify_sdk_auth/src/storage/spotify_token_store.dart';

/// Non-web stub for [BrowserSpotifyTokenStore].
///
/// On web targets (JS and WASM), this class persists tokens in
/// `window.localStorage`. On non-web targets, constructing or calling it
/// throws [UnsupportedError].
class BrowserSpotifyTokenStore implements SpotifyTokenStore {
  /// Creates a [BrowserSpotifyTokenStore] using [storageKey].
  const new({this.storageKey = defaultStorageKey});

  /// Default `localStorage` key used for persisted Spotify tokens.
  static const String defaultStorageKey = 'spotify_sdk_token';

  /// Storage key used in browser `localStorage`.
  final String storageKey;

  @override
  SpotifyToken? load() {
    throw UnsupportedError(
      'BrowserSpotifyTokenStore is only available on web platforms.',
    );
  }

  @override
  void save(SpotifyToken token) {
    throw UnsupportedError(
      'BrowserSpotifyTokenStore is only available on web platforms.',
    );
  }

  @override
  void clear() {
    throw UnsupportedError(
      'BrowserSpotifyTokenStore is only available on web platforms.',
    );
  }
}
