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
    this._expiryLeeway = Duration.zero,
    this._clock,
  }) : _storage = storage,
       _tokenStore = tokenStore ?? storage ?? BrowserAuthStorage(),
       _oauthAdapter =
           oauthAdapter ??
           OAuthWindowAdapterBridge(windowAdapter ?? BrowserWindowAdapter());

  final AuthSessionStorage? _storage;
  final SpotifyTokenStore _tokenStore;
  final SpotifyOAuthAdapter _oauthAdapter;
  final http.Client? _httpClient;
  final Duration _expiryLeeway;
  final DateTime Function()? _clock;

  SpotifyAuthClient? _client;
  String? _clientSwapUrl;
  String? _clientRefreshUrl;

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
    if (_client == null ||
        _clientSwapUrl != tokenSwapURL ||
        _clientRefreshUrl != tokenRefreshURL) {
      _clientSwapUrl = tokenSwapURL;
      _clientRefreshUrl = tokenRefreshURL;
      _client = SpotifyAuthClient(
        tokenStore: _tokenStore,
        oauthAdapter: _oauthAdapter,
        httpClient: _httpClient,
        tokenSwapUrl: tokenSwapURL,
        tokenRefreshUrl: tokenRefreshURL,
        expiryLeeway: _expiryLeeway,
        clock: _clock,
      );
    }
    return _client!;
  }

  /// Current token if available synchronously from memory or sync storage.
  SpotifyToken? get currentToken {
    if (_currentToken != null) {
      return _currentToken;
    }
    if (_storage != null) {
      return _currentToken = _storage.loadToken();
    }
    final loaded = _tokenStore.load();
    if (loaded is SpotifyToken) {
      return _currentToken = loaded;
    }
    return null;
  }

  /// Retrieves a valid access token, performing background refresh if expired.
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

  /// Authorizes user with Spotify PKCE flow and saves token.
  Future<String> authorize({
    required String clientId,
    required String redirectUrl,
    required String? scopes,
  }) async {
    final token = await _authClient.authorize(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scopes: scopes ?? defaultScopes,
    );
    _currentToken = token;
    return token.accessToken;
  }

  /// Clears active token.
  void clearToken() {
    _currentToken = null;
    if (_storage != null) {
      _storage.clearToken();
    } else {
      unawaited(Future<void>.value(_tokenStore.clear()));
    }
    unawaited(_authClient.clearToken());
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

  /// Refreshes access token via REST call.
  Future<Map<String, dynamic>> refreshSpotifyToken(
    String clientId,
    String refreshToken,
  ) async {
    final token = await _authClient.refreshAccessToken(
      clientId: clientId,
      refreshToken: refreshToken,
    );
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
