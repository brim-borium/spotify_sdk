import 'dart:async';

import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';

export 'package:spotify_sdk_auth/spotify_sdk_auth.dart'
    show
        BrowserSpotifyTokenStore,
        CallbackSpotifyTokenStore,
        InMemorySpotifyTokenStore,
        SpotifyToken,
        SpotifyTokenStore;

/// Interface for persisting Spotify authentication tokens on Web.
///
/// Implements [SpotifyTokenStore] from `spotify_sdk_auth` so existing web
/// storage implementations plug directly into [SpotifyAuthClient].
abstract class AuthSessionStorage implements SpotifyTokenStore {
  /// Constructs an [AuthSessionStorage].
  const new();

  /// Saves the active [token].
  void saveToken(SpotifyToken token);

  /// Loads the active token if available.
  SpotifyToken? loadToken();

  /// Clears stored token.
  void clearToken();

  @override
  FutureOr<SpotifyToken?> load() => loadToken();

  @override
  FutureOr<void> save(SpotifyToken token) {
    saveToken(token);
  }

  @override
  FutureOr<void> clear() {
    clearToken();
  }
}

/// Production implementation of [AuthSessionStorage] backed by
/// [BrowserSpotifyTokenStore] (`window.localStorage`).
class BrowserAuthStorage extends AuthSessionStorage {
  /// Creates a [BrowserAuthStorage].
  new({BrowserSpotifyTokenStore? delegate})
    : _delegate = delegate ?? const BrowserSpotifyTokenStore();

  final BrowserSpotifyTokenStore _delegate;

  @override
  void saveToken(SpotifyToken token) => _delegate.save(token);

  @override
  SpotifyToken? loadToken() => _delegate.load();

  @override
  void clearToken() => _delegate.clear();
}

/// In-memory implementation of [AuthSessionStorage] backed by
/// [InMemorySpotifyTokenStore].
class InMemoryAuthStorage extends AuthSessionStorage {
  /// Creates an [InMemoryAuthStorage].
  new({InMemorySpotifyTokenStore? delegate})
    : _delegate = delegate ?? InMemorySpotifyTokenStore();

  final InMemorySpotifyTokenStore _delegate;

  @override
  void saveToken(SpotifyToken token) => _delegate.save(token);

  @override
  SpotifyToken? loadToken() => _delegate.load();

  @override
  void clearToken() => _delegate.clear();
}
