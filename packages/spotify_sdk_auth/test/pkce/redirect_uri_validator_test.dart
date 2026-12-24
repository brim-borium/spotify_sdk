import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:test/test.dart';

void main() {
  group('RedirectUriValidator', () {
    test('identifies explicit loopback IP hosts and localhost aliases', () {
      expect(RedirectUriValidator.isLoopbackIpHost('127.0.0.1'), isTrue);
      expect(RedirectUriValidator.isLoopbackIpHost('::1'), isTrue);
      expect(RedirectUriValidator.isLoopbackIpHost('[::1]'), isTrue);
      expect(RedirectUriValidator.isLoopbackIpHost('localhost'), isFalse);

      expect(RedirectUriValidator.isLocalhostHost('localhost'), isTrue);
      expect(RedirectUriValidator.isLocalhostHost('LOCALHOST'), isTrue);
      expect(RedirectUriValidator.isLocalhostHost('sub.localhost'), isTrue);
      expect(RedirectUriValidator.isLocalhostHost('127.0.0.1'), isFalse);
    });

    test('accepts compliant loopback, https, and custom app schemes', () {
      expect(
        RedirectUriValidator.validate('http://127.0.0.1:8080/callback').host,
        equals('127.0.0.1'),
      );
      expect(
        RedirectUriValidator.validate(
          'http://127.0.0.1/callback',
          requireLoopback: true,
        ).host,
        equals('127.0.0.1'),
      );
      expect(
        RedirectUriValidator.validate(
          'http://[::1]:8080/callback',
          requireLoopback: true,
        ).host,
        equals('::1'),
      );
      expect(
        RedirectUriValidator.validate('https://example.com/callback').scheme,
        equals('https'),
      );
      expect(
        RedirectUriValidator.validate('myapp://spotify-callback').scheme,
        equals('myapp'),
      );
    });

    test('rejects http://localhost with actionable error message', () {
      for (final uri in [
        'http://localhost:8080/callback',
        'http://LOCALHOST/callback',
        'https://localhost:3000/callback',
        'http://dev.localhost:8080/callback',
      ]) {
        expect(
          () => RedirectUriValidator.validate(uri),
          throwsA(
            isA<SpotifyAuthenticationException>()
                .having((e) => e.code, 'code', 'invalid_redirect_uri')
                .having((e) => e.message, 'message', contains('127.0.0.1'))
                .having((e) => e.message, 'message', contains('[::1]')),
          ),
          reason: 'Expected $uri to be rejected',
        );
      }
    });

    test('rejects empty, malformed, schemeless, and insecure http URIs', () {
      expect(
        () => RedirectUriValidator.validate('   '),
        throwsA(isA<SpotifyAuthenticationException>()),
      );
      expect(
        () => RedirectUriValidator.validate('http://[::1'),
        throwsA(isA<SpotifyAuthenticationException>()),
      );
      expect(
        () => RedirectUriValidator.validate('/callback'),
        throwsA(isA<SpotifyAuthenticationException>()),
      );
      expect(
        () => RedirectUriValidator.validate('http://example.com/callback'),
        throwsA(isA<SpotifyAuthenticationException>()),
      );
    });

    test('enforces http loopback IP when requireLoopback is true', () {
      expect(
        () => RedirectUriValidator.validate(
          'https://127.0.0.1:8080/callback',
          requireLoopback: true,
        ),
        throwsA(isA<SpotifyAuthenticationException>()),
      );
      expect(
        () => RedirectUriValidator.validate(
          'https://example.com/callback',
          requireLoopback: true,
        ),
        throwsA(isA<SpotifyAuthenticationException>()),
      );
      expect(
        () => RedirectUriValidator.validate(
          'myapp://callback',
          requireLoopback: true,
        ),
        throwsA(isA<SpotifyAuthenticationException>()),
      );
    });
  });
}
