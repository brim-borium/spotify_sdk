/// Result returned by a [SpotifyOAuthAdapter] after completing user consent.
class SpotifyAuthorizationResult {
  /// Creates a [SpotifyAuthorizationResult].
  const new({required this.callbackUri, required this.effectiveRedirectUri});

  /// The full callback URI received from Spotify containing `code` / `error`
  /// and `state` query parameters.
  final Uri callbackUri;

  /// The exact `redirect_uri` sent to Spotify's `/authorize` endpoint (for
  /// example, including the bound ephemeral loopback port on desktop), which
  /// must match the `redirect_uri` sent during code exchange.
  final Uri effectiveRedirectUri;
}

/// Pluggable platform adapter responsible for presenting Spotify's OAuth
/// authorization UI and capturing the redirect callback URI.
abstract interface class SpotifyOAuthAdapter {
  /// Launches the Spotify authorization flow for [redirectUri].
  ///
  /// Implementations call [buildAuthorizationUri] with the effective redirect
  /// URI (for example after binding an ephemeral loopback port) and return the
  /// resulting [SpotifyAuthorizationResult].
  Future<SpotifyAuthorizationResult> authorize({
    required Uri redirectUri,
    required Uri Function(Uri effectiveRedirectUri) buildAuthorizationUri,
  });
}
