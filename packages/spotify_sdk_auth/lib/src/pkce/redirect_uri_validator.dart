import 'package:spotify_sdk_auth/src/exceptions/spotify_exceptions.dart';

/// Validates OAuth redirect URIs against Spotify's redirect URI security rules.
///
/// Enforces Spotify's ban on `http://localhost` (and `localhost` loopback
/// aliases) in favor of explicit loopback IP addresses (`http://127.0.0.1` or
/// `http://[::1]`).
abstract final class RedirectUriValidator {
  /// Returns `true` if [host] is an explicit Spotify-compliant loopback IP
  /// address (`127.0.0.1` or `::1`).
  static bool isLoopbackIpHost(String host) {
    final normalized = _normalizeHost(host);
    return normalized == '127.0.0.1' || normalized == '::1';
  }

  /// Returns `true` if [host] is `localhost` or a `.localhost` subdomain.
  static bool isLocalhostHost(String host) {
    final normalized = _normalizeHost(host);
    return normalized == 'localhost' || normalized.endsWith('.localhost');
  }

  /// Parses and validates [redirectUrl] according to Spotify's redirect URI
  /// security requirements.
  ///
  /// - Rejects empty/malformed URIs or URIs without a scheme.
  /// - Rejects `http://localhost` (and `*.localhost`) with an actionable
  ///   [SpotifyAuthenticationException] pointing to `http://127.0.0.1` or
  ///   `http://[::1]`.
  /// - Rejects non-loopback `http://` URIs (HTTPS is required for non-loopback
  ///   web hosts).
  /// - When [requireLoopback] is `true`, additionally requires `http` scheme
  ///   with an explicit loopback IP (`127.0.0.1` or `::1`).
  static Uri validate(String redirectUrl, {bool requireLoopback = false}) {
    final trimmed = redirectUrl.trim();
    if (trimmed.isEmpty) {
      throw const SpotifyAuthenticationException(
        'Redirect URI must not be empty.',
        code: 'invalid_redirect_uri',
      );
    }

    final Uri uri;
    try {
      uri = Uri.parse(trimmed);
    } on FormatException catch (e) {
      throw SpotifyAuthenticationException(
        'Redirect URI "$trimmed" is not a valid URI: ${e.message}',
        code: 'invalid_redirect_uri',
        cause: e,
      );
    }

    return validateUri(uri, requireLoopback: requireLoopback);
  }

  /// Validates a parsed [Uri] against Spotify's redirect URI security rules.
  static Uri validateUri(Uri uri, {bool requireLoopback = false}) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme.isEmpty) {
      throw SpotifyAuthenticationException(
        'Redirect URI "$uri" must include a scheme (e.g. '
        'http://127.0.0.1/callback, https://example.com/callback, or a '
        'custom app scheme).',
        code: 'invalid_redirect_uri',
      );
    }

    if (isLocalhostHost(uri.host)) {
      throw SpotifyAuthenticationException(
        'Spotify forbids "localhost" redirect URIs ("$uri"). Use an explicit '
        'loopback IP instead, such as "http://127.0.0.1:8080/callback" or '
        '"http://[::1]:8080/callback".',
        code: 'invalid_redirect_uri',
      );
    }

    if (requireLoopback) {
      if (scheme != 'http' || !isLoopbackIpHost(uri.host)) {
        throw SpotifyAuthenticationException(
          'Loopback redirect URI "$uri" must use the "http" scheme with an '
          'explicit loopback IP host ("127.0.0.1" or "[::1]"), e.g. '
          '"http://127.0.0.1/callback".',
          code: 'invalid_redirect_uri',
        );
      }
      return uri;
    }

    if (scheme == 'http' && !isLoopbackIpHost(uri.host)) {
      throw SpotifyAuthenticationException(
        'Insecure "http://" redirect URI "$uri" is only allowed for explicit '
        'loopback IP addresses ("127.0.0.1" or "[::1]"). Use "https://" or '
        'an explicit loopback IP.',
        code: 'invalid_redirect_uri',
      );
    }

    return uri;
  }

  static String _normalizeHost(String host) {
    final lower = host.trim().toLowerCase();
    if (lower.startsWith('[') && lower.endsWith(']')) {
      return lower.substring(1, lower.length - 1);
    }
    return lower;
  }
}
