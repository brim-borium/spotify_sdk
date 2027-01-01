import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotify_sdk_desktop/spotify_sdk_desktop.dart';

void main() {
  group('DefaultDesktopSpotifyAvailabilityChecker', () {
    test('detects Spotify.app in /Applications on macOS', () async {
      final checker = DefaultDesktopSpotifyAvailabilityChecker(
        operatingSystem: 'macos',
        environment: const <String, String>{'HOME': '/Users/tester'},
        directoryExists: (path) => path == '/Applications/Spotify.app',
      );

      expect(await checker.isSpotifyAppInstalled(), isTrue);
    });

    test('detects Spotify.app in ~/Applications on macOS', () async {
      final checker = DefaultDesktopSpotifyAvailabilityChecker(
        operatingSystem: 'macos',
        environment: const <String, String>{'HOME': '/Users/tester'},
        directoryExists: (path) =>
            path == '/Users/tester/Applications/Spotify.app',
      );

      expect(await checker.isSpotifyAppInstalled(), isTrue);
    });

    test('returns false on macOS when Spotify.app is absent', () async {
      final checker = DefaultDesktopSpotifyAvailabilityChecker(
        operatingSystem: 'macos',
        environment: const <String, String>{'HOME': '/Users/tester'},
        directoryExists: (_) => false,
      );

      expect(await checker.isSpotifyAppInstalled(), isFalse);
    });

    test('detects Spotify.exe in APPDATA and WindowsApps on Windows', () async {
      const env = <String, String>{
        'APPDATA': r'C:\Users\tester\AppData\Roaming',
        'LOCALAPPDATA': r'C:\Users\tester\AppData\Local',
        'ProgramFiles': r'C:\Program Files',
      };

      final appDataChecker = DefaultDesktopSpotifyAvailabilityChecker(
        operatingSystem: 'windows',
        environment: env,
        fileExists: (path) =>
            path == r'C:\Users\tester\AppData\Roaming\Spotify\Spotify.exe',
      );
      expect(await appDataChecker.isSpotifyAppInstalled(), isTrue);

      final storeChecker = DefaultDesktopSpotifyAvailabilityChecker(
        operatingSystem: 'windows',
        environment: env,
        fileExists: (path) =>
            path ==
            r'C:\Users\tester\AppData\Local\Microsoft\WindowsApps\Spotify.exe',
      );
      expect(await storeChecker.isSpotifyAppInstalled(), isTrue);

      final missingChecker = DefaultDesktopSpotifyAvailabilityChecker(
        operatingSystem: 'windows',
        environment: env,
        fileExists: (_) => false,
      );
      expect(await missingChecker.isSpotifyAppInstalled(), isFalse);
    });

    test('detects native, snap, flatpak, and PATH spotify on Linux', () async {
      final snapChecker = DefaultDesktopSpotifyAvailabilityChecker(
        operatingSystem: 'linux',
        environment: const <String, String>{'HOME': '/home/tester'},
        fileExists: (path) => path == '/snap/bin/spotify',
      );
      expect(await snapChecker.isSpotifyAppInstalled(), isTrue);

      final flatpakChecker = DefaultDesktopSpotifyAvailabilityChecker(
        operatingSystem: 'linux',
        environment: const <String, String>{'HOME': '/home/tester'},
        fileExists: (path) =>
            path ==
            '/home/tester/.local/share/flatpak/exports/bin/com.spotify.Client',
      );
      expect(await flatpakChecker.isSpotifyAppInstalled(), isTrue);

      final whichChecker = DefaultDesktopSpotifyAvailabilityChecker(
        operatingSystem: 'linux',
        environment: const <String, String>{'HOME': '/home/tester'},
        fileExists: (_) => false,
        processRunner: (exe, args, {runInShell = false}) async {
          expect(exe, 'which');
          expect(args, const <String>['spotify']);
          return ProcessResult(1, 0, '/opt/spotify/spotify\n', '');
        },
      );
      expect(await whichChecker.isSpotifyAppInstalled(), isTrue);

      final missingChecker = DefaultDesktopSpotifyAvailabilityChecker(
        operatingSystem: 'linux',
        environment: const <String, String>{'HOME': '/home/tester'},
        fileExists: (_) => false,
        processRunner: (_, _, {runInShell = false}) async =>
            ProcessResult(1, 1, '', ''),
      );
      expect(await missingChecker.isSpotifyAppInstalled(), isFalse);
    });

    test('returns false on unsupported OS or filesystem error', () async {
      const unsupported = DefaultDesktopSpotifyAvailabilityChecker(
        operatingSystem: 'android',
        environment: <String, String>{},
      );
      expect(await unsupported.isSpotifyAppInstalled(), isFalse);

      final failing = DefaultDesktopSpotifyAvailabilityChecker(
        operatingSystem: 'macos',
        environment: const <String, String>{},
        directoryExists: (_) => throw const FileSystemException('denied'),
      );
      expect(await failing.isSpotifyAppInstalled(), isFalse);
    });
  });
}
