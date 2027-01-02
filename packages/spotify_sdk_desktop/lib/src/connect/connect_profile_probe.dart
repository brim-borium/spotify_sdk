import 'dart:convert';

import 'package:spotify_sdk_desktop/src/connect/connect_state_mapper.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';
import 'package:spotify_sdk_web_api/player.dart';

final Uri _currentUserProfileUri = Uri.https('api.spotify.com', '/v1/me');

/// Probes `/v1/me` to derive [Capabilities] from the user's `product` field
/// when present.
///
/// Treats HTTP `403` scope/allowlist errors as non-fatal (`null`) so playback
/// connect can proceed via `/v1/me/player`, while honoring [rethrowAuth401]
/// for genuine authentication failures.
Future<Capabilities?> fetchDesktopProfileCapabilities({
  required SpotifyWebApiHttpClient webApiHttpClient,
  required bool rethrowAuth401,
}) async {
  try {
    final response = await webApiHttpClient.get(_currentUserProfileUri);
    if (response.body.trim().isEmpty) {
      return null;
    }
    final dynamic decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      return parseCapabilitiesFromProfileJson(decoded);
    }
    return null;
  } on SpotifyPremiumRequiredException {
    return Capabilities(canPlayOnDemand: false);
  } on SpotifyAuthenticationException catch (e) {
    if (_isForbiddenAuthError(e) || !rethrowAuth401) {
      return null;
    }
    rethrow;
  } on SpotifyException {
    if (rethrowAuth401) {
      rethrow;
    }
    return null;
  } on FormatException {
    return null;
  } on Exception {
    if (rethrowAuth401) {
      rethrow;
    }
    return null;
  }
}

bool _isForbiddenAuthError(SpotifyAuthenticationException error) {
  if ((error.code ?? '').toUpperCase() == 'HTTP_403') {
    return true;
  }
  final details = error.details;
  if (details is String && details.trim().isNotEmpty) {
    try {
      final dynamic decoded = jsonDecode(details);
      if (decoded is Map<String, dynamic>) {
        final dynamic errObj = decoded['error'];
        if (errObj is Map<String, dynamic> && errObj['status'] == 403) {
          return true;
        }
      }
    } on FormatException {
      // Non-JSON details; fall through to non-403.
    }
  }
  return false;
}
