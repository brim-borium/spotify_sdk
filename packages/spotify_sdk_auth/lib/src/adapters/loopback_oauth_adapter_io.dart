import 'dart:async';
import 'dart:io';

import 'package:spotify_sdk_auth/src/adapters/spotify_oauth_adapter.dart';
import 'package:spotify_sdk_auth/src/exceptions/spotify_exceptions.dart';
import 'package:spotify_sdk_auth/src/pkce/redirect_uri_validator.dart';

/// Desktop / CLI [SpotifyOAuthAdapter] that receives Spotify's PKCE callback
/// over an ephemeral loopback `HttpServer` (`127.0.0.1` or `[::1]`).
///
/// Enforces Spotify's redirect URI security requirements via
/// [RedirectUriValidator], rejecting `http://localhost` with a clear error
/// message.
class LoopbackOAuthAdapter implements SpotifyOAuthAdapter {
  /// Creates a [LoopbackOAuthAdapter].
  const new({
    required this.launchUrl,
    this.timeout = const Duration(minutes: 5),
    this.useEphemeralPort = true,
    this.successHtml,
    this.errorHtml,
  });

  /// Callback used to open the authorization URI in the user's system browser.
  final FutureOr<void> Function(Uri authorizationUri) launchUrl;

  /// Maximum time to wait for the OAuth callback before timing out and closing
  /// the local loopback server.
  final Duration timeout;

  /// When `true` (default), binds port `0` so the OS assigns an available
  /// ephemeral port (supported by Spotify PKCE on loopback IPs). Set to
  /// `false` to bind the explicit port declared on `redirectUri`.
  final bool useEphemeralPort;

  /// Optional HTML page displayed when authorization succeeds.
  final String? successHtml;

  /// Optional HTML page displayed when Spotify returns an OAuth error.
  final String? errorHtml;

  static const String _defaultSuccessHtml = '''
<!DOCTYPE html>
<html>
  <head><meta charset="utf-8"><title>Spotify Authorization Complete</title></head>
  <body>
    <h2>Authorization complete</h2>
    <p>You can close this window and return to the application.</p>
  </body>
</html>
''';

  static const String _defaultErrorHtml = '''
<!DOCTYPE html>
<html>
  <head><meta charset="utf-8"><title>Spotify Authorization Failed</title></head>
  <body>
    <h2>Authorization did not complete</h2>
    <p>You can close this window and return to the application.</p>
  </body>
</html>
''';

  @override
  Future<SpotifyAuthorizationResult> authorize({
    required Uri redirectUri,
    required Uri Function(Uri effectiveRedirectUri) buildAuthorizationUri,
  }) async {
    final validated = RedirectUriValidator.validateUri(
      redirectUri,
      requireLoopback: true,
    );

    final normalizedHost = validated.host.toLowerCase();
    final isIpv6 = normalizedHost == '::1' || normalizedHost == '[::1]';
    final bindAddress = isIpv6
        ? InternetAddress.loopbackIPv6
        : InternetAddress.loopbackIPv4;
    final bindPort = (!useEphemeralPort && validated.hasPort)
        ? validated.port
        : 0;

    final HttpServer server;
    try {
      server = await HttpServer.bind(bindAddress, bindPort);
    } on SocketException catch (e) {
      throw SpotifyAuthenticationException(
        'Failed to bind loopback callback server on '
        '${bindAddress.address}:$bindPort: ${e.message}',
        code: 'loopback_bind_error',
        cause: e,
      );
    }

    final expectedPath = _normalizePath(validated.path);
    final effectiveRedirectUri = validated.replace(
      port: server.port,
      path: expectedPath,
    );

    final callbackCompleter = Completer<Uri>();
    StreamSubscription<HttpRequest>? subscription;

    try {
      subscription = server.listen(
        (request) async {
          final requestPath = _normalizePath(request.uri.path);
          if (requestPath != expectedPath) {
            request.response.statusCode = HttpStatus.notFound;
            await request.response.close();
            return;
          }

          if (request.method != 'GET') {
            request.response.statusCode = HttpStatus.methodNotAllowed;
            await request.response.close();
            return;
          }

          final params = request.uri.queryParameters;
          final isOAuthCallback =
              params.containsKey('code') ||
              params.containsKey('error') ||
              params.containsKey('state');
          if (!isOAuthCallback) {
            request.response.statusCode = HttpStatus.badRequest;
            await request.response.close();
            return;
          }

          final hasError = params.containsKey('error');
          request.response
            ..statusCode = hasError ? HttpStatus.badRequest : HttpStatus.ok
            ..headers.contentType = ContentType.html
            ..write(
              hasError
                  ? (errorHtml ?? _defaultErrorHtml)
                  : (successHtml ?? _defaultSuccessHtml),
            );
          await request.response.close();

          if (!callbackCompleter.isCompleted) {
            final fullCallbackUri = effectiveRedirectUri.replace(
              queryParameters: params,
            );
            callbackCompleter.complete(fullCallbackUri);
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!callbackCompleter.isCompleted) {
            callbackCompleter.completeError(
              SpotifyAuthenticationException(
                'Loopback callback server error: $error',
                code: 'loopback_server_error',
                cause: error,
              ),
              stackTrace,
            );
          }
        },
      );

      final authorizationUri = buildAuthorizationUri(effectiveRedirectUri);
      try {
        await launchUrl(authorizationUri);
      } on SpotifyException {
        rethrow;
      } on Exception catch (e) {
        throw SpotifyAuthenticationException(
          'Failed to launch Spotify authorization URL: $e',
          code: 'launch_failed',
          cause: e,
        );
      }

      final callbackUri = await callbackCompleter.future.timeout(
        timeout,
        onTimeout: () {
          throw SpotifyAuthenticationException(
            'Timed out waiting for Spotify authorization callback after '
            '${timeout.inSeconds}s.',
            code: 'authentication_timeout',
          );
        },
      );

      return SpotifyAuthorizationResult(
        callbackUri: callbackUri,
        effectiveRedirectUri: effectiveRedirectUri,
      );
    } finally {
      await subscription?.cancel();
      await server.close(force: true);
    }
  }

  static String _normalizePath(String path) {
    if (path.isEmpty) {
      return '/';
    }
    return path.startsWith('/') ? path : '/$path';
  }
}
