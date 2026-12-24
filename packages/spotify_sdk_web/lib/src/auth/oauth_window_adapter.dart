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
  new();

  /// Checks if the current window is an OAuth popup child window (opened via
  /// `window.opener`) and posts the callback query parameter payload back to
  /// the opener before closing itself.
  static void handlePopupCallback() {
    try {
      final search = web.window.location.search;
      if (web.window.opener != null &&
          (search.contains('code=') || search.contains('error='))) {
        (web.window.opener as web.Window?)?.postMessage(search.toJS, '*'.toJS);
        web.window.close();
      }
    } on Object catch (_) {
      // Ignore cross-origin or non-window opener errors gracefully
    }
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
    final authPopup = web.window.open(
      authorizationUri.toString(),
      'Spotify Authorization',
    );

    String? message;
    final sub = web.window.onMessage.listen((event) {
      try {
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

    while (authPopup?.closed != true && message == null) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }

    await sub.cancel();

    if (message == null) {
      throw const SpotifyUserCancelledException(
        'User closed authentication window',
        code: 'userCancelled',
      );
    }

    if (authPopup?.closed != true) {
      authPopup?.close();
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
