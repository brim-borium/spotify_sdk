import 'dart:convert';

import 'package:spotify_sdk_auth/exceptions.dart';
import 'package:test/test.dart';

void main() {
  group('Pure-Dart SpotifyException hierarchy', () {
    test(
      'fromException returns SpotifyException unchanged or wraps generic',
      () {
        const existing = SpotifyAuthenticationException('already typed');
        expect(SpotifyException.fromException(existing), same(existing));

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
        SpotifyException.fromErrorCode(code: 'invalid_redirect_uri'),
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
      final quotaEx = quota as SpotifyQuotaExceededException;
      expect(quotaEx.retryAfter, equals(const Duration(milliseconds: 2500)));
      expect(quotaEx.message, equals('Quota exceeded'));
      expect(quotaEx.guidance, contains('Wait 2s before retrying'));
      expect(quotaEx.guidance, contains('tight retry loops'));
      expect(quotaEx.toString(), contains('[retryAfter: 2s]'));

      final quotaNoRetryAfter = SpotifyException.fromHttpResponse(
        statusCode: 429,
        body: jsonEncode({
          'error': {'message': 'Quota exceeded', 'reason': 'QUOTA_EXCEEDED'},
        }),
      ) as SpotifyQuotaExceededException;
      expect(quotaNoRetryAfter.message, equals('Quota exceeded'));
      expect(quotaNoRetryAfter.guidance, contains('Pause polling'));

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

      final volumeDisallow = SpotifyException.fromHttpResponse(
        statusCode: 403,
        domain: SpotifyErrorDomain.playback,
        body: jsonEncode({
          'error': {
            'status': 403,
            'message': 'Player command failed: Cannot control device volume',
            'reason': 'VOLUME_CONTROL_DISALLOW',
          },
        }),
      );
      expect(volumeDisallow, isA<SpotifyPlaybackException>());
      expect(volumeDisallow.code, equals('VOLUME_CONTROL_DISALLOW'));

      for (final reason in const [
        'SKIPPING_PREV_DISALLOW',
        'RESTRICTION_VIOLATED',
        'DEVICE_NOT_CONTROLLABLE',
        'ALREADY_PLAYING',
        'ALREADY_PAUSED',
        'NOT_PAUSED',
        'NO_PREV_TRACK',
        'NO_NEXT_TRACK',
        'NO_SPECIFIC_TRACK',
        'NOT_PLAYING_LOCALLY',
        'NOT_PLAYING_TRACK',
        'NOT_PLAYING_CONTEXT',
        'ENDLESS_CONTEXT',
      ]) {
        final restriction = SpotifyException.fromHttpResponse(
          statusCode: 403,
          domain: SpotifyErrorDomain.playback,
          body: jsonEncode({
            'error': {
              'status': 403,
              'message': 'Player command failed: $reason',
              'reason': reason,
            },
          }),
        );
        expect(
          restriction,
          isA<SpotifyPlaybackException>(),
          reason:
              'Expected HTTP 403 $reason to map to SpotifyPlaybackException',
        );
        expect(restriction.code, equals(reason));
      }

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

    test(
      'native error code contract covers every Android and iOS mapper constant '
      'with cross-platform parity',
      () {
        // Every constant in Android SpotifyErrorMapper.kt (31 const vals +
        // 9 mapConnectionFailure codes).
        final androidErrorContract = <String, Matcher>{
          'errorConnecting': isA<SpotifyConnectionException>(),
          'errorDisconnecting': isA<SpotifyConnectionException>(),
          'authenticationError': isA<SpotifyAuthenticationException>(),
          'invalid_redirect_uri': isA<SpotifyAuthenticationException>(),
          'authenticationCancelled': isA<SpotifyUserCancelledException>(),
          'errorPendingOperation': isA<SpotifyConnectionException>(),
          'spotifyAppRemoteNull': isA<SpotifyConnectionException>(),
          'errorConnectSwitchToLocalDevice': isA<SpotifyConnectionException>(),
          'crossfadeStateError': isA<SpotifyPlaybackException>(),
          'PlayerStateError': isA<SpotifyPlaybackException>(),
          'playError': isA<SpotifyPlaybackException>(),
          'pauseError': isA<SpotifyPlaybackException>(),
          'queueError': isA<SpotifyPlaybackException>(),
          'resumeError': isA<SpotifyPlaybackException>(),
          'seekToError': isA<SpotifyPlaybackException>(),
          'seekToRelativePositionError': isA<SpotifyPlaybackException>(),
          'setPodcastPlaybackSpeedError': isA<SpotifyPlaybackException>(),
          'skipNextError': isA<SpotifyPlaybackException>(),
          'skipPreviousError': isA<SpotifyPlaybackException>(),
          'skipToIndexError': isA<SpotifyPlaybackException>(),
          'toggleShuffleError': isA<SpotifyPlaybackException>(),
          'setShuffleError': isA<SpotifyPlaybackException>(),
          'toggleRepeatError': isA<SpotifyPlaybackException>(),
          'setRepeatModeError': isA<SpotifyPlaybackException>(),
          'addToLibraryError': isA<SpotifyLibraryException>(),
          'removeFromLibraryError': isA<SpotifyLibraryException>(),
          'getCapabilitiesError': isA<SpotifyLibraryException>(),
          'getLibraryStateError': isA<SpotifyLibraryException>(),
          'getImageError': isA<SpotifyImageException>(),
          'getRecommendedContentItemsError': isA<SpotifyPlaybackException>(),
          'getChildrenOfContentItemError': isA<SpotifyPlaybackException>(),
          'playContentItemError': isA<SpotifyPlaybackException>(),
          // Android mapConnectionFailure codes:
          'SpotifyDisconnectedException': isA<SpotifyConnectionException>(),
          'CouldNotFindSpotifyApp': isA<SpotifyNotInstalledException>(),
          'AuthenticationFailedException':
              isA<SpotifyAuthenticationException>(),
          'UserNotAuthorizedException': isA<SpotifyAuthenticationException>(),
          'UnsupportedFeatureVersionException':
              isA<SpotifyUnimplementedException>(),
          'OfflineModeException': isA<SpotifyConnectionException>(),
          'NotLoggedInException': isA<SpotifyAuthenticationException>(),
          'SpotifyRemoteServiceException': isA<SpotifyConnectionException>(),
          'errorConnection': isA<SpotifyConnectionException>(),
        };

        for (final entry in androidErrorContract.entries) {
          expect(
            SpotifyException.fromErrorCode(code: entry.key),
            entry.value,
            reason: 'Android error code "${entry.key}" classification',
          );
        }

        // Every constant in iOS SpotifyErrorMapper.swift (SpotifyErrorCode).
        final iosErrorContract = <String, Matcher>{
          'spotifyNotInstalled': isA<SpotifyNotInstalledException>(),
          'authorizationFailed': isA<SpotifyAuthenticationException>(),
          'authenticationError': isA<SpotifyAuthenticationException>(),
          'invalid_redirect_uri': isA<SpotifyAuthenticationException>(),
          'authenticationTokenError': isA<SpotifyAuthenticationException>(),
          'authenticationCancelled': isA<SpotifyUserCancelledException>(),
          'errorConnecting': isA<SpotifyConnectionException>(),
          'errorConnection': isA<SpotifyConnectionException>(),
          'spotifyConnectionTerminated': isA<SpotifyConnectionException>(),
          'spotifyAppRemoteNull': isA<SpotifyConnectionException>(),
          'PlayerAPI Error': isA<SpotifyPlaybackException>(),
          'setPodcastPlaybackSpeedError': isA<SpotifyPlaybackException>(),
          'libraryError': isA<SpotifyLibraryException>(),
          'getCapabilitiesError': isA<SpotifyLibraryException>(),
          'fetchLibraryStateError': isA<SpotifyLibraryException>(),
          'ImageAPI Error': isA<SpotifyImageException>(),
          'contentApiError': isA<SpotifyPlaybackException>(),
          'playContentItemError': isA<SpotifyPlaybackException>(),
          'Unimplemented': isA<SpotifyUnimplementedException>(),
          'Argument Error': isA<SpotifyGeneralException>(),
        };

        for (final entry in iosErrorContract.entries) {
          expect(
            SpotifyException.fromErrorCode(code: entry.key),
            entry.value,
            reason: 'iOS error code "${entry.key}" classification',
          );
        }

        // Explicit cross-platform parity pairs for identical domain failures.
        const parityPairs = <String, (String androidCode, String iosCode)>{
          'spotifyNotInstalled': (
            'CouldNotFindSpotifyApp',
            'spotifyNotInstalled',
          ),
          'authCancelled': (
            'authenticationCancelled',
            'authenticationCancelled',
          ),
          'authFailed': (
            'AuthenticationFailedException',
            'authenticationError',
          ),
          'invalidRedirectUri': (
            'invalid_redirect_uri',
            'invalid_redirect_uri',
          ),
          'appRemoteNull': ('spotifyAppRemoteNull', 'spotifyAppRemoteNull'),
          'connectionLost': (
            'SpotifyDisconnectedException',
            'spotifyConnectionTerminated',
          ),
          'getCrossfadeState': ('crossfadeStateError', 'PlayerAPI Error'),
          'getPlayerState': ('PlayerStateError', 'PlayerAPI Error'),
          'play': ('playError', 'PlayerAPI Error'),
          'setPodcastPlaybackSpeed': (
            'setPodcastPlaybackSpeedError',
            'setPodcastPlaybackSpeedError',
          ),
          'addToLibrary': ('addToLibraryError', 'libraryError'),
          'getCapabilities': ('getCapabilitiesError', 'getCapabilitiesError'),
          'getLibraryState': ('getLibraryStateError', 'fetchLibraryStateError'),
          'getImage': ('getImageError', 'ImageAPI Error'),
          'getRecommendedContentItems': (
            'getRecommendedContentItemsError',
            'contentApiError',
          ),
          'getChildrenOfContentItem': (
            'getChildrenOfContentItemError',
            'contentApiError',
          ),
          'playContentItem': ('playContentItemError', 'playContentItemError'),
        };

        for (final entry in parityPairs.entries) {
          final (androidCode, iosCode) = entry.value;
          final androidEx = SpotifyException.fromErrorCode(code: androidCode);
          final iosEx = SpotifyException.fromErrorCode(code: iosCode);
          expect(
            androidEx.runtimeType,
            equals(iosEx.runtimeType),
            reason:
                'Parity mismatch for ${entry.key}: '
                'Android "$androidCode" (${androidEx.runtimeType}) vs '
                'iOS "$iosCode" (${iosEx.runtimeType})',
          );
        }
      },
    );
  });
}
