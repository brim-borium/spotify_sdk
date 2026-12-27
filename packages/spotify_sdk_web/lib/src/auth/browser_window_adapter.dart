import 'dart:async';
import 'dart:js_interop';

import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:web/web.dart' as web;

/// Browser popup [SpotifyOAuthAdapter] using `web.window.open` and
/// origin-verified `postMessage` callbacks.
///
/// Returns the raw callback [Uri] inside a [SpotifyCallbackAuthorizationResult]
/// so [SpotifyAuthClient] parses and validates `code`, `state`, and `error`
/// parameters exactly once.
class BrowserWindowAdapter implements SpotifyOAuthAdapter {
  /// Creates a [BrowserWindowAdapter].
  new({
    this.pollInterval = const Duration(milliseconds: 250),
    ({bool Function() isClosed, void Function() close})? Function(
      String url,
      String name,
    )?
    openWindow,
  }) : _openWindow = openWindow ?? _defaultOpenWindow;

  /// Interval between popup closure polls while waiting for `postMessage`.
  final Duration pollInterval;

  final ({bool Function() isClosed, void Function() close})? Function(
    String url,
    String name,
  )
  _openWindow;

  static ({bool Function() isClosed, void Function() close})?
  _defaultOpenWindow(String url, String name) {
    final popup = web.window.open(url, name);
    if (popup == null) {
      return null;
    }
    return (
      isClosed: () => popup.closed,
      // External JS interop members cannot be torn off.
      // ignore: unnecessary_lambdas
      close: () => popup.close(),
    );
  }

  /// Checks if the current window is an OAuth popup child window (opened via
  /// `window.opener`) and posts the callback query parameter payload back to
  /// the opener using the current origin before closing itself.
  static void handlePopupCallback() {
    try {
      final search = web.window.location.search;
      if (web.window.opener != null &&
          (search.contains('code=') || search.contains('error='))) {
        final targetOrigin = web.window.location.origin;
        (web.window.opener as web.Window?)?.postMessage(
          search.toJS,
          targetOrigin.toJS,
        );
        web.window.close();
      }
    } on Object catch (_) {
      // Ignore cross-origin or non-window opener errors gracefully.
    }
  }

  /// Resolves the expected `MessageEvent.origin` for [authorizationUri] from
  /// its `redirect_uri` query parameter, falling back to [fallbackOrigin].
  static String? expectedCallbackOrigin(
    Uri authorizationUri, {
    String? fallbackOrigin,
  }) {
    final rawRedirect = authorizationUri.queryParameters['redirect_uri'];
    if (rawRedirect != null && rawRedirect.isNotEmpty) {
      final parsed = Uri.tryParse(rawRedirect);
      final scheme = parsed?.scheme.toLowerCase();
      if (parsed != null &&
          (scheme == 'http' || scheme == 'https') &&
          parsed.host.isNotEmpty) {
        return parsed.origin;
      }
    }
    if (fallbackOrigin != null && fallbackOrigin.isNotEmpty) {
      return fallbackOrigin;
    }
    return null;
  }

  /// Converts a raw popup `postMessage` payload (full callback URI or query
  /// string) into a callback [Uri] anchored at [redirectUri] without
  /// validating OAuth parameters.
  static Uri parseCallbackUri({
    required String rawMessage,
    required Uri redirectUri,
  }) {
    if (rawMessage.startsWith('http://') || rawMessage.startsWith('https://')) {
      try {
        return Uri.parse(rawMessage);
      } on FormatException catch (e) {
        throw SpotifyAuthenticationException(
          'Malformed Spotify callback URI: ${e.message}',
          code: 'authenticationError',
          cause: e,
        );
      }
    }

    final query = rawMessage.startsWith('?')
        ? rawMessage.substring(1)
        : rawMessage;
    return redirectUri.replace(query: query);
  }

  @override
  Future<SpotifyCallbackAuthorizationResult> authorize(
    SpotifyAuthorizationRequest request,
  ) async {
    final scheme = request.redirectUri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      throw SpotifyAuthenticationException(
        'Web OAuth requires an "http://" (loopback) or "https://" redirect '
        'URI, but got "${request.redirectUri}". Use '
        '"http://127.0.0.1:<port>/callback.html" for local development.',
        code: 'invalid_redirect_uri',
      );
    }

    final authorizationUri = request.buildAuthorizationUri();
    final authPopup = _openWindow(
      authorizationUri.toString(),
      'Spotify Authorization',
    );
    if (authPopup == null) {
      throw const SpotifyAuthenticationException(
        'Spotify authorization popup was blocked by the browser.',
        code: 'popup_blocked',
      );
    }

    final expectedOrigin = expectedCallbackOrigin(
      authorizationUri,
      fallbackOrigin: web.window.location.origin,
    );

    String? message;
    final sub = web.window.onMessage.listen((event) {
      try {
        if (expectedOrigin != null && event.origin != expectedOrigin) {
          return;
        }
        final jsData = event.data;
        if (jsData != null) {
          String? data;
          try {
            data = (jsData as JSString).toDart;
          } on Object catch (_) {
            data = jsData.toString();
          }
          if (data.contains('code=') || data.contains('error=')) {
            message = data;
          }
        }
      } on Object catch (_) {
        // Ignore non-string or external message events.
      }
    });

    try {
      while (!authPopup.isClosed() && message == null) {
        await Future<void>.delayed(pollInterval);
      }
    } finally {
      await sub.cancel();
    }

    if (message == null) {
      throw const SpotifyUserCancelledException(
        'User closed authentication window',
        code: 'userCancelled',
      );
    }

    if (!authPopup.isClosed()) {
      authPopup.close();
    }

    return SpotifyCallbackAuthorizationResult(
      callbackUri: parseCallbackUri(
        rawMessage: message!,
        redirectUri: request.redirectUri,
      ),
      effectiveRedirectUri: request.redirectUri,
    );
  }
}
