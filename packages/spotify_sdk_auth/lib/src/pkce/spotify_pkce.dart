import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:spotify_sdk_auth/src/exceptions/spotify_exceptions.dart';

/// Immutable pair of RFC 7636 PKCE verifier and SHA-256 code challenge.
class SpotifyPkcePair {
  /// Creates a [SpotifyPkcePair].
  const new({required this.codeVerifier, required this.codeChallenge});

  /// High-entropy cryptographic random verifier sent during token exchange.
  final String codeVerifier;

  /// Base64url-encoded SHA-256 digest of [codeVerifier] sent to `/authorize`.
  final String codeChallenge;

  /// PKCE challenge method identifier (`S256`).
  String get codeChallengeMethod => 'S256';
}

/// Pure-Dart RFC 7636 PKCE and OAuth callback utilities.
abstract final class SpotifyPkce {
  /// Generates a cryptographically secure PKCE code verifier.
  ///
  /// Uses [byteLength] random bytes (default 64 -> 86 base64url characters,
  /// within the RFC 7636 range of 43–128 characters).
  static String createCodeVerifier({int byteLength = 64, math.Random? random}) {
    if (byteLength < 32 || byteLength > 96) {
      throw RangeError.range(
        byteLength,
        32,
        96,
        'byteLength',
        'RFC 7636 requires verifier length between 43 and 128 characters '
            '(32..96 random bytes).',
      );
    }
    final rand = random ?? math.Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => rand.nextInt(256));
    return _base64UrlNoPadding(bytes);
  }

  /// Derives the RFC 7636 `S256` code challenge from [codeVerifier].
  static String createCodeChallenge(String codeVerifier) {
    final digest = sha256.convert(utf8.encode(codeVerifier));
    return _base64UrlNoPadding(digest.bytes);
  }

  /// Generates a fresh [SpotifyPkcePair] (verifier + S256 challenge).
  static SpotifyPkcePair createPair({
    int byteLength = 64,
    math.Random? random,
  }) {
    final verifier = createCodeVerifier(byteLength: byteLength, random: random);
    return SpotifyPkcePair(
      codeVerifier: verifier,
      codeChallenge: createCodeChallenge(verifier),
    );
  }

  /// Generates a cryptographically random CSRF `state` token.
  static String createAuthState({int byteLength = 16, math.Random? random}) {
    final rand = random ?? math.Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => rand.nextInt(256));
    return _base64UrlNoPadding(bytes);
  }

  /// Normalizes a comma- or whitespace-delimited [scope] string into Spotify's
  /// canonical space-delimited format.
  ///
  /// Returns `null` when [scope] is `null`, empty, or contains only delimiters.
  static String? normalizeScopes(String? scope) {
    if (scope == null) {
      return null;
    }
    final tokens = scope
        .split(RegExp(r'[\s,]+'))
        .where((token) => token.isNotEmpty)
        .toList(growable: false);
    if (tokens.isEmpty) {
      return null;
    }
    return tokens.join(' ');
  }

  /// Validates the OAuth callback [callbackUri] against [expectedState] and
  /// returns the authorization `code`.
  ///
  /// Throws [SpotifyUserCancelledException] if `error=access_denied`, or
  /// [SpotifyAuthenticationException] on state mismatch, missing code, or
  /// any other OAuth error parameter.
  static String parseCallbackUri({
    required Uri callbackUri,
    required String expectedState,
  }) {
    final params = callbackUri.queryParameters;
    final returnedState = params['state'];
    if (returnedState != expectedState) {
      throw const SpotifyAuthenticationException(
        'OAuth state mismatch. Possible CSRF or stale authorization response.',
        code: 'invalid_state',
      );
    }

    final errorParam = params['error'];
    if (errorParam != null && errorParam.isNotEmpty) {
      final description = params['error_description'];
      final message = (description != null && description.isNotEmpty)
          ? description
          : errorParam;
      if (errorParam == 'access_denied') {
        throw SpotifyUserCancelledException(
          message == 'access_denied'
              ? 'User cancelled Spotify authorization'
              : message,
          code: 'access_denied',
        );
      }
      throw SpotifyAuthenticationException(message, code: errorParam);
    }

    final code = params['code'];
    if (code == null || code.isEmpty) {
      throw const SpotifyAuthenticationException(
        'Missing authorization code in Spotify callback.',
        code: 'missing_code',
      );
    }

    return code;
  }

  static String _base64UrlNoPadding(List<int> bytes) {
    return base64Url.encode(bytes).replaceAll('=', '');
  }
}
