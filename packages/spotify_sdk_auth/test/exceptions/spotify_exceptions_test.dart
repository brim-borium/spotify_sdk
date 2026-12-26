import 'dart:convert';

import 'package:spotify_sdk_auth/exceptions.dart';
import 'package:test/test.dart';

class PlatformException implements Exception {
  const new({required this.code, this.message, this.details});

  final String code;
  final String? message;
  final dynamic details;
}

class MissingPluginException implements Exception {
  const new([this.message]);

  final String? message;
}

void main() {
  group('Pure-Dart SpotifyException hierarchy', () {
    test(
      'fromException returns SpotifyException unchanged or wraps generic',
      () {
        const existing = SpotifyAuthenticationException('already typed');
        expect(SpotifyException.fromException(existing), same(existing));
        // Verify deprecated shim returns existing SpotifyException unchanged.
        // ignore: deprecated_member_use_from_same_package
        final fromExisting = SpotifyException.fromPlatformException(existing);
        expect(fromExisting, same(existing));

        const platformErr = PlatformException(
          code: 'spotifyNotInstalled',
          message: 'Missing Spotify app',
          details: 'android',
        );
        final mappedPlatform = SpotifyException.fromException(platformErr);
        expect(mappedPlatform, isA<SpotifyNotInstalledException>());
        expect(mappedPlatform.cause, same(platformErr));

        const missingPlugin = MissingPluginException('Unimplemented');
        final mappedMissing = SpotifyException.fromException(missingPlugin);
        expect(mappedMissing, isA<SpotifyUnimplementedException>());
        expect(mappedMissing.message, equals('Unimplemented'));

        final generic = Exception('boom');
        final wrapped = SpotifyException.fromException(generic);
        expect(wrapped, isA<SpotifyGeneralException>());
        expect(wrapped.cause, same(generic));
      },
    );

    test('fromErrorCode maps all domain categories', () {
      expect(
        SpotifyException.fromErrorCode(code: 'spotifyNotInstalled'),
        isA<SpotifyNotInstalledException>(),
      );
      expect(
        SpotifyException.fromErrorCode(code: 'access_denied'),
        isA<SpotifyUserCancelledException>(),
      );
      expect(
        SpotifyException.fromErrorCode(
          code: 'QUOTA_EXCEEDED',
          details: {'retry_after': '30'},
        ),
        isA<SpotifyQuotaExceededException>().having(
          (e) => e.retryAfter,
          'retryAfter',
          const Duration(seconds: 30),
        ),
      );
      expect(
        SpotifyException.fromErrorCode(
          code: 'rate_limit',
          details: const Duration(seconds: 15),
        ),
        isA<SpotifyRateLimitException>().having(
          (e) => e.retryAfter,
          'retryAfter',
          const Duration(seconds: 15),
        ),
      );
      expect(
        SpotifyException.fromErrorCode(code: 'PREMIUM_REQUIRED'),
        isA<SpotifyPremiumRequiredException>(),
      );
      expect(
        SpotifyException.fromErrorCode(code: 'authenticationError'),
        isA<SpotifyAuthenticationException>(),
      );
      expect(
        SpotifyException.fromErrorCode(code: 'NotLoggedInException'),
        isA<SpotifyAuthenticationException>(),
      );
      expect(
        SpotifyException.fromErrorCode(code: 'connectionLost'),
        isA<SpotifyConnectionException>(),
      );
      expect(
        SpotifyException.fromErrorCode(code: 'SO_ERROR'),
        isA<SpotifyConnectionException>(),
      );
      expect(
        SpotifyException.fromErrorCode(code: 'ECONNREFUSED'),
        isA<SpotifyConnectionException>(),
      );
      expect(
        SpotifyException.fromErrorCode(code: 'libraryError'),
        isA<SpotifyLibraryException>(),
      );
      expect(
        SpotifyException.fromErrorCode(code: 'imageError'),
        isA<SpotifyImageException>(),
      );
      expect(
        SpotifyException.fromErrorCode(code: 'playError'),
        isA<SpotifyPlaybackException>(),
      );
      expect(
        SpotifyException.fromErrorCode(code: 'Unimplemented'),
        isA<SpotifyUnimplementedException>(),
      );
      expect(
        SpotifyException.fromErrorCode(code: 'channel-error'),
        isA<SpotifyUnimplementedException>(),
      );
      expect(
        SpotifyException.fromErrorCode(code: 'unknown'),
        isA<SpotifyGeneralException>(),
      );
    });

    test('fromHttpResponse maps 401, 403, 429, and domain fallbacks', () {
      final quota = SpotifyException.fromHttpResponse(
        statusCode: 429,
        body: jsonEncode({
          'error': {'message': 'Quota exceeded', 'reason': 'QUOTA_EXCEEDED'},
        }),
        headers: {'Retry-After': '2.5'},
      );
      expect(quota, isA<SpotifyQuotaExceededException>());
      expect(
        (quota as SpotifyQuotaExceededException).retryAfter,
        equals(const Duration(milliseconds: 2500)),
      );
      expect(quota.toString(), contains('[retryAfter: 2s]'));

      final rateLimit = SpotifyException.fromHttpResponse(
        statusCode: 429,
        body: jsonEncode({'message': 'Too many requests', 'reason': 'SLOW'}),
        headers: {'retry-after': '10'},
      );
      expect(rateLimit, isA<SpotifyRateLimitException>());

      final unauth = SpotifyException.fromHttpResponse(statusCode: 401);
      expect(unauth, isA<SpotifyAuthenticationException>());

      final premium = SpotifyException.fromHttpResponse(
        statusCode: 403,
        body: jsonEncode({
          'error': {
            'message': 'Premium required',
            'reason': 'PREMIUM_REQUIRED',
          },
        }),
      );
      expect(premium, isA<SpotifyPremiumRequiredException>());

      final forbidden = SpotifyException.fromHttpResponse(
        statusCode: 403,
        body: 'plain text forbidden',
      );
      expect(forbidden, isA<SpotifyAuthenticationException>());
      expect(forbidden.message, equals('plain text forbidden'));

      for (final entry in <SpotifyErrorDomain, Matcher>{
        SpotifyErrorDomain.auth: isA<SpotifyAuthenticationException>(),
        SpotifyErrorDomain.playback: isA<SpotifyPlaybackException>(),
        SpotifyErrorDomain.library: isA<SpotifyLibraryException>(),
        SpotifyErrorDomain.connection: isA<SpotifyConnectionException>(),
        SpotifyErrorDomain.image: isA<SpotifyImageException>(),
        SpotifyErrorDomain.general: isA<SpotifyGeneralException>(),
      }.entries) {
        expect(
          SpotifyException.fromHttpResponse(statusCode: 500, domain: entry.key),
          entry.value,
        );
      }
    });
  });
}
