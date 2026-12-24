import 'package:flutter/services.dart';
import 'package:spotify_sdk_auth/exceptions.dart';

export 'package:spotify_sdk_auth/exceptions.dart';

/// Translates Flutter [PlatformException] and [MissingPluginException] errors
/// into the shared pure-Dart [SpotifyException] hierarchy.
abstract final class SpotifyPlatformExceptionMapper {
  /// Translates any [Exception] (including [PlatformException] and
  /// [MissingPluginException]) into a specific [SpotifyException] subclass.
  static SpotifyException fromException(Exception e) {
    if (e is SpotifyException) {
      return e;
    }
    if (e is MissingPluginException) {
      return SpotifyUnimplementedException(
        e.message ?? 'Method not implemented on this platform',
        cause: e,
      );
    }
    if (e is PlatformException) {
      return fromPlatformException(e);
    }
    return SpotifyException.fromException(e);
  }

  /// Translates a Flutter [PlatformException] by its error code, message, and
  /// details into the matching [SpotifyException] subclass.
  static SpotifyException fromPlatformException(PlatformException e) {
    return SpotifyException.fromErrorCode(
      code: e.code,
      message: e.message,
      details: e.details,
      cause: e,
    );
  }
}
