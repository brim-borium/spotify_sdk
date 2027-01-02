import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

/// Manages desktop PKCE authentication, external access tokens, and race-free
/// token-swap authorization on behalf of `ConnectDesktopDriver`.
class ConnectAuthSession implements SpotifyAccessTokenProvider {
  /// Creates a [ConnectAuthSession].
  new({
    required this._oauthAdapter,
    required this._httpClient,
    required this._defaultScopes,
    required this._onAuthorized,
    required this._onCleared,
    SpotifyAuthClient? authClient,
    SpotifyTokenStore? tokenStore,
  }) : _ownsAuthClient = authClient == null {
    _authClient = authClient ?? _createAuthClient(tokenStore: tokenStore);
  }

  final SpotifyOAuthAdapter _oauthAdapter;
  final http.Client _httpClient;
  final String _defaultScopes;
  final void Function(String detail) _onAuthorized;
  final void Function(String detail) _onCleared;

  late SpotifyAuthClient _authClient;
  bool _ownsAuthClient;
  String? _externalAccessToken;

  SpotifyAuthClient _createAuthClient({
    SpotifyTokenStore? tokenStore,
    String? tokenSwapUrl,
  }) => SpotifyAuthClient(
    tokenStore: tokenStore,
    oauthAdapter: _oauthAdapter,
    httpClient: _httpClient,
    tokenSwapUrl: tokenSwapUrl,
  );

  /// Replaces the backing [SpotifyTokenStore] or [SpotifyAuthClient].
  void configureAuth({
    SpotifyTokenStore? tokenStore,
    SpotifyAuthClient? authClient,
  }) {
    _externalAccessToken = null;
    if (_ownsAuthClient) {
      _authClient.close();
    }
    if (authClient != null) {
      _authClient = authClient;
      _ownsAuthClient = false;
    } else {
      _authClient = _createAuthClient(tokenStore: tokenStore);
      _ownsAuthClient = true;
    }
  }

  /// Clears only the transient externally supplied access token without
  /// touching persisted PKCE tokens.
  void clearExternalAccessToken() {
    _externalAccessToken = null;
  }

  /// Resolves credentials for `connectToSpotifyRemote()`, reusing a stored
  /// PKCE session when available or invoking [authorize] otherwise.
  Future<void> prepareForConnect({
    required String clientId,
    required String redirectUrl,
    String? scope,
    String? accessToken,
  }) async {
    final trimmedExternalToken = accessToken?.trim();
    if (trimmedExternalToken != null && trimmedExternalToken.isNotEmpty) {
      final isManaged = await _authClient.matchesStoredAccessToken(
        trimmedExternalToken,
      );
      _externalAccessToken = isManaged ? null : trimmedExternalToken;
      return;
    }

    _externalAccessToken = null;
    final hasStoredSession = await _tryReuseStoredSession();
    if (!hasStoredSession) {
      await authorize(
        clientId: clientId,
        redirectUrl: redirectUrl,
        scope: scope,
      );
    }
  }

  Future<bool> _tryReuseStoredSession() async {
    final stored = await _authClient.loadToken();
    if (stored == null || stored.accessToken.isEmpty) {
      return false;
    }
    try {
      await _authClient.getValidAccessToken();
      return true;
    } on SpotifyAuthenticationException {
      return false;
    }
  }

  /// Authenticates using serverless OAuth 2.0 PKCE via the configured
  /// [SpotifyAuthClient].
  Future<SpotifyToken> authorize({
    required String clientId,
    required String redirectUrl,
    String? scope,
    bool showDialog = false,
    bool prefersEphemeralSession = false,
  }) async {
    _externalAccessToken = null;
    final token = await _authClient.authorize(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scopes: scope ?? _defaultScopes,
      showDialog: showDialog,
      prefersEphemeralSession: prefersEphemeralSession,
      adapter: _oauthAdapter,
    );
    _onAuthorized('User authenticated with Spotify');
    return token;
  }

  /// Obtains a token via [tokenSwapUrl] (using an isolated ephemeral auth
  /// client so concurrent [authorize] calls are never affected) or falls back
  /// to serverless PKCE [authorize].
  Future<String> getSwapToken({
    required String clientId,
    required String redirectUrl,
    String? scope,
    String? tokenSwapUrl,
  }) async {
    final trimmedSwapUrl = tokenSwapUrl?.trim();
    if (trimmedSwapUrl != null && trimmedSwapUrl.isNotEmpty) {
      _externalAccessToken = null;
      final swapClient = _createAuthClient(tokenSwapUrl: trimmedSwapUrl);
      try {
        final token = await swapClient.authorize(
          clientId: clientId,
          redirectUrl: redirectUrl,
          scopes: scope ?? _defaultScopes,
          adapter: _oauthAdapter,
        );
        await _authClient.saveToken(token);
        _onAuthorized('User authenticated with Spotify');
        return token.accessToken;
      } finally {
        swapClient.close();
      }
    }

    final token = await authorize(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scope: scope,
    );
    return token.accessToken;
  }

  /// Clears cached and persisted PKCE tokens as well as any external token.
  Future<void> clearAuth() async {
    _externalAccessToken = null;
    await _authClient.clearToken();
    _onCleared('Cleared Spotify authentication session');
  }

  /// Returns a valid access token from the configured [SpotifyAuthClient],
  /// bypassing external tokens (matching `SpotifySdk.getValidAccessToken`).
  Future<String> getManagedAccessToken({bool forceRefresh = false}) =>
      _authClient.getValidAccessToken(forceRefresh: forceRefresh);

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async {
    final externalToken = _externalAccessTokenOrNull();
    if (externalToken != null) {
      if (forceRefresh) {
        throw const SpotifyAuthenticationException(
          'External Spotify access token cannot be refreshed automatically. '
          'Provide a fresh accessToken or authenticate via authorize().',
          code: 'token_refresh_failed',
        );
      }
      return externalToken;
    }
    return await _authClient.getValidAccessToken(forceRefresh: forceRefresh);
  }

  String? _externalAccessTokenOrNull() {
    final token = _externalAccessToken?.trim();
    return (token != null && token.isNotEmpty) ? token : null;
  }

  /// Disposes the owned [SpotifyAuthClient], if any.
  void dispose() {
    if (_ownsAuthClient) {
      _authClient.close();
    }
  }
}
