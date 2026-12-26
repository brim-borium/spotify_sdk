import 'package:meta/meta.dart';

/// Immutable OAuth 2.0 token bundle returned by Spotify authorization and
/// refresh endpoints.
@immutable
class SpotifyToken {
  /// Creates a [SpotifyToken].
  const new({
    required this.clientId,
    required this.accessToken,
    required this.refreshToken,
    required this.expiry,
    this.scope,
    this.tokenType = 'Bearer',
  });

  /// Deserializes a [SpotifyToken] from a JSON map.
  ///
  /// Throws a [TypeError] if required fields (`client_id`, `access_token`,
  /// `expiry`) are missing or have unexpected types.
  factory fromJson(Map<String, dynamic> json) => SpotifyToken(
    clientId: json['client_id'] as String,
    accessToken: json['access_token'] as String,
    refreshToken: (json['refresh_token'] as String?) ?? '',
    expiry: (json['expiry'] as num).toInt(),
    scope: json['scope'] as String?,
    tokenType: (json['token_type'] as String?) ?? 'Bearer',
  );

  /// Spotify application client ID used to obtain this token.
  final String clientId;

  /// OAuth bearer access token.
  final String accessToken;

  /// OAuth refresh token used to obtain new access tokens without re-login.
  final String refreshToken;

  /// Token expiration timestamp in Unix epoch seconds (UTC).
  final int expiry;

  /// Space-delimited list of granted Spotify OAuth scopes, if returned.
  final String? scope;

  /// OAuth token type (typically `'Bearer'`).
  final String tokenType;

  /// Token expiration timestamp as a UTC [DateTime].
  DateTime get expiresAt =>
      DateTime.fromMillisecondsSinceEpoch(expiry * 1000, isUtc: true);

  /// Returns `true` if a non-empty [refreshToken] is available.
  bool get hasRefreshToken => refreshToken.isNotEmpty;

  /// Returns `true` if this token has expired (or will expire within [leeway])
  /// relative to [now] (defaults to [DateTime.now]).
  bool isExpired({DateTime? now, Duration leeway = Duration.zero}) {
    final current = (now ?? DateTime.now()).toUtc();
    final effectiveNowSeconds =
        current.add(leeway).millisecondsSinceEpoch ~/ 1000;
    return expiry <= effectiveNowSeconds;
  }

  /// Returns a copy of this token with the given fields replaced.
  SpotifyToken copyWith({
    String? clientId,
    String? accessToken,
    String? refreshToken,
    int? expiry,
    String? scope,
    String? tokenType,
  }) {
    return SpotifyToken(
      clientId: clientId ?? this.clientId,
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      expiry: expiry ?? this.expiry,
      scope: scope ?? this.scope,
      tokenType: tokenType ?? this.tokenType,
    );
  }

  /// Serializes this token to a JSON-encodable map.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'client_id': clientId,
    'access_token': accessToken,
    'refresh_token': refreshToken,
    'expiry': expiry,
    if (scope != null) 'scope': scope,
    'token_type': tokenType,
  };

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is SpotifyToken &&
            other.clientId == clientId &&
            other.accessToken == accessToken &&
            other.refreshToken == refreshToken &&
            other.expiry == expiry &&
            other.scope == scope &&
            other.tokenType == tokenType;
  }

  @override
  int get hashCode => Object.hash(
    clientId,
    accessToken,
    refreshToken,
    expiry,
    scope,
    tokenType,
  );

  @override
  String toString() {
    return 'SpotifyToken(clientId: $clientId, tokenType: $tokenType, '
        'expiry: $expiry, hasRefreshToken: $hasRefreshToken)';
  }
}
