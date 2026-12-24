import 'dart:async';

import 'package:spotify_sdk_auth/src/adapters/spotify_oauth_adapter.dart';

/// Non-IO stub for [LoopbackOAuthAdapter].
///
/// On desktop and VM platforms (`dart:io`), [LoopbackOAuthAdapter] binds a
/// local `HttpServer` on `127.0.0.1` or `[::1]` to receive Spotify's OAuth
/// callback. On web / WASM targets, calling [authorize] throws
/// [UnsupportedError].
class LoopbackOAuthAdapter implements SpotifyOAuthAdapter {
  /// Creates a [LoopbackOAuthAdapter].
  const new({
    required this.launchUrl,
    this.timeout = const Duration(minutes: 5),
    this.useEphemeralPort = true,
    this.successHtml,
    this.errorHtml,
  });

  /// Callback used to open the authorization URI in the user's browser.
  final FutureOr<void> Function(Uri authorizationUri) launchUrl;

  /// Maximum time to wait for the OAuth callback before cancelling.
  final Duration timeout;

  /// When `true` (default), binds port `0` to obtain an OS-assigned ephemeral
  /// port unless the redirect URI explicitly requires a fixed port.
  final bool useEphemeralPort;

  /// Optional custom HTML body rendered when Spotify redirects with a code.
  final String? successHtml;

  /// Optional custom HTML body rendered when Spotify redirects with an error.
  final String? errorHtml;

  @override
  Future<SpotifyAuthorizationResult> authorize({
    required Uri redirectUri,
    required Uri Function(Uri effectiveRedirectUri) buildAuthorizationUri,
  }) {
    throw UnsupportedError(
      'LoopbackOAuthAdapter requires dart:io and is not supported on web.',
    );
  }
}
