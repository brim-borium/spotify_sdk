import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:test/test.dart';

void main() {
  group('SpotifyToken', () {
    const token = SpotifyToken(
      clientId: 'client_123',
      accessToken: 'secret_access_token',
      refreshToken: 'secret_refresh_token',
      expiry: 1700003600,
      scope: 'streaming user-read-email',
    );

    test('serializes and deserializes JSON cleanly', () {
      final json = token.toJson();
      final decoded = SpotifyToken.fromJson(json);

      expect(decoded, equals(token));
      expect(decoded.hashCode, equals(token.hashCode));
      expect(decoded.scope, equals('streaming user-read-email'));
      expect(decoded.tokenType, equals('Bearer'));
    });

    test('fromJson defaults missing refresh_token and token_type', () {
      final decoded = SpotifyToken.fromJson(const {
        'client_id': 'c1',
        'access_token': 'a1',
        'expiry': 1000,
      });

      expect(decoded.refreshToken, isEmpty);
      expect(decoded.hasRefreshToken, isFalse);
      expect(decoded.tokenType, equals('Bearer'));
      expect(decoded.scope, isNull);
    });

    test('expiresAt and isExpired evaluate timestamps and leeway', () {
      expect(
        token.expiresAt,
        equals(
          DateTime.fromMillisecondsSinceEpoch(1700003600 * 1000, isUtc: true),
        ),
      );
      expect(token.hasRefreshToken, isTrue);

      final before = DateTime.fromMillisecondsSinceEpoch(
        1700003500 * 1000,
        isUtc: true,
      );
      expect(token.isExpired(now: before), isFalse);
      expect(
        token.isExpired(now: before, leeway: const Duration(seconds: 120)),
        isTrue,
      );

      final exact = DateTime.fromMillisecondsSinceEpoch(
        1700003600 * 1000,
        isUtc: true,
      );
      expect(token.isExpired(now: exact), isTrue);
    });

    test('copyWith overrides selected fields', () {
      final updated = token.copyWith(
        accessToken: 'new_access',
        expiry: 1700007200,
      );
      expect(updated.clientId, equals(token.clientId));
      expect(updated.accessToken, equals('new_access'));
      expect(updated.refreshToken, equals(token.refreshToken));
      expect(updated.expiry, equals(1700007200));
    });

    test('toString redacts access and refresh token secrets', () {
      final summary = token.toString();
      expect(summary, contains('client_123'));
      expect(summary, contains('hasRefreshToken: true'));
      expect(summary, isNot(contains('secret_access_token')));
      expect(summary, isNot(contains('secret_refresh_token')));
    });
  });

  group('SpotifyTokenStore implementations', () {
    const sampleToken = SpotifyToken(
      clientId: 'client_123',
      accessToken: 'acc_1',
      refreshToken: 'ref_1',
      expiry: 1700003600,
    );

    test('InMemorySpotifyTokenStore stores, loads, and clears token', () {
      final emptyStore = InMemorySpotifyTokenStore();
      expect(emptyStore.load(), isNull);

      emptyStore.save(sampleToken);
      expect(emptyStore.load(), equals(sampleToken));

      emptyStore.clear();
      expect(emptyStore.load(), isNull);

      final seeded = InMemorySpotifyTokenStore(initialToken: sampleToken);
      expect(seeded.load(), equals(sampleToken));
    });

    test(
      'CallbackSpotifyTokenStore supports async storage callbacks',
      () async {
        SpotifyToken? backing;
        final store = CallbackSpotifyTokenStore(
          onLoad: () async => backing,
          onSave: (t) async {
            backing = t;
          },
          onClear: () async {
            backing = null;
          },
        );

        expect(await store.load(), isNull);
        await store.save(sampleToken);
        expect(await store.load(), equals(sampleToken));
        await store.clear();
        expect(await store.load(), isNull);
      },
    );

    test(
      'BrowserSpotifyTokenStore stub throws UnsupportedError on VM',
      testOn: 'vm',
      () {
        const store = BrowserSpotifyTokenStore();
        expect(
          store.storageKey,
          equals(BrowserSpotifyTokenStore.defaultStorageKey),
        );
        expect(store.load, throwsUnsupportedError);
        expect(() => store.save(sampleToken), throwsUnsupportedError);
        expect(store.clear, throwsUnsupportedError);
      },
    );
  });
}
