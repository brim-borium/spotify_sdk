import 'dart:async';
import 'dart:js_interop';

import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:web/web.dart' as web;

/// Interface for launching the Spotify authorization popup window.
abstract class OAuthWindowAdapter {
  /// Constructs an [OAuthWindowAdapter].
  const new();

  /// Opens popup to [authorizationUri] and returns the OAuth authorization
  /// code after validating [expectedState].
  Future<String> requestAuthCode({
    required Uri authorizationUri,
    required String expectedState,
  });
}

/// Bridges a browser popup [OAuthWindowAdapter] to the shared
/// [SpotifyOAuthAdapter] contract from `spotify_sdk_auth`.
class OAuthWindowAdapterBridge implements SpotifyOAuthAdapter {
  /// Creates an [OAuthWindowAdapterBridge].
  const new(this.windowAdapter);

  /// Underlying browser popup adapter.
  final OAuthWindowAdapter windowAdapter;

  @override
  Future<SpotifyAuthorizationResult> authorize({
    required Uri redirectUri,
    required Uri Function(Uri effectiveRedirectUri) buildAuthorizationUri,
  }) async {
    final authorizationUri = buildAuthorizationUri(redirectUri);
    final expectedState = authorizationUri.queryParameters['state'] ?? '';
    final authCode = await windowAdapter.requestAuthCode(
      authorizationUri: authorizationUri,
      expectedState: expectedState,
    );
    return SpotifyAuthorizationResult(
      callbackUri: redirectUri.replace(
        queryParameters: {'code': authCode, 'state': expectedState},
      ),
      effectiveRedirectUri: redirectUri,
    );
  }
}

/// Production implementation of [OAuthWindowAdapter] using `web.window.open`.
class BrowserWindowAdapter implements OAuthWindowAdapter {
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
      // Ignore cross-origin or non-window opener errors gracefully
    }
  }

  /// Resolves the expected `MessageEvent.origin` for [authorizationUri] from
  /// its `redirect_uri` query parameter, falling back to
  /// `window.location.origin`.
  static String? expectedCallbackOrigin(
    Uri authorizationUri, {
    String? fallbackOrigin,
  }) {
    final rawRedirect = authorizationUri.queryParameters['redirect_uri'];
    if (rawRedirect != null && rawRedirect.isNotEmpty) {
      final parsed = Uri.tryParse(rawRedirect);
      if (parsed != null && parsed.hasScheme && parsed.host.isNotEmpty) {
        return parsed.origin;
      }
    }
    if (fallbackOrigin != null && fallbackOrigin.isNotEmpty) {
      return fallbackOrigin;
    }
    return null;
  }

  /// Parses raw popup callback payloads (full URI or query string) and
  /// validates them via [SpotifyPkce.parseCallbackUri].
  static String parseCallbackMessage({
    required String rawMessage,
    required String expectedState,
  }) {
    final Uri parsedMessage;
    if (rawMessage.startsWith('http://') || rawMessage.startsWith('https://')) {
      parsedMessage = Uri.parse(rawMessage);
    } else {
      final query = rawMessage.startsWith('?')
          ? rawMessage.substring(1)
          : rawMessage;
      parsedMessage = Uri(
        scheme: 'https',
        host: 'callback.spotify.invalid',
        query: query,
      );
    }

    return SpotifyPkce.parseCallbackUri(
      callbackUri: parsedMessage,
      expectedState: expectedState,
    );
  }

  @override
  Future<String> requestAuthCode({
    required Uri authorizationUri,
    required String expectedState,
  }) async {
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
        // Ignore non-string or external message events
      }
    });

    while (!authPopup.isClosed() && message == null) {
      await Future<void>.delayed(pollInterval);
    }

    await sub.cancel();

    if (message == null) {
      throw const SpotifyUserCancelledException(
        'User closed authentication window',
        code: 'userCancelled',
      );
    }

    if (!authPopup.isClosed()) {
      authPopup.close();
    }

    return parseCallbackMessage(
      rawMessage: message!,
      expectedState: expectedState,
    );
  }
}

/// Fake implementation of [OAuthWindowAdapter] for testing.
class FakeWindowAdapter implements OAuthWindowAdapter {
  /// Creates a [FakeWindowAdapter].
  new({this.authCodeToReturn = 'mock_auth_code'});

  /// Auth code to return automatically.
  final String authCodeToReturn;

  /// Last authorization URI passed to [requestAuthCode], if any.
  Uri? lastAuthorizationUri;

  /// Last expected state passed to [requestAuthCode], if any.
  String? lastExpectedState;

  @override
  Future<String> requestAuthCode({
    required Uri authorizationUri,
    required String expectedState,
  }) async {
    lastAuthorizationUri = authorizationUri;
    lastExpectedState = expectedState;
    return authCodeToReturn;
  }
}
