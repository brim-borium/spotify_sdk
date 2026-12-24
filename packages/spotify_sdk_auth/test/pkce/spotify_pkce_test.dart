import 'dart:math' as math;

import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:test/test.dart';

void main() {
  group('SpotifyPkce', () {
    test('createCodeVerifier produces RFC 7636 compliant URL-safe string', () {
      final verifier = SpotifyPkce.createCodeVerifier();
      expect(verifier.length, inInclusiveRange(43, 128));
      expect(verifier, matches(RegExp(r'^[A-Za-z0-9\-_]+$')));
      expect(verifier, isNot(contains('=')));
    });

    test('createCodeVerifier is deterministic when given seeded Random', () {
      final v1 = SpotifyPkce.createCodeVerifier(random: math.Random(42));
      final v2 = SpotifyPkce.createCodeVerifier(random: math.Random(42));
      expect(v1, equals(v2));
    });

    test('createCodeVerifier rejects out-of-range byte lengths', () {
      expect(
        () => SpotifyPkce.createCodeVerifier(byteLength: 16),
        throwsRangeError,
      );
      expect(
        () => SpotifyPkce.createCodeVerifier(byteLength: 100),
        throwsRangeError,
      );
    });

    test('createCodeChallenge matches RFC 7636 Appendix B test vector', () {
      const verifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
      const expectedChallenge = 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM';

      expect(
        SpotifyPkce.createCodeChallenge(verifier),
        equals(expectedChallenge),
      );
    });

    test('createPair generates consistent verifier and S256 challenge', () {
      final pair = SpotifyPkce.createPair(random: math.Random(7));
      expect(pair.codeChallengeMethod, equals('S256'));
      expect(
        pair.codeChallenge,
        equals(SpotifyPkce.createCodeChallenge(pair.codeVerifier)),
      );
    });

    test('createAuthState generates URL-safe unpadded random state', () {
      final state = SpotifyPkce.createAuthState(random: math.Random(99));
      expect(state, isNotEmpty);
      expect(state, matches(RegExp(r'^[A-Za-z0-9\-_]+$')));
    });

    test(
      'normalizeScopes trims and normalizes comma/whitespace delimiters',
      () {
        expect(SpotifyPkce.normalizeScopes(null), isNull);
        expect(SpotifyPkce.normalizeScopes(''), isNull);
        expect(SpotifyPkce.normalizeScopes(' ,  , \t\n '), isNull);
        expect(
          SpotifyPkce.normalizeScopes(
            'app-remote-control, user-read-email ,playlist-read-private',
          ),
          equals('app-remote-control user-read-email playlist-read-private'),
        );
        expect(
          SpotifyPkce.normalizeScopes('streaming   user-read-private'),
          equals('streaming user-read-private'),
        );
      },
    );

    group('parseCallbackUri', () {
      test('returns authorization code when state matches', () {
        final code = SpotifyPkce.parseCallbackUri(
          callbackUri: Uri.parse(
            'http://127.0.0.1:8080/callback?code=auth_123&state=st_1',
          ),
          expectedState: 'st_1',
        );
        expect(code, equals('auth_123'));
      });

      test('throws SpotifyAuthenticationException on state mismatch', () {
        expect(
          () => SpotifyPkce.parseCallbackUri(
            callbackUri: Uri.parse(
              'http://127.0.0.1:8080/callback?code=auth_123&state=wrong',
            ),
            expectedState: 'expected',
          ),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'invalid_state',
            ),
          ),
        );
      });

      test('throws SpotifyUserCancelledException on access_denied', () {
        expect(
          () => SpotifyPkce.parseCallbackUri(
            callbackUri: Uri.parse(
              'http://127.0.0.1:8080/callback?error=access_denied&state=st_1',
            ),
            expectedState: 'st_1',
          ),
          throwsA(
            isA<SpotifyUserCancelledException>()
                .having((e) => e.code, 'code', 'access_denied')
                .having(
                  (e) => e.message,
                  'message',
                  'User cancelled Spotify authorization',
                ),
          ),
        );

        expect(
          () => SpotifyPkce.parseCallbackUri(
            callbackUri: Uri.parse(
              'http://127.0.0.1:8080/callback?error=access_denied'
              '&error_description=Denied+by+user&state=st_1',
            ),
            expectedState: 'st_1',
          ),
          throwsA(
            isA<SpotifyUserCancelledException>().having(
              (e) => e.message,
              'message',
              'Denied by user',
            ),
          ),
        );
      });

      test('throws SpotifyAuthenticationException on other OAuth errors', () {
        expect(
          () => SpotifyPkce.parseCallbackUri(
            callbackUri: Uri.parse(
              'http://127.0.0.1:8080/callback?error=invalid_scope'
              '&error_description=Unknown+scope&state=st_1',
            ),
            expectedState: 'st_1',
          ),
          throwsA(
            isA<SpotifyAuthenticationException>()
                .having((e) => e.code, 'code', 'invalid_scope')
                .having((e) => e.message, 'message', 'Unknown scope'),
          ),
        );
      });

      test('throws SpotifyAuthenticationException when code is missing', () {
        expect(
          () => SpotifyPkce.parseCallbackUri(
            callbackUri: Uri.parse('http://127.0.0.1:8080/callback?state=st_1'),
            expectedState: 'st_1',
          ),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.code,
              'code',
              'missing_code',
            ),
          ),
        );
      });
    });
  });
}
