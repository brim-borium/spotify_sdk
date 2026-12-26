import 'package:spotify_sdk_auth/src/pkce/spotify_pkce.dart';

/// Immutable authorization request passed to a [SpotifyOAuthAdapter].
class SpotifyAuthorizationRequest {
  /// Creates a [SpotifyAuthorizationRequest].
  const new({
    required this.clientId,
    required this.redirectUri,
    required this.pkce,
    required this.state,
    required this._buildAuthorizationUri,
    this.scopes,
    this.showDialog = false,
    this.prefersEphemeralSession = false,
  });

  /// Trimmed Spotify application client identifier.
  final String clientId;

  /// Validated redirect URI configured for the authorization flow.
  final Uri redirectUri;

  /// Generated RFC 7636 PKCE verifier and `S256` code challenge pair.
  final SpotifyPkcePair pkce;

  /// Cryptographically random CSRF `state` token for this authorization flow.
  final String state;

  /// Space-delimited normalized scopes to request, or `null` when scopes are
  /// explicitly omitted.
  final String? scopes;

  /// Whether Spotify should force displaying the consent dialog.
  final bool showDialog;

  /// Hint for native browser sessions (such as iOS
  /// `ASWebAuthenticationSession`) to avoid sharing cookies with the system
  /// browser.
  final bool prefersEphemeralSession;

  final Uri Function(Uri effectiveRedirectUri) _buildAuthorizationUri;

  /// Builds the Spotify `/authorize` URI for [effectiveRedirectUri],
  /// defaulting to [redirectUri].
  Uri buildAuthorizationUri([Uri? effectiveRedirectUri]) =>
      _buildAuthorizationUri(effectiveRedirectUri ?? redirectUri);
}

/// Result returned by a [SpotifyOAuthAdapter] after completing user consent.
///
/// Either a [SpotifyCallbackAuthorizationResult] carrying the full redirect
/// callback URI, or a [SpotifyCodeAuthorizationResult] carrying a pre-parsed
/// authorization code returned directly by a native or popup adapter.
sealed class SpotifyAuthorizationResult {
  /// Creates a [SpotifyCallbackAuthorizationResult] carrying the full redirect
  /// [callbackUri] received from Spotify.
  const factory({required Uri callbackUri, required Uri effectiveRedirectUri}) =
      SpotifyCallbackAuthorizationResult;

  const new _({required this.effectiveRedirectUri});

  /// Creates a [SpotifyCodeAuthorizationResult] carrying a pre-parsed
  /// [authorizationCode] and optional [state] (for adapters such as Android
  /// `AuthorizationClient` or browser popup callbacks that return parsed
  /// response fields instead of a raw redirect URI).
  const factory code({
    required String authorizationCode,
    required Uri effectiveRedirectUri,
    String? state,
  }) = SpotifyCodeAuthorizationResult;

  /// The exact `redirect_uri` sent to Spotify's `/authorize` endpoint (for
  /// example, including the bound ephemeral loopback port on desktop), which
  /// must match the `redirect_uri` sent during code exchange.
  final Uri effectiveRedirectUri;
}

/// A [SpotifyAuthorizationResult] carrying the full redirect [callbackUri]
/// received from Spotify.
final class SpotifyCallbackAuthorizationResult
    extends SpotifyAuthorizationResult {
  /// Creates a [SpotifyCallbackAuthorizationResult].
  const new({required this.callbackUri, required super.effectiveRedirectUri})
    : super._();

  /// The full callback URI received from Spotify containing `code` / `error`
  /// and `state` query parameters.
  final Uri callbackUri;
}

/// A [SpotifyAuthorizationResult] carrying a pre-parsed [authorizationCode]
/// and optional CSRF [state].
final class SpotifyCodeAuthorizationResult extends SpotifyAuthorizationResult {
  /// Creates a [SpotifyCodeAuthorizationResult].
  const new({
    required this.authorizationCode,
    required super.effectiveRedirectUri,
    this.state,
  }) : super._();

  /// The pre-parsed OAuth authorization code returned directly by the adapter.
  final String authorizationCode;

  /// Optional CSRF `state` returned alongside [authorizationCode].
  final String? state;
}

/// Pluggable platform adapter responsible for presenting Spotify's OAuth
/// authorization UI and capturing the redirect callback or authorization code.
abstract interface class SpotifyOAuthAdapter {
  /// Launches the Spotify authorization flow for [request].
  ///
  /// Implementations call `request.buildAuthorizationUri(...)` with the
  /// effective redirect URI (for example after binding an ephemeral loopback
  /// port) or forward the PKCE parameters to a native SDK, returning the
  /// resulting [SpotifyAuthorizationResult].
  Future<SpotifyAuthorizationResult> authorize(
    SpotifyAuthorizationRequest request,
  );
}
