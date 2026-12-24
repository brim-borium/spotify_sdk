import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotify_sdk_platform_interface/exceptions/spotify_exceptions.dart';

void main() {
  group('SpotifyException mapping', () {
    test('fromException returns existing SpotifyException unchanged', () {
      const original = SpotifyPlaybackException('Already mapped');
      expect(SpotifyException.fromException(original), same(original));
    });

    test(
      'fromException wraps generic Exception as SpotifyGeneralException',
      () {
        final err = Exception('generic boom');
        final ex = SpotifyException.fromException(err);

        expect(ex, isA<SpotifyGeneralException>());
        expect(ex.cause, same(err));
      },
    );

    test('deprecated SpotifyException.fromPlatformException and fromException '
        'remain compatible with Flutter PlatformException and '
        'MissingPluginException', () {
      final pe = PlatformException(
        code: 'spotifyNotInstalled',
        message: 'Spotify app is not installed',
      );
      // Verify deprecated backwards-compatibility shim still maps cleanly.
      // ignore: deprecated_member_use
      final fromShim = SpotifyException.fromPlatformException(pe);
      expect(fromShim, isA<SpotifyNotInstalledException>());
      expect(fromShim.cause, same(pe));

      final fromGeneric = SpotifyException.fromException(pe);
      expect(fromGeneric, isA<SpotifyNotInstalledException>());
      expect(fromGeneric.cause, same(pe));

      final mpe = MissingPluginException('Not implemented');
      final fromMissing = SpotifyException.fromException(mpe);
      expect(fromMissing, isA<SpotifyUnimplementedException>());
      expect(fromMissing.message, equals('Not implemented'));
      expect(fromMissing.cause, same(mpe));
    });

    test('maps not installed codes to SpotifyNotInstalledException', () {
      final pe = PlatformException(
        code: 'spotifyNotInstalled',
        message: 'Spotify app is not installed',
      );
      final ex = SpotifyPlatformExceptionMapper.fromPlatformException(pe);

      expect(ex, isA<SpotifyNotInstalledException>());
      expect(ex.message, equals('Spotify app is not installed'));
      expect(ex.code, equals('spotifyNotInstalled'));
      expect(ex.cause, equals(pe));
    });

    test(
      'maps CouldNotFindSpotifyApp code to SpotifyNotInstalledException',
      () {
        final pe = PlatformException(
          code: 'CouldNotFindSpotifyApp',
          message: 'The Spotify app is not installed on the device',
        );
        final ex = SpotifyPlatformExceptionMapper.fromPlatformException(pe);

        expect(ex, isA<SpotifyNotInstalledException>());
        expect(
          ex.message,
          equals('The Spotify app is not installed on the device'),
        );
        expect(ex.code, equals('CouldNotFindSpotifyApp'));
        expect(ex.cause, equals(pe));
      },
    );

    test('maps cancellation codes to SpotifyUserCancelledException', () {
      final cancelled = PlatformException(
        code: 'authenticationCancelled',
        message: 'User cancelled Spotify authentication',
      );
      final ex1 = SpotifyPlatformExceptionMapper.fromPlatformException(
        cancelled,
      );
      expect(ex1, isA<SpotifyUserCancelledException>());
      expect(ex1.code, equals('authenticationCancelled'));
      expect(ex1.cause, equals(cancelled));

      final denied = PlatformException(
        code: 'access_denied',
        message: 'User denied authorization',
      );
      final ex2 = SpotifyPlatformExceptionMapper.fromPlatformException(denied);
      expect(ex2, isA<SpotifyUserCancelledException>());
    });

    test(
      'maps quota codes to SpotifyQuotaExceededException with retryAfter',
      () {
        final pe = PlatformException(
          code: 'QUOTA_EXCEEDED',
          message: 'Quota exceeded',
          details: {'retryAfter': 120},
        );
        final ex = SpotifyPlatformExceptionMapper.fromPlatformException(pe);

        expect(ex, isA<SpotifyQuotaExceededException>());
        expect(
          (ex as SpotifyQuotaExceededException).retryAfter,
          equals(const Duration(seconds: 120)),
        );
        expect(ex.toString(), contains('[retryAfter: 120s]'));

        final peInt = PlatformException(
          code: 'quotaExceeded',
          message: 'Quota exceeded',
          details: 45,
        );
        final exInt = SpotifyPlatformExceptionMapper.fromPlatformException(
          peInt,
        ) as SpotifyQuotaExceededException;
        expect(exInt.retryAfter, equals(const Duration(seconds: 45)));

        final peDuration = PlatformException(
          code: 'quotaExceeded',
          message: 'Quota exceeded',
          details: const Duration(seconds: 10),
        );
        final exDur = SpotifyPlatformExceptionMapper.fromPlatformException(
          peDuration,
        ) as SpotifyQuotaExceededException;
        expect(exDur.retryAfter, equals(const Duration(seconds: 10)));

        final peMapStr = PlatformException(
          code: 'quotaExceeded',
          message: 'Quota exceeded',
          details: {'retry_after': '30'},
        );
        final exStr = SpotifyPlatformExceptionMapper.fromPlatformException(
          peMapStr,
        ) as SpotifyQuotaExceededException;
        expect(exStr.retryAfter, equals(const Duration(seconds: 30)));

        final peMapDur = PlatformException(
          code: 'quotaExceeded',
          message: 'Quota exceeded',
          details: {'retryAfter': const Duration(seconds: 15)},
        );
        final exMapDur = SpotifyPlatformExceptionMapper.fromPlatformException(
          peMapDur,
        ) as SpotifyQuotaExceededException;
        expect(exMapDur.retryAfter, equals(const Duration(seconds: 15)));
      },
    );

    test('maps rate limit codes to SpotifyRateLimitException', () {
      final pe = PlatformException(
        code: 'rate_limit_exceeded',
        message: 'Too many requests',
        details: {'retryAfter': 5},
      );
      final ex = SpotifyPlatformExceptionMapper.fromPlatformException(pe);

      expect(ex, isA<SpotifyRateLimitException>());
      expect(ex, isA<SpotifyRetryableException>());
      expect(
        (ex as SpotifyRateLimitException).retryAfter,
        equals(const Duration(seconds: 5)),
      );
      expect(ex.toString(), contains('[retryAfter: 5s]'));

      final peNoDetails = PlatformException(
        code: 'rate_limit_exceeded',
        message: 'Too many requests',
      );
      final exNoDetails = SpotifyPlatformExceptionMapper.fromPlatformException(
        peNoDetails,
      ) as SpotifyRateLimitException;
      expect(exNoDetails.retryAfter, isNull);

      final peOtherDetails = PlatformException(
        code: 'QUOTA_EXCEEDED',
        message: 'Quota exceeded',
        details: {'info': 'no retry hint'},
      );
      final exOtherDetails =
          SpotifyPlatformExceptionMapper.fromPlatformException(peOtherDetails)
              as SpotifyQuotaExceededException;
      expect(exOtherDetails, isA<SpotifyRetryableException>());
      expect(exOtherDetails.retryAfter, isNull);

      const noRetry = SpotifyRateLimitException('Slow down');
      expect(
        noRetry.toString(),
        equals('SpotifyRateLimitException: Slow down'),
      );
    });

    test('maps premium codes to SpotifyPremiumRequiredException', () {
      final pe = PlatformException(
        code: 'PREMIUM_REQUIRED',
        message: 'Spotify Premium required',
      );
      final ex = SpotifyPlatformExceptionMapper.fromPlatformException(pe);

      expect(ex, isA<SpotifyPremiumRequiredException>());
      expect(ex.message, equals('Spotify Premium required'));

      final accountErr = PlatformException(
        code: 'Account Error',
        message: 'Failed to validate your Spotify account',
      );
      expect(
        SpotifyPlatformExceptionMapper.fromPlatformException(accountErr),
        isA<SpotifyPremiumRequiredException>(),
      );
    });

    test('maps authentication codes to SpotifyAuthenticationException', () {
      final pe = PlatformException(
        code: 'authenticationTokenError',
        message: 'Failed to retrieve access token',
        details: 'User cancelled',
      );
      final ex = SpotifyPlatformExceptionMapper.fromPlatformException(pe);

      expect(ex, isA<SpotifyAuthenticationException>());
      expect(ex.message, equals('Failed to retrieve access token'));
      expect(ex.details, equals('User cancelled'));
      expect(ex.cause, equals(pe));
    });

    test('maps authorizationFailed code to SpotifyAuthenticationException', () {
      final pe = PlatformException(
        code: 'authorizationFailed',
        message:
            'Spotify authorization failed: unable to open the Spotify app '
            'for authorization',
      );
      final ex = SpotifyPlatformExceptionMapper.fromPlatformException(pe);

      expect(ex, isA<SpotifyAuthenticationException>());
      expect(ex.code, equals('authorizationFailed'));
      expect(ex.cause, equals(pe));
    });

    test('maps connection codes to SpotifyConnectionException', () {
      final pe = PlatformException(
        code: 'errorConnecting',
        message: 'Could not connect to Spotify remote',
      );
      final ex = SpotifyPlatformExceptionMapper.fromPlatformException(pe);

      expect(ex, isA<SpotifyConnectionException>());
      expect(ex.message, equals('Could not connect to Spotify remote'));
      expect(ex.code, equals('errorConnecting'));
    });

    test('maps playback codes to SpotifyPlaybackException', () {
      final pe = PlatformException(
        code: 'playError',
        message: 'Failed to initiate playback',
      );
      final ex = SpotifyPlatformExceptionMapper.fromPlatformException(pe);

      expect(ex, isA<SpotifyPlaybackException>());
      expect(ex.message, equals('Failed to initiate playback'));
      expect(ex.code, equals('playError'));
    });

    test('maps library codes to SpotifyLibraryException', () {
      final pe = PlatformException(
        code: 'addToLibraryError',
        message: 'Failed to add to library',
      );
      final ex = SpotifyPlatformExceptionMapper.fromPlatformException(pe);

      expect(ex, isA<SpotifyLibraryException>());
      expect(ex.message, equals('Failed to add to library'));
      expect(ex.code, equals('addToLibraryError'));
    });

    test('maps image codes to SpotifyImageException', () {
      final pe = PlatformException(
        code: 'getImageError',
        message: 'Failed to fetch image',
      );
      final ex = SpotifyPlatformExceptionMapper.fromPlatformException(pe);

      expect(ex, isA<SpotifyImageException>());
      expect(ex.message, equals('Failed to fetch image'));
      expect(ex.code, equals('getImageError'));
    });

    test('maps unimplemented PlatformException code', () {
      final pe = PlatformException(
        code: 'Unimplemented',
        message: 'Method not implemented',
      );
      final ex = SpotifyPlatformExceptionMapper.fromPlatformException(pe);

      expect(ex, isA<SpotifyUnimplementedException>());
    });

    test('maps MissingPluginException to SpotifyUnimplementedException', () {
      final mpe = MissingPluginException('No implementation found');
      final ex = SpotifyPlatformExceptionMapper.fromException(mpe);

      expect(ex, isA<SpotifyUnimplementedException>());
      expect(ex.message, equals('No implementation found'));
      expect(ex.cause, equals(mpe));
    });

    test('maps unknown codes to SpotifyGeneralException', () {
      final pe = PlatformException(
        code: 'UNKNOWN_CODE',
        message: 'An unknown error occurred',
      );
      final ex = SpotifyPlatformExceptionMapper.fromPlatformException(pe);

      expect(ex, isA<SpotifyGeneralException>());
      expect(ex.message, equals('An unknown error occurred'));
      expect(ex.code, equals('UNKNOWN_CODE'));
    });

    test('toString formats type, message, code and details', () {
      const ex = SpotifyAuthenticationException(
        'Auth failed',
        code: 'AUTH_01',
        details: 'Bad Request',
      );

      expect(
        ex.toString(),
        equals(
          'SpotifyAuthenticationException: Auth failed '
          '(code: AUTH_01) [details: Bad Request]',
        ),
      );

      const quotaNoRetry = SpotifyQuotaExceededException('Quota hit');
      expect(
        quotaNoRetry.toString(),
        equals('SpotifyQuotaExceededException: Quota hit'),
      );
    });
  });

  group('SpotifyException.fromHttpResponse', () {
    test('maps 429 without QUOTA_EXCEEDED to SpotifyRateLimitException', () {
      final ex = SpotifyException.fromHttpResponse(
        statusCode: 429,
        body: jsonEncode({
          'error': {'status': 429, 'message': 'API rate limit exceeded'},
        }),
        headers: const {'Retry-After': '12'},
      );

      expect(ex, isA<SpotifyRateLimitException>());
      final rateLimit = ex as SpotifyRateLimitException;
      expect(rateLimit.retryAfter, equals(const Duration(seconds: 12)));
      expect(rateLimit.message, equals('API rate limit exceeded'));
      expect(rateLimit.code, equals('RATE_LIMITED'));
    });

    test('maps 429 with fractional Retry-After header', () {
      final ex = SpotifyException.fromHttpResponse(
        statusCode: 429,
        body: '',
        headers: const {'retry-after': '1.5'},
      );

      expect(ex, isA<SpotifyRateLimitException>());
      expect(
        (ex as SpotifyRateLimitException).retryAfter,
        equals(const Duration(milliseconds: 1500)),
      );
    });

    test(
      'maps 429 with reason QUOTA_EXCEEDED to SpotifyQuotaExceededException',
      () {
        final ex = SpotifyException.fromHttpResponse(
          statusCode: 429,
          body: jsonEncode({
            'error': {
              'status': 429,
              'message': 'App quota exceeded',
              'reason': 'QUOTA_EXCEEDED',
            },
          }),
          headers: const {'Retry-After': '3600'},
        );

        expect(ex, isA<SpotifyQuotaExceededException>());
        final quota = ex as SpotifyQuotaExceededException;
        expect(quota.retryAfter, equals(const Duration(seconds: 3600)));
        expect(quota.code, equals('QUOTA_EXCEEDED'));
        expect(quota.message, equals('App quota exceeded'));
      },
    );

    test('maps 429 with non-empty headers lacking Retry-After to null', () {
      final ex = SpotifyException.fromHttpResponse(
        statusCode: 429,
        body: '',
        headers: const {'Content-Type': 'application/json'},
      );

      expect(ex, isA<SpotifyRateLimitException>());
      expect((ex as SpotifyRateLimitException).retryAfter, isNull);
    });

    test('maps 403 PREMIUM_REQUIRED to SpotifyPremiumRequiredException', () {
      final ex = SpotifyException.fromHttpResponse(
        statusCode: 403,
        body: jsonEncode({
          'error': {
            'status': 403,
            'message': 'Player command failed: Premium required',
            'reason': 'PREMIUM_REQUIRED',
          },
        }),
        domain: SpotifyErrorDomain.playback,
      );

      expect(ex, isA<SpotifyPremiumRequiredException>());
      expect(ex.code, equals('PREMIUM_REQUIRED'));
    });

    test(
      'maps 403 allowlist / scope error to SpotifyAuthenticationException',
      () {
        final ex = SpotifyException.fromHttpResponse(
          statusCode: 403,
          body: 'User not registered in the Developer Dashboard',
          domain: SpotifyErrorDomain.library,
        );

        expect(ex, isA<SpotifyAuthenticationException>());
        expect(
          ex.message,
          equals('User not registered in the Developer Dashboard'),
        );
        expect(ex.code, equals('HTTP_403'));
      },
    );

    test('maps 401 to SpotifyAuthenticationException', () {
      final ex = SpotifyException.fromHttpResponse(
        statusCode: 401,
        body: jsonEncode({
          'error': {'status': 401, 'message': 'The access token expired'},
        }),
      );

      expect(ex, isA<SpotifyAuthenticationException>());
      expect(ex.code, equals('HTTP_401'));
      expect(ex.message, equals('The access token expired'));
    });

    test('maps OAuth error payload format cleanly', () {
      final ex = SpotifyException.fromHttpResponse(
        statusCode: 400,
        body: jsonEncode({
          'error': 'invalid_grant',
          'error_description': 'Refresh token revoked',
        }),
        domain: SpotifyErrorDomain.auth,
      );

      expect(ex, isA<SpotifyAuthenticationException>());
      expect(ex.code, equals('invalid_grant'));
      expect(ex.message, equals('Refresh token revoked'));
    });

    test('maps top-level message/reason payload format cleanly', () {
      final ex = SpotifyException.fromHttpResponse(
        statusCode: 429,
        body: jsonEncode({
          'message': 'Quota exhausted',
          'reason': 'QUOTA_EXCEEDED',
        }),
      );

      expect(ex, isA<SpotifyQuotaExceededException>());
      expect(ex.message, equals('Quota exhausted'));
    });

    test('maps other HTTP errors according to domain hint', () {
      expect(
        SpotifyException.fromHttpResponse(
          statusCode: 400,
          domain: SpotifyErrorDomain.auth,
        ),
        isA<SpotifyAuthenticationException>(),
      );
      expect(
        SpotifyException.fromHttpResponse(
          statusCode: 404,
          domain: SpotifyErrorDomain.playback,
        ),
        isA<SpotifyPlaybackException>(),
      );
      expect(
        SpotifyException.fromHttpResponse(
          statusCode: 400,
          domain: SpotifyErrorDomain.library,
        ),
        isA<SpotifyLibraryException>(),
      );
      expect(
        SpotifyException.fromHttpResponse(
          statusCode: 503,
          domain: SpotifyErrorDomain.connection,
        ),
        isA<SpotifyConnectionException>(),
      );
      expect(
        SpotifyException.fromHttpResponse(
          statusCode: 404,
          domain: SpotifyErrorDomain.image,
        ),
        isA<SpotifyImageException>(),
      );
      expect(
        SpotifyException.fromHttpResponse(statusCode: 500),
        isA<SpotifyGeneralException>(),
      );
    });
  });
}
