import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:spotify_sdk_web/src/auth/auth_session_storage.dart';
import 'package:spotify_sdk_web/src/auth/oauth_window_adapter.dart';

/// A deep module encapsulating Web OAuth PKCE authorization, token storage,
/// and synchronized token refresh locks powered by `spotify_sdk_auth`.
class SpotifyAuthSession implements SpotifyAccessTokenProvider {
  /// Creates a [SpotifyAuthSession].
  new({
    AuthSessionStorage? storage,
    SpotifyTokenStore? tokenStore,
    OAuthWindowAdapter? windowAdapter,
    SpotifyOAuthAdapter? oauthAdapter,
    this._httpClient,
    this._expiryLeeway = SpotifyAuthClient.defaultExpiryLeeway,
    this._clock,
  }) : _syncStorage =
           storage ?? (tokenStore == null ? BrowserAuthStorage() : null),
       _tokenStore = tokenStore ?? storage ?? BrowserAuthStorage(),
       _oauthAdapter =
           oauthAdapter ??
           OAuthWindowAdapterBridge(windowAdapter ?? BrowserWindowAdapter()) {
    _client = SpotifyAuthClient(
      tokenStore: _tokenStore,
      oauthAdapter: _oauthAdapter,
      httpClient: _httpClient,
      tokenSwapUrl: tokenSwapURL,
      tokenRefreshUrl: tokenRefreshURL,
      expiryLeeway: _expiryLeeway,
      clock: _clock,
    );
    _ownsClient = true;
  }

  AuthSessionStorage? _syncStorage;
  SpotifyTokenStore _tokenStore;
  final SpotifyOAuthAdapter _oauthAdapter;
  final http.Client? _httpClient;
  final Duration _expiryLeeway;
  final DateTime Function()? _clock;
  late SpotifyAuthClient _client;
  late bool _ownsClient;

  /// Default scopes required for Web SDK to work.
  static const String defaultScopes =
      'streaming user-read-email user-read-private '
      'user-modify-playback-state user-read-playback-state';

  /// Service URL for token swap.
  static String? tokenSwapURL;

  /// Service URL for token refresh.
  static String? tokenRefreshURL;

  SpotifyToken? _currentToken;

  SpotifyAuthClient get _authClient {
    _client
      ..tokenSwapUrl = tokenSwapURL
      ..tokenRefreshUrl = tokenRefreshURL;
    return _client;
  }

  /// Current token if available synchronously from memory or sync storage.
  SpotifyToken? get currentToken {
    if (_currentToken != null) {
      return _currentToken;
    }
    final syncStorage = _syncStorage;
    if (syncStorage != null) {
      return _currentToken = syncStorage.loadToken();
    }
    final loaded = _tokenStore.load();
    if (loaded is SpotifyToken) {
      return _currentToken = loaded;
    }
    return null;
  }

  /// Retrieves a valid access token, performing background refresh if expired.
  ///
  /// Deprecated: use [getValidAccessToken] instead.
  // Kept for v5.x compatibility; scheduled for removal in v6.0.0 (#328).
  // ignore: remove_deprecations_in_breaking_versions
  @Deprecated('Use getValidAccessToken() instead. Will be removed in v6.0.0.')
  Future<String> getValidToken({bool forceRefresh = false}) =>
      getValidAccessToken(forceRefresh: forceRefresh);

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async {
    final accessToken = await _authClient.getValidAccessToken(
      forceRefresh: forceRefresh,
    );
    _currentToken = _authClient.cachedToken;
    return accessToken;
  }

  /// Replaces the underlying [SpotifyTokenStore] or [SpotifyAuthClient] used
  /// by this session.
  void configureAuth({
    SpotifyTokenStore? tokenStore,
    SpotifyAuthClient? authClient,
  }) {
    if (_ownsClient) {
      _client.close();
    }
    _currentToken = null;
    if (authClient != null) {
      _syncStorage = null;
      _tokenStore = tokenStore ?? InMemorySpotifyTokenStore();
      _client = authClient;
      _ownsClient = false;
    } else {
      final effectiveStore = tokenStore ?? BrowserAuthStorage();
      _syncStorage = effectiveStore is AuthSessionStorage
          ? effectiveStore
          : null;
      _tokenStore = effectiveStore;
      _client = SpotifyAuthClient(
        tokenStore: _tokenStore,
        oauthAdapter: _oauthAdapter,
        httpClient: _httpClient,
        tokenSwapUrl: tokenSwapURL,
        tokenRefreshUrl: tokenRefreshURL,
        expiryLeeway: _expiryLeeway,
        clock: _clock,
      );
      _ownsClient = true;
    }
  }

  /// Authorizes user with Spotify PKCE flow, persists the token, and returns
  /// the full [SpotifyToken].
  Future<SpotifyToken> authorizeToken({
    required String clientId,
    required String redirectUrl,
    String? scopes,
    bool showDialog = false,
  }) async {
    final token = await _authClient.authorize(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scopes: scopes ?? defaultScopes,
      showDialog: showDialog,
    );
    _currentToken = token;
    return token;
  }

  /// Authorizes user with Spotify PKCE flow and saves token.
  Future<String> authorize({
    required String clientId,
    required String redirectUrl,
    required String? scopes,
    bool showDialog = false,
  }) async {
    final token = await authorizeToken(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scopes: scopes,
      showDialog: showDialog,
    );
    return token.accessToken;
  }

  /// Clears the active token from memory and storage.
  void clearToken() {
    _currentToken = null;
    final syncStorage = _syncStorage;
    if (syncStorage != null) {
      syncStorage.clearToken();
      _client.invalidateCache();
    } else {
      unawaited(_client.clearToken());
    }
  }

  /// Exchanges auth code for access token via REST call.
  Future<Map<String, dynamic>> exchangeAuthCode({
    required String clientId,
    required String redirectUrl,
    required String authCode,
    required String codeVerifier,
  }) async {
    final token = await _authClient.exchangeAuthCode(
      clientId: clientId,
      redirectUrl: redirectUrl,
      authCode: authCode,
      codeVerifier: codeVerifier,
    );
    return _tokenToLegacyMap(token);
  }

  /// Refreshes access token via REST call.
  Future<Map<String, dynamic>> refreshSpotifyToken(
    String clientId,
    String refreshToken,
  ) async {
    final token = await _authClient.refreshAccessToken(
      clientId: clientId,
      refreshToken: refreshToken,
    );
    return _tokenToLegacyMap(token);
  }

  /// Releases resources owned by the underlying [SpotifyAuthClient].
  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }

  Map<String, dynamic> _tokenToLegacyMap(SpotifyToken token) {
    final nowSeconds =
        (_clock?.call() ?? DateTime.now()).toUtc().millisecondsSinceEpoch ~/
        1000;
    return <String, dynamic>{
      'access_token': token.accessToken,
      'refresh_token': token.refreshToken,
      'expires_in': token.expiry - nowSeconds,
      'token_type': token.tokenType,
      if (token.scope != null) 'scope': token.scope,
    };
  }

  /// Creates PKCE code verifier.
  static String createCodeVerifier() => SpotifyPkce.createCodeVerifier();

  /// Creates PKCE code challenge.
  static String createCodeChallenge(String codeVerifier) =>
      SpotifyPkce.createCodeChallenge(codeVerifier);

  /// Creates PKCE auth state.
  static String createAuthState() => SpotifyPkce.createAuthState();
}
