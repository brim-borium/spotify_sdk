import 'dart:async';

import 'package:spotify_sdk_auth/src/models/spotify_token.dart';

/// Pluggable persistence interface for [SpotifyToken] storage.
///
/// Methods return [FutureOr] so synchronous stores (in-memory, browser
/// `localStorage`) and asynchronous stores (`flutter_secure_storage`, Hive,
/// SQLite) integrate without boilerplate.
abstract interface class SpotifyTokenStore {
  /// Loads the currently persisted [SpotifyToken], or `null` if none exists.
  FutureOr<SpotifyToken?> load();

  /// Persists [token], replacing any previously stored token.
  FutureOr<void> save(SpotifyToken token);

  /// Removes any stored token.
  FutureOr<void> clear();
}

/// Default in-memory [SpotifyTokenStore] implementation.
class InMemorySpotifyTokenStore implements SpotifyTokenStore {
  /// Creates an [InMemorySpotifyTokenStore], optionally seeded with
  /// [initialToken].
  new({SpotifyToken? initialToken}) : _token = initialToken;

  SpotifyToken? _token;

  @override
  SpotifyToken? load() => _token;

  @override
  void save(SpotifyToken token) {
    _token = token;
  }

  @override
  void clear() {
    _token = null;
  }
}

/// Callback-based [SpotifyTokenStore] for adapting storage backends such as
/// `flutter_secure_storage` or Hive without writing a dedicated subclass.
class CallbackSpotifyTokenStore implements SpotifyTokenStore {
  /// Creates a [CallbackSpotifyTokenStore] with `onLoad`, `onSave`, and
  /// `onClear` callbacks.
  const new({
    required this._onLoad,
    required this._onSave,
    required this._onClear,
  });

  final FutureOr<SpotifyToken?> Function() _onLoad;
  final FutureOr<void> Function(SpotifyToken token) _onSave;
  final FutureOr<void> Function() _onClear;

  @override
  FutureOr<SpotifyToken?> load() => _onLoad();

  @override
  FutureOr<void> save(SpotifyToken token) => _onSave(token);

  @override
  FutureOr<void> clear() => _onClear();
}
