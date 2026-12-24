import 'dart:convert';

import 'package:spotify_sdk_auth/src/models/spotify_token.dart';
import 'package:spotify_sdk_auth/src/storage/spotify_token_store.dart';
import 'package:web/web.dart' as web;

/// Web implementation of [SpotifyTokenStore] backed by `window.localStorage`.
class BrowserSpotifyTokenStore implements SpotifyTokenStore {
  /// Creates a [BrowserSpotifyTokenStore] using [storageKey].
  const new({this.storageKey = defaultStorageKey});

  /// Default `localStorage` key used for persisted Spotify tokens.
  static const String defaultStorageKey = 'spotify_sdk_token';

  /// Storage key used in browser `localStorage`.
  final String storageKey;

  @override
  SpotifyToken? load() {
    final rawJson = web.window.localStorage.getItem(storageKey);
    if (rawJson == null || rawJson.isEmpty) {
      return null;
    }
    try {
      final dynamic decoded = jsonDecode(rawJson);
      if (decoded is Map<String, dynamic>) {
        return SpotifyToken.fromJson(decoded);
      }
      return null;
    } on Object catch (_) {
      return null;
    }
  }

  @override
  void save(SpotifyToken token) {
    web.window.localStorage.setItem(storageKey, jsonEncode(token.toJson()));
  }

  @override
  void clear() {
    web.window.localStorage.removeItem(storageKey);
  }
}
