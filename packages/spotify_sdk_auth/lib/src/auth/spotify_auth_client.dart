import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_auth/src/adapters/spotify_oauth_adapter.dart';
import 'package:spotify_sdk_auth/src/auth/spotify_access_token_provider.dart';
import 'package:spotify_sdk_auth/src/exceptions/spotify_exceptions.dart';
import 'package:spotify_sdk_auth/src/models/spotify_token.dart';
import 'package:spotify_sdk_auth/src/pkce/redirect_uri_validator.dart';
import 'package:spotify_sdk_auth/src/pkce/spotify_pkce.dart';
import 'package:spotify_sdk_auth/src/storage/spotify_token_store.dart';
import 'package:synchronized/synchronized.dart' as synchronized;

/// Pure-Dart Spotify OAuth 2.0 PKCE authentication client with pluggable
/// persistence and single-flight reentrant token refresh.
///
/// Implements [SpotifyAccessTokenProvider] so it can be passed directly into
/// `spotify_sdk`, `dio` / `http` interceptors, or `package:spotify`.
class SpotifyAuthClient implements SpotifyAccessTokenProvider {
  /// Creates a [SpotifyAuthClient].
  ///
  /// Defaults to an [InMemorySpotifyTokenStore], [defaultExpiryLeeway] (60s),
  /// and an internally owned `http.Client`. Call [close] when disposing a
  /// client that owns its `http.Client`.
  new({
    SpotifyTokenStore? tokenStore,
    this._oauthAdapter,
    http.Client? httpClient,
    this.tokenSwapUrl,
    this.tokenRefreshUrl,
    this.expiryLeeway = defaultExpiryLeeway,
    DateTime Function()? clock,
    this._random,
    Uri? authorizeEndpoint,
    Uri? tokenEndpoint,
  }) : _tokenStore = tokenStore ?? InMemorySpotifyTokenStore(),
       _httpClient = httpClient ?? http.Client(),
       _ownsHttpClient = httpClient == null,
       _clock = clock ?? DateTime.now,
       _authorizeEndpoint = authorizeEndpoint ?? defaultAuthorizeEndpoint,
       _tokenEndpoint = tokenEndpoint ?? defaultTokenEndpoint;

  /// Default Spotify OAuth authorization endpoint.
  static final Uri defaultAuthorizeEndpoint = Uri.https(
    'accounts.spotify.com',
    '/authorize',
  );

  /// Default Spotify OAuth token exchange & refresh endpoint.
  static final Uri defaultTokenEndpoint = Uri.https(
    'accounts.spotify.com',
    '/api/token',
  );

  /// Default safety margin subtracted from token expiration so tokens are
  /// proactively refreshed shortly before they actually expire.
  static const Duration defaultExpiryLeeway = Duration(seconds: 60);

  /// Default scopes required for Spotify playback & library control.
  static const String defaultScopes =
      'streaming user-read-email user-read-private '
      'user-modify-playback-state user-read-playback-state '
      'user-library-modify user-library-read';

  final SpotifyTokenStore _tokenStore;
  final SpotifyOAuthAdapter? _oauthAdapter;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final DateTime Function() _clock;
  final math.Random? _random;
  final Uri _authorizeEndpoint;
  final Uri _tokenEndpoint;
  final synchronized.Lock _tokenLock = synchronized.Lock(reentrant: true);

  /// Optional legacy backend URL for exchanging an authorization code.
  ///
  /// When `null` (default), uses serverless PKCE directly against Spotify's
  /// `/api/token` endpoint.
  String? tokenSwapUrl;

  /// Optional legacy backend URL for refreshing an access token.
  ///
  /// When `null` (default), refreshes tokens directly against Spotify's
  /// `/api/token` endpoint.
  String? tokenRefreshUrl;

  /// Safety margin subtracted from token expiration so tokens are proactively
  /// refreshed shortly before they actually expire.
  final Duration expiryLeeway;

  SpotifyToken? _cachedToken;
  int _refreshGeneration = 0;

  /// Returns the currently cached in-memory token, if loaded.
  SpotifyToken? get cachedToken => _cachedToken;

  /// Clears only the in-memory cached token without modifying the backing
  /// [SpotifyTokenStore].
  void invalidateCache() {
    _cachedToken = null;
  }

  /// Loads the active [SpotifyToken] from memory or the configured
  /// [SpotifyTokenStore].
  Future<SpotifyToken?> loadToken() async {
    return _cachedToken ??= await _tokenStore.load();
  }

  /// Returns `true` when [accessToken] matches the currently stored (cached or
  /// persisted) managed PKCE access token without triggering a network
  /// refresh.
  Future<bool> matchesStoredAccessToken(String accessToken) async {
    final trimmed = accessToken.trim();
    if (trimmed.isEmpty) {
      return false;
    }
    final stored = await loadToken();
    return stored != null && stored.accessToken == trimmed;
  }

  /// Stores [token] in memory and persists it via the configured
  /// [SpotifyTokenStore].
  Future<void> saveToken(SpotifyToken token) async {
    await _tokenLock.synchronized<void>(() async {
      _cachedToken = token;
      await _tokenStore.save(token);
    });
  }

  /// Clears the cached token and removes any persisted token from the store.
  Future<void> clearToken() async {
    await _tokenLock.synchronized<void>(() async {
      _cachedToken = null;
      await _tokenStore.clear();
    });
  }

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async {
    final generationBeforeWait = _refreshGeneration;
    return await _tokenLock.synchronized<String>(() async {
      final token = await loadToken();
      if (token == null || token.accessToken.isEmpty) {
        throw const SpotifyAuthenticationException(
          'No active Spotify PKCE auth session. Call authorize() first.',
          code: 'authenticationError',
        );
      }

      final refreshedWhileWaiting = _refreshGeneration != generationBeforeWait;
      if ((!forceRefresh || refreshedWhileWaiting) &&
          !token.isExpired(now: _clock(), leeway: expiryLeeway)) {
        return token.accessToken;
      }

      if (!token.hasRefreshToken) {
        throw const SpotifyAuthenticationException(
          'Spotify access token expired and no refresh token is available.',
          code: 'authenticationError',
        );
      }

      final SpotifyToken refreshed;
      try {
        refreshed = await refreshAccessToken(
          clientId: token.clientId,
          refreshToken: token.refreshToken,
        );
      } on SpotifyAuthenticationException catch (e) {
        if (e.code?.toLowerCase() == 'invalid_grant') {
          _cachedToken = null;
          await _tokenStore.clear();
        }
        rethrow;
      }

      _cachedToken = refreshed;
      _refreshGeneration++;
      await _tokenStore.save(refreshed);
      return refreshed.accessToken;
    });
  }

  /// Validates [clientId] and [redirectUrl] using the canonical PKCE rules,
  /// returning the trimmed client ID and validated redirect [Uri].
  ///
  /// Throws [SpotifyAuthenticationException] with `code: 'authenticationError'`
  /// when [clientId] is blank, or `code: 'invalid_redirect_uri'` when
  /// [redirectUrl] fails [RedirectUriValidator.validate].
  static ({String clientId, Uri redirectUri}) validateCredentials({
    required String clientId,
    required String redirectUrl,
  }) {
    final trimmedClientId = clientId.trim();
    if (trimmedClientId.isEmpty) {
      throw const SpotifyAuthenticationException(
        'Client ID must not be empty.',
        code: 'authenticationError',
      );
    }

    final validatedRedirectUri = RedirectUriValidator.validate(redirectUrl);
    return (clientId: trimmedClientId, redirectUri: validatedRedirectUri);
  }

  static String? _resolveScopes(String? scopes) =>
      scopes == null ? defaultScopes : SpotifyPkce.normalizeScopes(scopes);

  /// Builds the Spotify `/authorize` URI for the given parameters.
  ///
  /// When [scopes] is `null`, falls back to [defaultScopes]. When [scopes] is
  /// explicitly empty (e.g. `''`), the `scope` query parameter is omitted so
  /// Spotify grants basic public-profile access without requesting extra
  /// scopes.
  Uri buildAuthorizationUri({
    required String clientId,
    required Uri redirectUri,
    required String state,
    String? scopes,
    String? codeChallenge,
    bool showDialog = false,
  }) => _buildAuthorizationUriWithResolvedScopes(
    clientId: clientId,
    redirectUri: redirectUri,
    state: state,
    resolvedScopes: _resolveScopes(scopes),
    codeChallenge: codeChallenge,
    showDialog: showDialog,
  );

  Uri _buildAuthorizationUriWithResolvedScopes({
    required String clientId,
    required Uri redirectUri,
    required String state,
    required String? resolvedScopes,
    String? codeChallenge,
    bool showDialog = false,
  }) {
    final params = <String, String>{
      'client_id': clientId,
      'redirect_uri': redirectUri.toString(),
      'response_type': 'code',
      'state': state,
      if (resolvedScopes != null && resolvedScopes.isNotEmpty)
        'scope': resolvedScopes,
      if (showDialog) 'show_dialog': 'true',
    };

    if (tokenSwapUrl == null &&
        codeChallenge != null &&
        codeChallenge.isNotEmpty) {
      params['code_challenge_method'] = 'S256';
      params['code_challenge'] = codeChallenge;
    }

    return _authorizeEndpoint.replace(queryParameters: params);
  }

  /// Executes the full OAuth 2.0 PKCE authorization flow, exchanges the
  /// authorization code for tokens, persists the resulting [SpotifyToken], and
  /// returns it.
  Future<SpotifyToken> authorize({
    required String clientId,
    required String redirectUrl,
    String? scopes,
    bool showDialog = false,
    bool prefersEphemeralSession = false,
    SpotifyOAuthAdapter? adapter,
  }) async {
    final credentials = validateCredentials(
      clientId: clientId,
      redirectUrl: redirectUrl,
    );
    final effectiveAdapter = adapter ?? _oauthAdapter;
    if (effectiveAdapter == null) {
      throw const SpotifyAuthenticationException(
        'No SpotifyOAuthAdapter configured for authorize().',
        code: 'authenticationError',
      );
    }

    final pkce = SpotifyPkce.createPair(random: _random);
    final state = SpotifyPkce.createAuthState(random: _random);
    final effectiveScopes = _resolveScopes(scopes);

    final authResult = await effectiveAdapter.authorize(
      SpotifyAuthorizationRequest(
        clientId: credentials.clientId,
        redirectUri: credentials.redirectUri,
        pkce: pkce,
        state: state,
        scopes: effectiveScopes,
        showDialog: showDialog,
        prefersEphemeralSession: prefersEphemeralSession,
        buildAuthorizationUri: (effectiveRedirectUri) =>
            _buildAuthorizationUriWithResolvedScopes(
              clientId: credentials.clientId,
              redirectUri: effectiveRedirectUri,
              state: state,
              resolvedScopes: effectiveScopes,
              codeChallenge: pkce.codeChallenge,
              showDialog: showDialog,
            ),
      ),
    );

    final authCode = _resolveAuthorizationCode(
      result: authResult,
      expectedState: state,
    );

    final token = await exchangeAuthCode(
      clientId: credentials.clientId,
      redirectUrl: authResult.effectiveRedirectUri.toString(),
      authCode: authCode,
      codeVerifier: pkce.codeVerifier,
    );

    await saveToken(token);
    return token;
  }

  static String _resolveAuthorizationCode({
    required SpotifyAuthorizationResult result,
    required String expectedState,
  }) {
    switch (result) {
      case SpotifyCallbackAuthorizationResult(:final callbackUri):
        return SpotifyPkce.parseCallbackUri(
          callbackUri: callbackUri,
          expectedState: expectedState,
        );
      case SpotifyCodeAuthorizationResult(
        :final authorizationCode,
        :final state,
      ):
        if (authorizationCode.isEmpty) {
          throw const SpotifyAuthenticationException(
            'Missing authorization code in Spotify callback.',
            code: 'missing_code',
          );
        }

        if (state != null && state.isNotEmpty && state != expectedState) {
          throw const SpotifyAuthenticationException(
            'OAuth state mismatch. Possible CSRF or stale authorization '
            'response.',
            code: 'invalid_state',
          );
        }

        return authorizationCode;
    }
  }

  /// Exchanges an OAuth authorization [authCode] and PKCE [codeVerifier] for a
  /// [SpotifyToken].
  ///
  /// Can also be invoked directly after native mobile SDKs (e.g. Android
  /// `AuthorizationResponse.Type.CODE` or iOS `ASWebAuthenticationSession`)
  /// return an authorization code.
  Future<SpotifyToken> exchangeAuthCode({
    required String clientId,
    required String redirectUrl,
    required String authCode,
    required String codeVerifier,
  }) async {
    final Uri endpoint;
    final Map<String, String> payload;

    if (tokenSwapUrl == null) {
      endpoint = _tokenEndpoint;
      payload = <String, String>{
        'client_id': clientId,
        'grant_type': 'authorization_code',
        'code': authCode,
        'redirect_uri': redirectUrl,
        'code_verifier': codeVerifier,
      };
    } else {
      endpoint = Uri.parse(tokenSwapUrl!);
      payload = <String, String>{'code': authCode, 'redirect_uri': redirectUrl};
    }

    final responseMap = await _postTokenRequest(
      endpoint: endpoint,
      payload: payload,
      failurePrefix: 'Token exchange failed',
      invalidPayloadMessage: 'Failed to exchange authorization code for token',
    );

    return _parseTokenResponse(
      clientId: clientId,
      response: responseMap,
      fallbackRefreshToken: '',
    );
  }

  /// Refreshes an expired access token using [refreshToken].
  ///
  /// Preserves [refreshToken] if Spotify does not rotate and return a new
  /// `refresh_token` in the response payload.
  Future<SpotifyToken> refreshAccessToken({
    required String clientId,
    required String refreshToken,
  }) async {
    final Uri endpoint;
    final Map<String, String> payload;

    if (tokenRefreshUrl == null) {
      endpoint = _tokenEndpoint;
      payload = <String, String>{
        'client_id': clientId,
        'grant_type': 'refresh_token',
        'refresh_token': refreshToken,
      };
    } else {
      endpoint = Uri.parse(tokenRefreshUrl!);
      payload = <String, String>{'refresh_token': refreshToken};
    }

    final responseMap = await _postTokenRequest(
      endpoint: endpoint,
      payload: payload,
      failurePrefix: 'Token refresh failed',
      invalidPayloadMessage: 'Failed to refresh token',
    );

    return _parseTokenResponse(
      clientId: clientId,
      response: responseMap,
      fallbackRefreshToken: refreshToken,
    );
  }

  /// Releases resources owned by this client.
  ///
  /// Closes the internal [http.Client] only if it was created by this
  /// instance.
  void close() {
    if (_ownsHttpClient) {
      _httpClient.close();
    }
  }

  Future<Map<String, dynamic>> _postTokenRequest({
    required Uri endpoint,
    required Map<String, String> payload,
    required String failurePrefix,
    required String invalidPayloadMessage,
  }) async {
    try {
      final response = await _httpClient.post(
        endpoint,
        headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
        body: payload,
      );

      if (response.statusCode >= 400) {
        throw SpotifyException.fromHttpResponse(
          statusCode: response.statusCode,
          body: response.body,
          headers: response.headers,
          domain: SpotifyErrorDomain.auth,
        );
      }

      final dynamic parsed = jsonDecode(response.body);
      if (parsed is Map<String, dynamic>) {
        return parsed;
      }

      throw SpotifyAuthenticationException(
        invalidPayloadMessage,
        code: 'authenticationError',
      );
    } on SpotifyException {
      rethrow;
    } on Exception catch (e) {
      throw SpotifyAuthenticationException(
        '$failurePrefix: $e',
        code: 'authenticationError',
        cause: e,
      );
    }
  }

  SpotifyToken _parseTokenResponse({
    required String clientId,
    required Map<String, dynamic> response,
    required String fallbackRefreshToken,
  }) {
    final accessToken = response['access_token'];
    final expiresIn = response['expires_in'];
    if (accessToken is! String || accessToken.isEmpty || expiresIn is! num) {
      throw const SpotifyAuthenticationException(
        'Invalid token response from Spotify: missing access_token or '
        'expires_in.',
        code: 'authenticationError',
      );
    }

    final rawRefreshToken = response['refresh_token'];
    final refreshToken =
        (rawRefreshToken is String && rawRefreshToken.isNotEmpty)
        ? rawRefreshToken
        : fallbackRefreshToken;
    final nowSeconds = _clock().toUtc().millisecondsSinceEpoch ~/ 1000;

    return SpotifyToken(
      clientId: clientId,
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiry: nowSeconds + expiresIn.toInt(),
      scope: response['scope'] as String?,
      tokenType: (response['token_type'] as String?) ?? 'Bearer',
    );
  }
}
